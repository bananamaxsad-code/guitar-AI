import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

import '../audio_engine/capture.dart';
import '../rhythm_detection/rhythm.dart';

/// One sample-accurate looping bar or an isolated reference tone for ear training.
Uint8List waveform(({double hz, int bpm, int beats}) spec) {
  const sr = 44100;
  final isBar = spec.bpm > 0;
  final interval = isBar ? (60 * sr / spec.bpm).round() : sr;
  final count = interval * spec.beats;
  final data = ByteData(44 + count * 2);
  void tag(int i, String s) {
    for (int j = 0; j < s.length; j++) {
      data.setUint8(i + j, s.codeUnitAt(j));
    }
  }

  void put(int i, int v) => data.setUint32(i, v, Endian.little);
  void short(int i, int v) => data.setInt16(i, v, Endian.little);
  tag(0, 'RIFF');
  put(4, 36 + count * 2);
  tag(8, 'WAVEfmt ');
  put(16, 16);
  short(20, 1);
  short(22, 1);
  put(24, sr);
  put(28, sr * 2);
  short(32, 2);
  short(34, 16);
  tag(36, 'data');
  put(40, count * 2);
  for (int beat = 0; beat < spec.beats; beat++) {
    final hz = isBar ? (beat == 0 ? 1760.0 : 1320.0) : spec.hz;
    for (int i = 0; i < (isBar ? 1200 : sr); i++) {
      final t = i / sr;
      final gain = math.min(1.0, t * 700) * math.exp(-(isBar ? 155 : 4.7) * t);
      short(
        44 + (interval * beat + i) * 2,
        (math.sin(2 * math.pi * t * hz) * gain * 13500).round(),
      );
    }
  }
  return data.buffer.asUint8List();
}

class Playback {
  final player = AudioPlayer();
  int version = 0;
  bool disposed = false;
  Future<BeatGrid?> play({int bpm = 0, int beats = 1, double hz = 440, int latency = 0}) async {
    final generation = ++version;
    await player.stop();
    final bytes = await compute(waveform, (hz: hz, bpm: bpm, beats: beats));
    final dir = await getTemporaryDirectory();
    if (disposed || generation != version) return null;
    final file = File('${dir.path}/exercise-${identityHashCode(this)}-${generation % 2}.wav');
    await file.writeAsBytes(bytes);
    if (disposed || generation != version) return null;
    await player.setLoopMode(bpm > 0 ? LoopMode.one : LoopMode.off);
    await player.setFilePath(file.path);
    if (disposed || generation != version) return null;
    unawaited(player.play().catchError((Object _) {}));
    return bpm > 0 ? BeatGrid(nowMs, bpm, latency) : null;
  }

  Future<void> stop() async {
    version++;
    if (!disposed) await player.stop();
  }

  Future<void> dispose() async {
    disposed = true;
    version++;
    await player.dispose();
  }
}
