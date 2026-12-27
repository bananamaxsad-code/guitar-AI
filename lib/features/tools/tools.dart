import 'dart:math' as math;

import 'package:file_selector/file_selector.dart';

import '../../core/music.dart';
import '../../design_system/ui.dart';
import '../metronome/sound.dart';

class ToolsPage extends StatelessWidget {
  const ToolsPage({super.key});
  @override
  Widget build(BuildContext c) => Frame(c.t('tools'), [
    for (final a in [
      ('tuner', Icons.graphic_eq_rounded),
      ('metronome', Icons.timer_outlined),
      ('chordBook', Icons.grid_4x4_rounded),
      ('neck', Icons.linear_scale_rounded),
      ('noteBook', Icons.music_note_outlined),
      ('ear', Icons.hearing_rounded),
      ('switcher', Icons.swap_horiz_rounded),
      ('theory', Icons.auto_stories_outlined),
      ('import', Icons.file_open_outlined),
    ]) ...[
      Tile(
        a.$2,
        c.t(a.$1),
        tone: ['tuner', 'chordBook', 'ear', 'theory'].contains(a.$1) ? c.accent : c.purple,
        tap: () => c.open(a.$1 == 'chordBook' ? 'chords' : a.$1),
      ),
      const SizedBox(height: 10),
    ],
  ], tab: true);
}

class ReferencePage extends StatefulWidget {
  final String mode;
  const ReferencePage(this.mode, {super.key});
  @override
  State<ReferencePage> createState() => _ReferencePageState();
}

class _ReferencePageState extends State<ReferencePage> with WidgetsBindingObserver {
  int index = 0, fret = 0, answer = math.Random().nextInt(6);
  int? chosen;
  String? file;
  Playback? playback;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) playback?.stop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    playback?.dispose();
    super.dispose();
  }

  Future<void> listen(int midi) async {
    try {
      await (playback ??= Playback()).play(hz: frequency(midi, context.p.a4));
    } catch (_) {
      if (mounted) context.message(context.t('error'));
    }
  }

  Future<void> read() async {
    try {
      final f = await openFile(
        acceptedTypeGroups: [
          const XTypeGroup(
            label: 'TXT',
            extensions: ['txt'],
            uniformTypeIdentifiers: ['public.plain-text'],
            mimeTypes: ['text/plain'],
          ),
        ],
      );
      if (f == null) return;
      if (await f.length() > 262144) throw FormatException();
      final data = await f.readAsString();
      if (mounted) setState(() => file = data);
    } catch (_) {
      if (mounted) context.message(context.t('fileError'));
    }
  }

  @override
  Widget build(BuildContext c) {
    final a4 = c.p.a4;
    final value = standard[index] + fret;
    return Frame(c.t(widget.mode), switch (widget.mode) {
      'import' => [
        Hint(c.t('fileTip')),
        gap,
        Primary(c.t('openFile'), read, icon: Icons.file_open_outlined),
        if (file != null) ...[
          gap,
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SelectableText(file!, style: const TextStyle(fontFamily: 'monospace')),
          ),
        ],
      ],
      'theory' => [
        for (int i = 0; i < 6; i++) ...[
          Sheet(
            pad: 4,
            child: ExpansionTile(
              title: Text(c.t('theory$i'), style: style(16)),
              childrenPadding: const EdgeInsets.fromLTRB(17, 0, 17, 17),
              children: [Hint(c.t('text$i'))],
            ),
          ),
          small,
        ],
      ],
      'ear' => [
        Sheet(
          child: Column(
            children: [
              Icon(Icons.hearing_rounded, color: c.purple, size: 64),
              gap,
              Text(c.t('quiz'), style: style(21), textAlign: TextAlign.center),
              gap,
              Primary(c.t('hear'), () => listen(standard[answer]), icon: Icons.volume_up_rounded),
              gap,
              Wrap(
                spacing: 8,
                children: [
                  for (int i = 0; i < 6; i++)
                    ChoiceChip(
                      label: Text(nameOf(standard[i])),
                      selected: chosen == i,
                      onSelected: (_) => setState(() => chosen = i),
                    ),
                ],
              ),
              gap,
              if (chosen != null)
                Text(
                  c.t(chosen == answer ? 'rightAnswer' : 'tryAgain'),
                  style: style(18, color: c.accent),
                ),
              TextButton(
                onPressed: () {
                  setState(() {
                    answer = (answer + 1 + math.Random().nextInt(5)) % 6;
                    chosen = null;
                  });
                  listen(standard[answer]);
                },
                child: Text(c.t('newNote')),
              ),
            ],
          ),
        ),
      ],
      'noteBook' => [
        for (int i = 36; i <= 88; i++)
          ListTile(
            leading: Text(nameOf(i), style: style(17, color: c.accent)),
            title: Text('${frequency(i, a4).toStringAsFixed(2)} ${c.t('hz')}'),
            trailing: const Icon(Icons.volume_up_outlined),
            onTap: () => listen(i),
          ),
      ],
      _ => [
        Sheet(
          child: Column(
            children: [
              Text(nameOf(value), style: style(45, color: c.accent)),
              Text(
                '${c.t('string')} ${6 - index}  ·  ${c.t('fret')} $fret  ·  ${frequency(value, a4).toStringAsFixed(1)} ${c.t('hz')}',
              ),
              small,
              TextButton.icon(
                onPressed: () => listen(value),
                icon: const Icon(Icons.volume_up),
                label: Text(c.t('playSound')),
              ),
            ],
          ),
        ),
        gap,
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          reverse: c.p.left,
          child: Column(
            children: [
              for (int i = 5; i >= -1; i--)
                Row(
                  textDirection: c.p.left ? TextDirection.rtl : TextDirection.ltr,
                  children: [
                    for (int j = 0; j <= 12; j++)
                      if (i < 0)
                        SizedBox(
                          width: 48.0 + 40 * math.pow(2, -j / 12),
                          child: Center(child: Text('$j')),
                        )
                      else
                        Semantics(
                          button: true,
                          label: '${c.t('string')} ${6 - i}, ${c.t('fret')} $j',
                          child: InkWell(
                            onTap: () {
                              setState(() {
                                index = i;
                                fret = j;
                              });
                              listen(standard[i] + j);
                            },
                            child: Container(
                              width: 48.0 + 40 * math.pow(2, -j / 12),
                              height: 54,
                              decoration: BoxDecoration(
                                color: j == 0 ? c.layer : c.panel,
                                border: Border(
                                  right: BorderSide(color: c.dim, width: j == 0 ? 4 : 1),
                                ),
                              ),
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  Container(height: 2.7 - i * .34, color: c.dim),
                                  Container(
                                    width: 36,
                                    height: 36,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: index == i && fret == j ? mint : c.layer,
                                    ),
                                    child: Text(
                                      nameOf(standard[i] + j, octave: false),
                                      style: style(13, color: index == i && fret == j ? ink : c.fg),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                  ],
                ),
            ],
          ),
        ),
      ],
    });
  }
}
