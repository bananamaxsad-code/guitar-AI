import 'dart:math' as math;

const standard = [40, 45, 50, 55, 59, 64];
const tunings = <String, List<int>>{
  'E A D G B E': standard,
  'Drop D': [38, 45, 50, 55, 59, 64],
  'D G C F A D': [38, 43, 48, 53, 57, 62],
  'Open G': [38, 43, 50, 55, 59, 62],
  'E♭ A♭ D♭ G♭ B♭ E♭': [39, 44, 49, 54, 58, 63],
};
const noteNames = ['C', 'C♯', 'D', 'D♯', 'E', 'F', 'F♯', 'G', 'G♯', 'A', 'A♯', 'B'];
String nameOf(int midi, {bool octave = true}) =>
    noteNames[midi % 12] + (octave ? '${midi ~/ 12 - 1}' : '');
double frequency(num midi, [double a4 = 440]) => a4 * math.pow(2, (midi - 69) / 12);
double midiOf(double hz, [double a4 = 440]) => 69 + 12 * math.log(hz / a4) / math.ln2;
double cents(double hz, double target) => 1200 * math.log(hz / target) / math.ln2;
int nearestString(List<int> tuning, double midi) => List.generate(
  6,
  (i) => i,
).reduce((a, b) => (tuning[a] - midi).abs() <= (tuning[b] - midi).abs() ? a : b);

/// Index zero is always the sixth string. A negative fret means mute.
typedef Target = ({int index, int fret, int finger});

extension TargetNote on Target {
  int get midi => standard[index] + fret;
  int get string => 6 - index;
}

class Chord {
  final String id, name, pattern, fingers;
  const Chord(this.name, this.pattern, this.fingers, {String? key}) : id = key ?? name;
  int fret(int i) => int.tryParse(pattern[i]) ?? -1;
  int finger(int i) => int.parse(fingers[i]);
  List<Target> get targets => [
    for (int i = 0; i < 6; i++)
      if (fret(i) >= 0) (index: i, fret: fret(i), finger: finger(i)),
  ];
  Set<int> get classes => targets.map((t) => t.midi % 12).toSet();
  String get notes => classes.map((i) => noteNames[i]).join(' · ');
  bool get barre =>
      fingers.replaceAll('0', '').split('').toSet().length < fingers.replaceAll('0', '').length;
}

const chords = <Chord>[
  Chord('Em', '022000', '023000'),
  Chord('Am', 'x02210', '002310'),
  Chord('E', '022100', '023100'),
  Chord('A', 'x02220', '001230'),
  Chord('D', 'xx0232', '000132'),
  Chord('C', 'x32010', '032010'),
  Chord('G', '320003', '210003'),
  Chord('Dm', 'xx0231', '000231'),
  Chord('G', '320033', '210034', key: 'G2'),
  Chord('A', 'x02220', '002130', key: 'A2'),
  Chord('Em', '022000', '012000', key: 'Em2'),
  Chord('E7', '020100', '020100'),
  Chord('A7', 'x02020', '002030'),
  Chord('D7', 'xx0212', '000213'),
  Chord('Am7', 'x02010', '002010'),
  Chord('Em7', '020000', '020000'),
  Chord('Cmaj7', 'x32000', '032000'),
  Chord('Asus2', 'x02200', '001200'),
  Chord('Dsus2', 'xx0230', '000130'),
  Chord('Dsus4', 'xx0233', '000134'),
  Chord('Asus4', 'x02230', '001240'),
  Chord('Cadd9', 'x32033', '032014'),
  Chord('E5', '022xxx', '023000'),
  Chord('A5', 'x022xx', '002300'),
  Chord('F', 'xx3211', '003211', key: 'F4'),
  Chord('F', '133211', '134211'),
  Chord('G5', '355xxx', '134000'),
  Chord('B7', 'x21202', '021304'),
];
Chord shape(String id) => chords.firstWhere((c) => c.id == id);
