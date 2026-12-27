import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:guitar_ai/features/ai_coach/commands.dart';
import 'package:guitar_ai/features/ai_coach/cloud.dart';
import 'package:guitar_ai/features/progress/progress.dart';
import 'package:guitar_ai/features/audio_engine/analysis.dart';
import 'package:guitar_ai/features/learning/course.dart';
import 'package:guitar_ai/features/sensor_fusion/evaluate.dart';

class Offline implements ProgressRepository {
  @override
  Future<Json> read() async => {};
  @override
  Future<void> write(Json value) async {
    throw Exception('disk full');
  }
}

void main() {
  test('Recognizes specific commands and never infers commands from unrelated sentences', () {
    expect(commandOf('Пауза!'), Command.pause);
    expect(commandOf('Покажи медленнее.'), Command.slower);
    expect(commandOf('what am I doing wrong?'), Command.explain);
    expect(commandOf('please do not stop'), isNull);
  });
  test('Round-trip session UUID and counts without video or sound samples', () {
    final s = Session(
      seconds: 26,
      lesson: 'shape-Am',
      attempts: 6,
      hits: 5,
      finished: true,
      bpm: 62,
    );
    final row = Cloud.row(s, 'guest');
    expect(row.containsKey('audio'), false);
    expect(row.containsKey('video'), false);
    expect(Cloud.fromRow(row)?.toJson(), s.toJson());
    for (final invalid in ['change-', 'shape-H', 'unknown', 'change-x-bad']) {
      expect(Cloud.fromRow({...row, 'lesson_slug': invalid}), isNull);
    }
  });
  test('Offline write failures are visible without clearing history', () async {
    final p = Progress(Offline());
    await p.record(
      Session(seconds: 1, lesson: 'free', attempts: 0, hits: 0, finished: false, bpm: 80),
    );
    expect(p.history, hasLength(1));
    expect(p.saveError, true);
  });
  test('Changing frequencies, noise floor and low-string onset pass end-to-end DSP', () {
    final engine = Analyzer(48000, 440, poly: false),
        practice = SessionEngine(course.find('meet'), 440);
    final random = math.Random(33);
    final seen = <Quality>{};
    int frame = 0;
    for (final frequency in [0, 329.63, 0, 82.41]) {
      for (int k = 0; k < 19; k++, frame++) {
        final data = ByteData(2048);
        for (int i = 0; i < 1024; i++) {
          final x = (1024 * frame + i) / 48000;
          final pitch = frequency * 1.0;
          final v =
              (.25 * math.sin(2 * math.pi * pitch * x) +
              .07 * math.sin(4 * math.pi * pitch * x) +
              .001 * random.nextDouble());
          data.setInt16(i * 2, (v * 32767).round(), Endian.little);
        }
        final snd = engine.add(data.buffer.asUint8List(), (frame * 1024000 / 48000).round());
        if (snd != null) {
          seen.add(snd.quality);
          practice.assess(snd, null, null);
        }
      }
    }
    expect(seen, containsAll([Quality.clear, Quality.quiet, Quality.measuring]));
    expect(practice.success, 2);
    expect(practice.attempts, 2);
    expect(practice.complete, true);
  });
  test('Fresh motion cannot override flagged or low-confidence input', () {
    final e = SessionEngine(course.find('meet'), 440);
    for (final q in Quality.values) {
      expect(
        e.assess(
          Sound(600, q, attackMs: 400, durationMs: 200, pitch: (hz: 329.63, confidence: .30)),
          null,
          null,
        ),
        isNull,
      );
    }
    expect(e.attempts, 0);
  });
}
