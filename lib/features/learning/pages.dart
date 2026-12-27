import '../../design_system/ui.dart';
import '../../core/music.dart';
import '../chord_library/diagram.dart';
import 'course.dart';

class LearningPage extends StatelessWidget {
  const LearningPage({super.key});
  @override
  Widget build(BuildContext c) {
    final p = c.p;
    final next = p.recommended;
    return Frame(c.t('learn'), [
      Sheet(
        child: Column(
          children: [
            Row(
              children: [
                Expanded(child: Text(c.t('course'), style: style(17))),
                Text('${p.done} / ${course.all.length}', style: style(17, color: c.accent)),
              ],
            ),
            gap,
            Meter(p.done / course.all.length),
          ],
        ),
      ),
      for (int m = 0; m < 9; m++) ...[
        Section('${m + 1}. ${c.t('modules$m')}'),
        Sheet(
          pad: 4,
          child: Column(
            children: [
              for (final l in course.all.where((l) => l.module == m))
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 4),
                  leading: CircleAvatar(
                    radius: 20,
                    backgroundColor: next.id == l.id ? mint : c.layer,
                    child: p.passed.contains(l.id)
                        ? Icon(Icons.done_rounded, color: next.id == l.id ? ink : c.accent)
                        : Text(
                            '${course.all.indexOf(l) + 1}',
                            style: style(15, color: next.id == l.id ? ink : c.dim),
                          ),
                  ),
                  title: Text(c.titleOf(l), style: style(16)),
                  trailing: Icon(
                    next.id == l.id ? Icons.play_circle_fill_rounded : Icons.chevron_right_rounded,
                    color: next.id == l.id ? c.accent : c.dim,
                  ),
                  onTap: () => c.open('lesson/${l.id}'),
                ),
            ],
          ),
        ),
      ],
    ], tab: true);
  }
}

class LessonPage extends StatelessWidget {
  final Lesson lesson;
  const LessonPage(this.lesson, {super.key});
  @override
  Widget build(BuildContext c) {
    final l = lesson;
    return Frame(c.t('modules${l.module}'), [
      if (l.id == 'meet') ...[
        ClipRRect(
          borderRadius: BorderRadius.circular(21),
          child: InteractiveViewer(
            maxScale: 5,
            child: Image.asset(
              'assets/images/instrument.png',
              semanticLabel: c.t('instrument'),
              fit: BoxFit.contain,
            ),
          ),
        ),
        small,
        Hint(c.t('zoom')),
      ] else
        ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Image.asset(
            l.shapes.isEmpty ? 'assets/images/studio.png' : 'assets/images/frets.png',
            height: 163,
            fit: BoxFit.cover,
          ),
        ),
      gap,
      Text(c.titleOf(l), style: style(29)),
      small,
      Text(c.bodyOf(l), style: style(16, weight: FontWeight.w500).copyWith(height: 1.52)),
      if (l.shapes.isNotEmpty) ...[
        Section(c.t('fingering')),
        for (final id in l.shapes) ...[ShapeInfo(shape(id)), small],
      ] else ...[
        gap,
        Sheet(
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 9,
            runSpacing: 10,
            children: [
              for (final s in l.steps)
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircleAvatar(
                      backgroundColor: c.layer,
                      child: Text('${s.target.string}', style: style(17, color: c.accent)),
                    ),
                    small,
                    Text(nameOf(s.target.midi)),
                  ],
                ),
            ],
          ),
        ),
      ],
      Section(c.t('check')),
      Hint(c.t('checkSub')),
      gap,
      Primary(c.t('startNow'), () {
        c.p.set('resume', l.id);
        c.open('live/${l.id}');
      }),
      small,
      Row(
        children: [
          Expanded(
            child: TextButton.icon(
              onPressed: () => c.open('live/free'),
              icon: const Icon(Icons.graphic_eq),
              label: Text(c.t('free')),
            ),
          ),
          Expanded(
            child: TextButton.icon(
              onPressed: () => c.open('tuner'),
              icon: const Icon(Icons.tune),
              label: Text(c.t('tuner')),
            ),
          ),
        ],
      ),
    ]);
  }
}
