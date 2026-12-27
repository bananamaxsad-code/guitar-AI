import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:guitar_ai/core/music.dart';
import 'package:guitar_ai/features/pitch_detection/yin.dart';
import 'package:guitar_ai/features/chord_detection/chroma.dart';
import 'package:guitar_ai/features/audio_engine/analysis.dart';
import 'package:guitar_ai/features/metronome/sound.dart';
import 'package:guitar_ai/features/rhythm_detection/rhythm.dart';

Float64List signal(
  int rate,
  double seconds,
  List<double> tones, {
  double harmonics = 0,
  double noise = 0,
}) {
  final random = math.Random(7);
  return Float64List.fromList(
    List.generate((seconds * rate).round(), (i) {
      double x = noise * (2 * random.nextDouble() - 1);
      for (final f in tones) {
        final phase = 2 * math.pi * f * i / rate;
        x +=
            (math.sin(phase) +
                harmonics * math.sin(2 * phase) +
                harmonics * .4 * math.sin(3 * phase)) *
            .18;
      }
      return x;
    }),
  );
}

List<Sound> feed(Analyzer dsp, double? hz, int count, int start, {bool masked = false}) {
  final samples = signal(dsp.rate, 1.1 * count * 1024 / dsp.rate, hz == null ? [] : [hz]);
  final frames = <Sound>[];
  for (int n = 0; n < count; n++) {
    final pcm = ByteData(2048);
    for (int i = 0; i < 1024; i++) {
      pcm.setInt16(i * 2, (samples[n * 1024 + i] * 32767).round(), Endian.little);
    }
    final s = dsp.add(
      pcm.buffer.asUint8List(),
      start + (n * 1024000 / dsp.rate).round(),
      masked: masked,
    );
    if (s != null) frames.add(s);
  }
  return frames;
}

void main() {
  test('Standard, Drop D, MIDI, nearest string and cents', () {
    for (final (i, hz) in [82.407, 110.0, 146.832, 195.998, 246.942, 329.628].indexed) {
      expect(frequency(standard[i]), closeTo(hz, .01));
      expect(nearestString(standard, midiOf(hz)), i);
    }
    expect(frequency(tunings['Drop D']!.first), closeTo(73.416, .01));
    expect(cents(220, 440), closeTo(-1200, 1e-8));
    expect(nameOf(64), 'E4');
    expect(midiOf(442, 442), 69);
  });
  for (final rate in [44100, 48000]) {
    test('YIN at $rate Hz including low strings and overtones', () {
      for (final f in [73.42, 82.41, 110.0, 146.83, 196.0, 246.94, 329.63, 440.0, 659.26]) {
        for (final overtone in [0.0, 1.25]) {
          final p = Yin().detect(signal(rate, .085, [f], harmonics: overtone, noise: .009), rate);
          expect(p, isNotNull, reason: '$f at $rate');
          expect(cents(p!.hz, f).abs(), lessThan(8));
        }
      }
    });
  }
  test('Quiet and unpitched noise cannot pass YIN', () {
    for (final noise in [0.0, .2]) {
      expect(Yin().detect(signal(48000, .09, [], noise: noise), 48000), isNull);
    }
  });
  test('PCM ring tracks notes, rejects playback and clipping', () {
    final engine = Analyzer(48000, 440, poly: false);
    expect(feed(engine, null, 14, 0).every((s) => s.pitch == null), isTrue);
    final a = feed(engine, 110, 15, 300);
    expect(a.last.pitch!.hz, closeTo(110, .5));
    expect(a.last.attackMs, inInclusiveRange(270, 330));
    expect(feed(engine, 220, 15, 650, masked: true).every((s) => s.pitch == null), isTrue);
    expect(feed(engine, 329.63, 18, 1000).last.pitch!.hz, closeTo(329.63, 1));
    expect(engine.add(Uint8List(2048)..fillRange(0, 2048, 127), 1500)!.quality, Quality.clipped);
  });
  test('Every voicing has its theoretical pitch classes and valid fingering', () {
    const intervals = {
      '': [0, 4, 7],
      'm': [0, 3, 7],
      '7': [0, 4, 7, 10],
      'm7': [0, 3, 7, 10],
      'maj7': [0, 4, 7, 11],
      'sus2': [0, 2, 7],
      'sus4': [0, 5, 7],
      'add9': [0, 2, 4, 7],
      '5': [0, 7],
    };
    expect(chords.map((s) => s.id).toSet().length, chords.length);
    for (final c in chords) {
      final root = noteNames.indexOf(c.name[0]);
      final expected = intervals[c.name.substring(1)]!.map((n) => (root + n) % 12).toSet();
      expect(c.classes, expected, reason: c.id);
      for (int i = 0; i < 6; i++) {
        expect(c.finger(i), c.fret(i) < 1 ? equals(0) : inInclusiveRange(1, 4), reason: c.id);
      }
    }
  });
  test('Independent FFT pipeline accepts triads, abstains on single pitch and silence', () {
    final detector = Chroma();
    for (final c in chords.take(8)) {
      final x = signal(48000, .25, c.targets.map((t) => frequency(t.midi)).toList());
      expect(detector.detect(x, 48000, 440)?.name, c.name);
    }
    for (final notes in [
      <double>[],
      [110.0],
      [110.0, 220.0],
    ]) {
      expect(detector.detect(signal(48000, .25, notes), 48000, 440), isNull);
    }
  });
  test('Visual beat grid uses capture latency and nearest beat', () {
    const b = BeatGrid(120, 60, 55);
    expect(b.offset(1150), -25);
    expect(b.offset(2225), 50);
    expect(b.inTime(210), false);
    expect(BeatGrid.deviation([10, 10, 10]), 0);
    expect(BeatGrid.deviation([10]), isNull);
  });
  test('Metronome waveform contains the requested number of samples and impulses', () {
    final bytes = waveform((bpm: 80, beats: 4, hz: 0));
    expect(bytes.length, 44 + 2 * 44100 * 3);
    for (int i = 0; i < 4; i++) {
      expect(bytes.skip(44 + i * 66150).take(160).any((b) => b != 0), true);
    }
  });
}
