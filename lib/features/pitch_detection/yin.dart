import 'dart:math' as math;
import 'dart:typed_data';

typedef Pitch = ({double hz, double confidence});

abstract interface class PitchDetector {
  Pitch? detect(Float64List samples, int rate);
}

/// Cumulative mean normalized difference, first deep local minimum, then
/// parabolic interpolation. The input is low-pass decimated to ~12 kHz.
class Yin implements PitchDetector {
  @override
  Pitch? detect(Float64List samples, int rate) {
    final stride = math.max(1, rate ~/ 11025);
    final sr = rate / stride;
    final n = samples.length ~/ stride;
    final hi = math.min((sr / 60).ceil(), n ~/ 2 - 1);
    final lo = (sr / 1200).floor().clamp(2, 100);
    if (hi <= lo + 1) return null;
    final x = Float64List(n);
    for (int i = 0; i < n; i++) {
      double s = 0;
      for (int k = 0; k < stride; k++) {
        s += samples[i * stride + k];
      }
      x[i] = s / stride;
    }
    final diff = Float64List(hi + 1)..[0] = 1;
    double sum = 0;
    for (int t = 1; t <= hi; t++) {
      double d = 0;
      for (int i = 0; i < n - hi; i++) {
        final z = x[i] - x[i + t];
        d += z * z;
      }
      sum += d;
      diff[t] = sum < 1e-10 ? 1 : d * t / sum;
    }
    int t = lo;
    while (t < hi && diff[t] > .14) {
      t++;
    }
    if (t == hi) return null;
    while (t < hi - 1 && diff[t + 1] < diff[t]) {
      t++;
    }
    // A very strong second harmonic can hide a significantly better period.
    if (t * 2 + 1 < hi && diff[t] > .018) {
      final j = [t * 2 - 1, t * 2, t * 2 + 1].reduce((a, b) => diff[a] < diff[b] ? a : b);
      if (diff[j] < diff[t] * .18) t = j;
    }
    final a = diff[t - 1], b = diff[t], c = diff[t + 1];
    final den = 2 * (a + c - 2 * b);
    final shift = den.abs() < 1e-9 ? 0.0 : ((a - c) / den).clamp(-.5, .5);
    return (hz: sr / (t + shift), confidence: 1 - b);
  }
}
