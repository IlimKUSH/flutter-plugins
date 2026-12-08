import 'package:flutter_test/flutter_test.dart';
import 'package:ogg_opus_player/ogg_opus_player.dart';

void main() {
  test('normalize maps the -50..0 dBFS window onto 0..1', () {
    final meter = OggOpusLevelMeter();

    expect(meter.normalize(0), 0);
    expect(meter.normalize(-1), 0);
    expect(meter.normalize(double.nan), 0);
    expect(meter.normalize(0.001), 0);
    expect(meter.normalize(1), 1);
    expect(meter.normalize(2), 1);
    expect(meter.normalize(0.0562341325), closeTo(0.5, 1e-6));
  });

  test('add rises faster than it falls', () {
    final meter = OggOpusLevelMeter();

    final rise = meter.add(1);
    expect(rise, closeTo(0.6, 1e-9));
    final fall = meter.add(0);
    expect(fall, closeTo(0.45, 1e-9));
    expect(rise - fall, lessThan(rise));

    meter.reset();
    expect(meter.value, 0);
  });
}
