import 'dart:math' as math;

abstract interface class RhythmAnalyzer {
  int? offset(int attack);
}

class BeatGrid implements RhythmAnalyzer {
  final int startMs, bpm, latency;
  const BeatGrid(this.startMs, this.bpm, [this.latency = 0]);
  double get period => 60000 / bpm;
  int beat(int ms) => ((ms - startMs) / period).floor();
  @override
  int? offset(int attack) {
    if (attack < startMs) return null;
    final t = attack - startMs - latency;
    return (t - (t / period).round() * period).round();
  }

  bool nearClick(int ms) {
    final error = offset(ms);
    return error != null && error >= -8 && error < 55;
  }

  bool inTime(int error) => error.abs() <= math.min(120, period * .17);
  static double? deviation(List<int> errors) {
    if (errors.length < 3) return null;
    final avg = errors.reduce((a, b) => a + b) / errors.length;
    return math.sqrt(errors.fold(0.0, (s, v) => s + (v - avg) * (v - avg)) / errors.length);
  }
}
