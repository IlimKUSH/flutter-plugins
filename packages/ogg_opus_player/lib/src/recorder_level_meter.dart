import 'dart:math' as math;

/// Maps raw recorder RMS amplitude (0..1 of full scale) to a smoothed,
/// perceptual 0..1 level using a dBFS window.
class OggOpusLevelMeter {
  OggOpusLevelMeter({
    this.floorDb = -50,
    this.attack = 0.6,
    this.release = 0.25,
  }) : assert(floorDb < 0),
       assert(attack > 0 && attack <= 1),
       assert(release > 0 && release <= 1);

  final double floorDb;
  final double attack;
  final double release;

  double _value = 0;

  double get value => _value;

  double normalize(double rms) {
    if (rms.isNaN || rms <= 0) {
      return 0;
    }
    final db = 20 * math.log(math.min(rms, 1)) / math.ln10;
    if (db <= floorDb) {
      return 0;
    }
    return (1 - db / floorDb).clamp(0.0, 1.0);
  }

  double add(double rms) {
    final target = normalize(rms);
    final factor = target > _value ? attack : release;
    _value += (target - _value) * factor;
    return _value;
  }

  void reset() => _value = 0;
}
