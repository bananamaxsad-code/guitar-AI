import '../../core/music.dart';

enum Exercise { notes, chord, switcher, rhythm, free, technique }

typedef StepNote = ({Target target, Chord? chord});

class Lesson {
  final String id;
  final int module;
  final Exercise kind;
  final List<String> shapes;
  final List<int> strings;
  final int bpm;
  const Lesson(
    this.id,
    this.module,
    this.kind, {
    this.shapes = const [],
    this.strings = const [],
    this.bpm = 60,
  });
  factory Lesson.chord(String id) => Lesson('shape-$id', 2, Exercise.chord, shapes: [id]);
  factory Lesson.change(String a, String b) =>
      Lesson('change-$a-$b', 3, Exercise.switcher, shapes: [a, b]);
  List<StepNote> get steps {
    if (shapes.isNotEmpty) {
      return [
        for (final id in shapes)
          for (final t in shape(id).targets) (target: t, chord: shape(id)),
      ];
    }
    return [for (final i in strings) (target: (index: 6 - i, fret: 0, finger: 0), chord: null)];
  }

  String get label => shapes.map((i) => shape(i).name).join(' → ');
}

abstract interface class LessonRepository {
  List<Lesson> get all;
  Lesson find(String id);
}

class Course implements LessonRepository {
  @override
  final all = <Lesson>[
    const Lesson('meet', 0, Exercise.notes, strings: [1, 6]),
    const Lesson('setup', 0, Exercise.notes, strings: [6, 5, 4, 3, 2, 1]),
    const Lesson('pluck', 1, Exercise.notes, strings: [3, 2, 1, 2]),
    const Lesson('pick', 1, Exercise.notes, strings: [6, 5, 6, 5]),
    for (final c in chords.take(8)) Lesson.chord(c.id),
    Lesson.change('Em', 'Am'),
    Lesson.change('Am', 'C'),
    Lesson.change('G', 'D'),
    const Lesson('pulse', 4, Exercise.rhythm, strings: [1, 1, 1, 1], bpm: 64),
    const Lesson('eight', 4, Exercise.rhythm, strings: [2, 2, 2, 2, 2, 2, 2, 2], bpm: 90),
    const Lesson('arpeggio', 5, Exercise.notes, strings: [5, 3, 2, 1, 2, 3]),
    const Lesson('balance', 5, Exercise.notes, strings: [6, 2, 5, 1]),
    const Lesson('miniF', 6, Exercise.chord, shapes: ['F4']),
    const Lesson('fullF', 6, Exercise.chord, shapes: ['F']),
    const Lesson('alternate', 7, Exercise.technique, strings: [4, 3, 4, 3, 4, 3]),
    const Lesson('interval', 8, Exercise.notes, strings: [6, 1, 6, 1]),
    const Lesson('fourth', 8, Exercise.notes, strings: [6, 5, 4, 3]),
  ];
  @override
  Lesson find(String id) {
    final parts = id.split('-');
    bool known(String key) => chords.any((c) => c.id == key);
    if (parts.length == 2 && parts[0] == 'shape' && known(parts[1])) return Lesson.chord(parts[1]);
    if (parts.length == 3 && parts[0] == 'change' && known(parts[1]) && known(parts[2])) {
      return Lesson.change(parts[1], parts[2]);
    }
    return all.firstWhere((l) => l.id == id, orElse: () => const Lesson('free', 1, Exercise.free));
  }
}

final course = Course();
