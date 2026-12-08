import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ogg_opus_player/src/player_plugin_impl.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('ogg_opus_player');
  const codec = StandardMethodCodec();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  Future<void> sendRecorderFinished(int id) async {
    final reply = Completer<ByteData?>();
    messenger.handlePlatformMessage(
      channel.name,
      codec.encodeMethodCall(
        MethodCall('onRecorderFinished', {
          'recorderId': id,
          'duration': 1200,
          'waveform': <int>[1, 2, 3],
        }),
      ),
      reply.complete,
    );
    await reply.future;
  }

  Future<void> sendRecorderLevel(int id, double level) async {
    final reply = Completer<ByteData?>();
    messenger.handlePlatformMessage(
      channel.name,
      codec.encodeMethodCall(
        MethodCall('onRecorderLevel', {'recorderId': id, 'level': level}),
      ),
      reply.complete,
    );
    await reply.future;
  }

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test(
    'recorder sends a path map and completes start, stop, and dispose',
    () async {
      final calls = <MethodCall>[];
      final destroyed = Completer<void>();
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        switch (call.method) {
          case 'createRecorder':
            return 1;
          case 'stopRecord':
            await sendRecorderFinished(call.arguments as int);
            return null;
          case 'destroyRecorder':
            destroyed.complete();
            return null;
        }
        return null;
      });

      final recorder = OggOpusRecorderPluginImpl(
        '/tmp/recorded.ogg',
        enableTranscription: false,
        transcriptionAddsPunctuation: true,
      );
      await recorder.start();
      await recorder.stop();
      expect(await recorder.duration(), 1.2);
      expect(await recorder.getWaveformData(), [1, 2, 3]);
      recorder.dispose();
      await destroyed.future;

      expect(calls.map((call) => call.method), [
        'createRecorder',
        'startRecord',
        'stopRecord',
        'destroyRecorder',
      ]);
      expect(calls.first.arguments, containsPair('path', '/tmp/recorded.ogg'));
      expect(calls.skip(1).map((call) => call.arguments), [1, 1, 1]);
    },
  );

  test(
    'recorder with level metering forwards smoothed levels and closes them '
    'when recording finishes',
    () async {
      final created = <Object?>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        switch (call.method) {
          case 'createRecorder':
            created.add(call.arguments);
            return 7;
          case 'stopRecord':
            await sendRecorderFinished(call.arguments as int);
            return null;
        }
        return null;
      });

      final recorder = OggOpusRecorderPluginImpl(
        '/tmp/levels.ogg',
        enableTranscription: false,
        transcriptionAddsPunctuation: true,
        enableLevelMetering: true,
      );
      final levels = <double>[];
      final done = Completer<void>();
      recorder.levels.listen(levels.add, onDone: done.complete);

      await recorder.start();
      await sendRecorderLevel(7, 1.0);
      await sendRecorderLevel(7, 0.0);
      await recorder.stop();
      await done.future;
      recorder.dispose();

      expect(created.single, containsPair('levelMetering', true));
      expect(levels, hasLength(2));
      expect(levels.first, closeTo(0.6, 1e-9));
      expect(levels.last, lessThan(levels.first));
    },
  );

  test('recorder without level metering does not request it', () async {
    final created = <Object?>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'createRecorder') {
        created.add(call.arguments);
        return 8;
      }
      return null;
    });

    final recorder = OggOpusRecorderPluginImpl(
      '/tmp/plain.ogg',
      enableTranscription: false,
      transcriptionAddsPunctuation: true,
    );
    await recorder.start();
    recorder.dispose();

    expect(created.single, isNot(contains('levelMetering')));
    expect(await recorder.levels.isEmpty, isTrue);
  });
}
