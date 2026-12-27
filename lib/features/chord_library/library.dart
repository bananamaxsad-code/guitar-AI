import '../../design_system/ui.dart';
import '../../core/music.dart';
import 'diagram.dart';

class ChordBook extends StatefulWidget {
  final String? initial;
  const ChordBook({super.key, this.initial});
  @override
  State<ChordBook> createState() => _ChordBookState();
}

class _ChordBookState extends State<ChordBook> {
  late Chord current = shape(widget.initial ?? 'Em');
  @override
  Widget build(BuildContext c) {
    final forms = chords.where((s) => s.name == current.name).toList();
    final names = chords.map((s) => s.name).toSet();
    return Frame(c.t('chordBook'), [
      Wrap(
        spacing: 7,
        runSpacing: 4,
        children: [
          for (final name in names)
            ChoiceChip(
              label: Text(name),
              showCheckmark: false,
              selected: current.name == name,
              onSelected: (_) => setState(() => current = shape(name)),
            ),
        ],
      ),
      if (forms.length > 1)
        Wrap(
          spacing: 9,
          children: [
            for (int j = 0; j < forms.length; j++)
              ChoiceChip(
                label: Text('${c.t('form')} ${j + 1}'),
                selected: current == forms[j],
                onSelected: (_) => setState(() => current = forms[j]),
              ),
          ],
        ),
      gap,
      ShapeInfo(current),
      gap,
      Primary(c.t('practice'), () => c.open('live/shape-${current.id}')),
    ]);
  }
}

class ChangesPage extends StatefulWidget {
  const ChangesPage({super.key});
  @override
  State<ChangesPage> createState() => _ChangesPageState();
}

class _ChangesPageState extends State<ChangesPage> {
  final pair = ['Em', 'Am'];
  @override
  Widget build(BuildContext c) => Frame(c.t('switcher'), [
    Hint(c.t('changeBody')),
    gap,
    Row(
      children: [
        for (int i = 0; i < 2; i++) ...[
          if (i == 1) space,
          Expanded(
            child: Sheet(
              pad: 12,
              child: Column(
                children: [
                  DropdownButton<String>(
                    value: pair[i],
                    isExpanded: true,
                    items: [
                      for (final a in chords.where((v) => v.id == v.name && v.name != pair[1 - i]))
                        DropdownMenuItem(
                          value: a.name,
                          child: Text(a.name, style: style(20)),
                        ),
                    ],
                    onChanged: (v) => setState(() => pair[i] = v!),
                  ),
                  gap,
                  Diagram(shape(pair[i]), width: 118),
                ],
              ),
            ),
          ),
        ],
      ],
    ),
    gap,
    Primary(c.t('practice'), () => c.open('live/change-${pair.first}-${pair.last}')),
  ]);
}
