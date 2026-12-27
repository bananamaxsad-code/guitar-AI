import 'dart:math' as math;
import 'dart:typed_data';

import 'package:fftea/fftea.dart';

import '../../core/music.dart';

typedef Match = ({String name, double confidence});

abstract interface class ChordDetector {
  Match? detect(Float64List x, int rate, double a4);
}

/// Independent polyphonic classifier. Only accepts well-supported triads.
class Chroma implements ChordDetector {
  static const size = 16384;
  final fft = FFT(size);
  @override
  Match? detect(Float64List x, int rate, double a4) {
    final n = math.min(x.length, size);
    final window = Float64List(size);
    for (int i = 0; i < n; i++) {
      window[i] = x[x.length - n + i] * (.5 - .5 * math.cos(2 * math.pi * i / (n - 1)));
    }
    final mag = fft.realFft(window).discardConjugates().magnitudes();
    final pc = List.filled(12, 0.0);
    final upper = (720 * size / rate).floor();
    double peak = 0;
    for (int i = (70 * size / rate).floor(); i <= upper; i++) {
      peak = math.max(peak, mag[i]);
    }
    if (peak < 1) return null;
    for (int i = (70 * size / rate).ceil(); i < upper; i++) {
      if (mag[i] < peak * .14 || mag[i] < mag[i - 1] || mag[i] < mag[i + 1]) {
        continue;
      }
      final d = (mag[i + 1] - mag[i - 1]) / (2 * (2 * mag[i] - mag[i - 1] - mag[i + 1]) + 1e-9);
      final m = midiOf((i + d) * rate / size, a4);
      if ((m - m.round()).abs() > .37) continue;
      final weight = math.sqrt(mag[i] / peak);
      pc[m.round() % 12] = math.max(pc[m.round() % 12], weight);
    }
    final total = pc.reduce((a, b) => a + b);
    if (total == 0) return null;
    final candidates = <Match>[];
    for (final c in chords.take(8)) {
      final values = c.classes.map((i) => pc[i]).toList();
      if (values.any((v) => v < .39)) continue;
      final coverage = values.reduce((a, b) => a + b) / total;
      candidates.add((name: c.name, confidence: coverage * .8 + .2 * values.reduce(math.min)));
    }
    candidates.sort((a, b) => b.confidence.compareTo(a.confidence));
    if (candidates.isEmpty ||
        candidates.first.confidence < .78 ||
        (candidates.length > 1 && candidates.first.confidence - candidates[1].confidence < .10)) {
      return null;
    }
    return candidates.first;
  }
}
