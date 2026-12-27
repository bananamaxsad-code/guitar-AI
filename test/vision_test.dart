import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:guitar_ai/core/music.dart';
import 'package:guitar_ai/features/learning/course.dart';
import 'package:guitar_ai/features/fretboard/geometry.dart';
import 'package:guitar_ai/features/hand_tracking/hands.dart';
import 'package:guitar_ai/features/audio_engine/analysis.dart';
import 'package:guitar_ai/features/sensor_fusion/evaluate.dart';
import 'package:guitar_ai/features/progress/progress.dart';
import 'package:guitar_ai/features/rhythm_detection/rhythm.dart';

class Memory implements ProgressRepository {
  Json data = {};
  @override
  Future<Json> read() async => data;
  @override
  Future<void> write(Json value) async {
    data = value;
  }
}

Sound tone(int ms, int midi) => Sound(
  ms,
  Quality.clear,
  attackMs: ms - 200,
  durationMs: 200,
  pitch: (hz: frequency(midi), confidence: .96),
);
void main() {
  const corners = [Offset(.12, .2), Offset(.86, .43), Offset(.79, .76), Offset(.10, .51)];
  const target = (index: 4, fret: 1, finger: 1);
  final board = Neck.tryBuild(corners)!;
  test('Equal temperament, skew, mirror, rotation, inverse projection', () {
    expect(fretDistance(12, 648), closeTo(324, 1e-8));
    expect(fretDistance(2) - fretDistance(1), lessThan(fretDistance(1)));
    for (final degrees in [0, 90, 180, 270]) {
      for (final mirror in [true, false]) {
        final n = Neck.tryBuild(corners.map((p) => orient(p, degrees, mirror)).toList())!;
        for (int i = 0; i <= 5; i++) {
          for (int f = 1; f <= 5; f++) {
            final v = n.locate(n.point(f - .29, i))!;
            expect(v.index, i);
            expect(v.fret, f);
            expect(v.fraction, closeTo(.71, 1e-6));
          }
        }
      }
    }
  });
  test('Invalid, occluded or moved neck is rejected', () {
    expect(Neck.tryBuild(List.filled(4, Offset.zero)), isNull);
    expect(Neck.tryBuild(corners.reversed.take(3).toList()), isNull);
    expect(Neck.tryBuild([corners[1], corners[0], corners[2], corners[3]]), isNull);
    expect(board.locate(Offset.zero), isNull);
    final grid = Uint8List.fromList(List.generate(4096, (i) => i % 100 + 45));
    final tracker = AnchorGuard(board, grid);
    expect(tracker.aligned(grid), isTrue);
    expect(tracker.aligned(Uint8List(4096)), isFalse);
    expect(AnchorGuard(board, Uint8List(4096)).aligned(Uint8List(4096)), false);
  });
  Hand hand(String side, {bool hidden = false}) {
    final pts = List.filled(21, Offset.zero);
    pts[5] = const Offset(.4, .1);
    pts[9] = const Offset(.5, .2);
    pts[17] = const Offset(.65, .2);
    if (!hidden) pts[8] = board.aim(target);
    return Hand(pts, side, .9);
  }

  test('Stable evidence across left and right hands, ambiguity, loss and darkness', () {
    for (final side in ['Left', 'Right']) {
      final e = VisualEvidence();
      Sight view(int t, List<Hand> hands, [double light = 100]) =>
          e.inspect(Vision(t, hands, light, Uint8List(4096)), board, target);
      expect(view(0, [hand(side)]).stable, false);
      expect(view(70, [hand(side)]).stable, true);
      expect(view(130, [hand('Right'), hand('Left')]).position, isNull);
      expect(view(200, [hand(side, hidden: true)]).position, isNull);
      expect(view(265, []).position, isNull);
      expect(view(320, [hand(side)], 16).position, isNull);
    }
  });
  test('Fusion requires both measurements for a suspected misplaced finger', () {
    final f = Fusion();
    Sight at(int t, int fret) =>
        Sight(t, (index: 4, fret: fret, fraction: .7, confidence: .9), true);
    expect(f.fuse(tone(500, 60), null, target, 440), Verdict.correct);
    expect(f.fuse(tone(500, 60), at(480, 1), target, 440), Verdict.confirmed);
    expect(f.fuse(tone(500, 61), at(480, 1), target, 440), Verdict.conflict);
    expect(f.fuse(tone(500, 61), at(480, 2), target, 440), Verdict.nearFret);
    expect(f.fuse(tone(500, 61), at(180, 2), target, 440), Verdict.otherNote);
    expect(f.fuse(const Sound(510, Quality.quiet), at(470, 1), target, 440), Verdict.wait);
  });
  test('Every lesson can finish with the expected attacks, held notes count once', () {
    expect(course.all.length, greaterThanOrEqualTo(10));
    for (final lesson in course.all) {
      final e = SessionEngine(lesson, 440);
      const grid = BeatGrid(0, 60);
      for (final (i, step) in lesson.steps.indexed) {
        final s = tone(i * 1000 + 1200, step.target.midi);
        expect(e.assess(s, null, grid)?.verdict, Verdict.correct, reason: lesson.id);
        expect(e.assess(s, null, grid), isNull);
      }
      expect(e.complete, true, reason: lesson.id);
    }
  });
  test('Rhythm rejects off-beat attacks. Quiet frames do not count as attempts', () {
    final e = SessionEngine(course.find('pulse'), 440);
    const grid = BeatGrid(0, 60);
    e.assess(const Sound(700, Quality.quiet), null, grid);
    expect(e.attempts, 0);
    expect(e.assess(tone(950, 64), null, grid)!.verdict, Verdict.early);
    expect(e.success, 0);
  });
  test('Progress reload, idempotency, recommendation, reset and unknown skill', () async {
    final repo = Memory(),
        session = Session(
          lesson: 'meet',
          seconds: 120,
          hits: 2,
          attempts: 2,
          bpm: 60,
          finished: true,
        );
    final p = Progress(repo);
    expect(p.recommended.id, 'meet');
    expect(p.mastery(Exercise.notes), isNull);
    await p.record(session);
    await p.record(session);
    final restored = Progress(repo, await repo.read());
    expect(restored.seconds, 120);
    expect(restored.recommended.id, 'setup');
    expect(restored.done, 1);
    expect(restored.streak, 1);
    await restored.reset();
    expect(restored.history, isEmpty);
  });
}
