import 'dart:math' as math;
import 'dart:typed_data';

import '../../core/music.dart';
import '../chord_detection/chroma.dart';
import '../pitch_detection/yin.dart';

enum Quality { measuring, quiet, noisy, clipped, unstable, clear, playback }

class Sound {
  final int ms, attackMs, durationMs;
  final double rms, floor;
  final Pitch? pitch;
  final Match? chord;
  final Quality quality;
  const Sound(
    this.ms,
    this.quality, {
    this.pitch,
    this.chord,
    this.attackMs = -1,
    this.durationMs = 0,
    this.rms = 0,
    this.floor = 0,
  });
}

/// Audio clock is the monotonic stream receipt time, corrected for block size.
/// Keep 250 ms, advancing the YIN window about every 40 ms.
class Analyzer {
  final int rate;
  final double a4;
  final bool poly;
  final PitchDetector yin;
  final ChordDetector chroma;
  late final ring = Float64List(rate ~/ 4);
  int pos = 0, available = 0, last = -1000, lastPoly = -1000, attack = -1;
  double envelope = 0, noise = .001;
  final calibration = <double>[];
  final pitches = <double>[];
  Match? candidate, confirmed;
  bool active = false;

  Analyzer(
    this.rate,
    this.a4, {
    this.poly = true,
    PitchDetector? detector,
    ChordDetector? classifier,
  }) : yin = detector ?? Yin(),
       chroma = classifier ?? Chroma();
  Float64List recent(int size) {
    final y = Float64List(size);
    final start = (pos - size) % ring.length;
    final n = math.min(size, ring.length - start);
    y.setRange(0, n, ring, start);
    if (n < size) y.setRange(n, size, ring);
    return y;
  }

  Sound? add(Uint8List block, int ms, {bool masked = false}) {
    if (masked) {
      available = 0;
      active = false;
      pitches.clear();
      envelope = 0;
      confirmed = candidate = null;
      attack = -1;
      return Sound(ms, Quality.playback);
    }
    final pcm = ByteData.sublistView(block);
    double sum = 0;
    int clipped = 0;
    for (int i = 0; i + 1 < block.length; i += 2) {
      final v = pcm.getInt16(i, Endian.little) / 32768;
      ring[pos] = v;
      pos = (pos + 1) % ring.length;
      sum += v * v;
      if (v.abs() > .992) clipped++;
    }
    final count = block.length ~/ 2;
    if (count == 0) return null;
    available = math.min(ring.length, available + count);
    final level = math.sqrt(sum / count);
    if (calibration.length < 10) {
      calibration.add(level);
      final sorted = calibration.toList()..sort();
      noise = sorted[sorted.length ~/ 4].clamp(.0004, .018);
      return Sound(ms, Quality.measuring, rms: level, floor: noise);
    }
    final gate = math.max(.0028, noise * 2.7);
    if (level < gate) noise = .96 * noise + .04 * level.clamp(.00035, .018);
    if (level > gate && (!active || level > 2.05 * envelope) && (attack < 0 || ms - attack > 125)) {
      attack = ms - (count * 500 / rate).round();
      pitches.clear();
      candidate = confirmed = null;
      active = true;
    }
    envelope = .6 * envelope + .4 * level;
    if (level < gate * .78) {
      active = false;
      pitches.clear();
      candidate = confirmed = null;
    }
    if (ms - last < 35 && clipped <= count * .015) return null;
    last = ms;
    Sound frame(Quality q, [Pitch? pitch]) => Sound(
      ms,
      q,
      pitch: pitch,
      chord: confirmed,
      rms: level,
      floor: noise,
      attackMs: attack,
      durationMs: active && attack >= 0 ? ms - attack : 0,
    );
    if (clipped > count * .015) {
      pitches.clear();
      confirmed = null;
      return frame(Quality.clipped);
    }
    if (!active) return frame(noise > .01 ? Quality.noisy : Quality.quiet);
    final n = rate * 82 ~/ 1000;
    if (available < n || ms - attack < 55) return frame(Quality.unstable);
    if (poly && available >= ring.length && ms - lastPoly >= 115 && ms - attack >= 160) {
      lastPoly = ms;
      final guess = chroma.detect(recent(ring.length), rate, a4);
      confirmed = guess != null && candidate?.name == guess.name ? guess : null;
      candidate = guess;
    }
    final p = yin.detect(recent(n), rate);
    if (p == null || p.confidence < .87) {
      pitches.clear();
      return frame(Quality.unstable);
    }
    if (pitches.isNotEmpty && cents(p.hz, pitches.last).abs() > 36) pitches.clear();
    pitches.add(p.hz);
    if (pitches.length < 2) return frame(Quality.unstable);
    if (pitches.length > 3) pitches.removeAt(0);
    final sorted = pitches.toList()..sort();
    return frame(Quality.clear, (hz: sorted[sorted.length ~/ 2], confidence: p.confidence));
  }
}
