import '../../core/music.dart';
import '../audio_engine/analysis.dart';
import '../hand_tracking/hands.dart';
import '../learning/course.dart';
import '../rhythm_detection/rhythm.dart';

enum Verdict { wait, correct, confirmed, nearFret, otherNote, conflict, early, late, free }

typedef FeedbackEvent = ({Verdict verdict, int? error, int? observedFret});

abstract interface class SensorFusionEngine {
  Verdict fuse(Sound audio, Sight? sight, Target note, double a4);
}

class Fusion implements SensorFusionEngine {
  @override
  Verdict fuse(Sound audio, Sight? sight, Target note, double a4) {
    final pitch = audio.pitch;
    if (audio.quality != Quality.clear ||
        pitch == null ||
        pitch.confidence < .87 ||
        audio.chord != null) {
      return Verdict.wait;
    }
    final semitones = midiOf(pitch.hz, a4);
    final match = (semitones - note.midi).abs() <= .42;
    final pos = sight?.position;
    if (sight == null ||
        !sight.stable ||
        pos == null ||
        pos.confidence < .63 ||
        (audio.ms - sight.ms).abs() > 165 ||
        pos.index != note.index ||
        note.fret == 0) {
      return match ? Verdict.correct : Verdict.otherNote;
    }
    final visual = pos.fret == note.fret;
    if (match) return visual ? Verdict.confirmed : Verdict.correct;
    if (visual) return Verdict.conflict;
    return (semitones - standard[note.index] - pos.fret).abs() < .4
        ? Verdict.nearFret
        : Verdict.otherNote;
  }
}

abstract interface class FeedbackEngine {
  FeedbackEvent? assess(Sound s, Sight? sight, BeatGrid? grid);
}

class SessionEngine implements FeedbackEngine {
  final Lesson lesson;
  final double a4;
  final SensorFusionEngine fusion;
  late final steps = lesson.steps;
  int success = 0, attempts = 0, lastAttack = -1, lastEval = -1000;
  final errors = <int>[];
  final missed = <String>[];
  final changes = <int>[];
  bool get complete => steps.isNotEmpty && success >= steps.length;
  StepNote? get current => complete || steps.isEmpty ? null : steps[success];
  SessionEngine(this.lesson, this.a4, {SensorFusionEngine? fusion}) : fusion = fusion ?? Fusion();
  @override
  FeedbackEvent? assess(Sound s, Sight? sight, BeatGrid? grid) {
    final step = current;
    if (step == null ||
        s.attackMs < 0 ||
        s.attackMs == lastAttack ||
        s.durationMs < 112 ||
        s.durationMs > 580 ||
        s.ms - lastEval < 210) {
      return null;
    }
    var verdict = fusion.fuse(s, sight, step.target, a4);
    if (verdict == Verdict.wait) return null;
    if (s.durationMs < 190 && (verdict != Verdict.correct && verdict != Verdict.confirmed)) {
      return null;
    }
    int? delta;
    if (lesson.kind == Exercise.rhythm) {
      if (grid == null) return null;
      delta = grid.offset(s.attackMs);
      if (delta == null) return null;
      errors.add(delta);
      if (!grid.inTime(delta) && (verdict == Verdict.correct || verdict == Verdict.confirmed)) {
        verdict = delta < 0 ? Verdict.early : Verdict.late;
      }
    }
    lastAttack = s.attackMs;
    attempts++;
    if (verdict == Verdict.correct || verdict == Verdict.confirmed) {
      if (success > 0 && steps[success - 1].chord != step.chord && lastEval >= 0) {
        changes.add(s.ms - lastEval);
      }
      success++;
    } else {
      missed.add('${step.target.string} · ${nameOf(step.target.midi)}');
    }
    lastEval = s.ms;
    return (
      verdict: verdict,
      error: delta,
      observedFret: verdict == Verdict.nearFret ? sight?.position?.fret : null,
    );
  }
}
