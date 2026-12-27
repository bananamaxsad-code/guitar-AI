import '../../design_system/ui.dart';
import '../../core/music.dart';
import '../learning/course.dart';
import '../chord_library/diagram.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});
  @override
  Widget build(BuildContext c) {
    final p = c.p, l = p.recommended;
    final index = course.all.indexWhere((v) => v.id == l.id);
    final list = p.learned.take(5).toList();
    final shortcuts = [
      ('tuner', Icons.graphic_eq_rounded, c.accent),
      ('metronome', Icons.timer_outlined, c.purple),
      ('chords', Icons.grid_4x4_rounded, c.light ? const Color(0xff9a5c00) : amber),
    ];
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(19, 10, 19, 32),
              children: [
                Row(
                  children: [
                    const PickLogo(size: 35),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text('Guitar AI', style: style(24, weight: FontWeight.w800)),
                    ),
                    IconButton.filledTonal(
                      style: IconButton.styleFrom(backgroundColor: c.panel, foregroundColor: c.fg),
                      onPressed: () => c.open('tuner'),
                      icon: const Icon(Icons.tune_rounded),
                      tooltip: c.t('tuner'),
                    ),
                  ],
                ),
                const SizedBox(height: 23),
                Row(
                  children: [
                    Expanded(
                      child: Text(c.t('forToday'), style: style(26, weight: FontWeight.w800)),
                    ),
                    Icon(
                      Icons.local_fire_department_rounded,
                      color: p.streak > 0 ? amber : c.dim,
                      size: 21,
                    ),
                    const SizedBox(width: 5),
                    Text('${p.streak}', style: style(17, color: c.dim)),
                  ],
                ),
                gap,
                ClipRRect(
                  borderRadius: BorderRadius.circular(26),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Image.asset(
                          'assets/images/studio.png',
                          fit: BoxFit.cover,
                          alignment: Alignment.centerRight,
                        ),
                      ),
                      const Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Color(0xe2090c0e), Color(0x9a090c0e), Colors.transparent],
                              stops: [0, .48, 1],
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(21),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              index == -1
                                  ? c.t('practice').toUpperCase()
                                  : '${c.t('lesson').toUpperCase()}  ${(index + 1).toString().padLeft(2, '0')}   /   ${course.all.length}',
                              style: style(12, color: mint, spacing: 1.55, weight: FontWeight.w800),
                            ),
                            const SizedBox(height: 13),
                            FractionallySizedBox(
                              widthFactor: .74,
                              child: Text(
                                c.titleOf(l),
                                style: style(
                                  30,
                                  color: paper,
                                  weight: FontWeight.w800,
                                ).copyWith(height: 1.12),
                              ),
                            ),
                            const SizedBox(height: 21),
                            Primary(
                              c.t(p.prefs.containsKey('resume') ? 'continue' : 'begin'),
                              () => c.open('lesson/${l.id}'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Sheet(
                  pad: 16,
                  tap: () => c.go('/profile'),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Icon(Icons.track_changes_rounded, color: c.accent, size: 21),
                          const SizedBox(width: 8),
                          Expanded(child: Text(c.t('todayGoal'), style: style(15))),
                          Text(
                            '${p.today ~/ 60} / ${p.goal} ${c.t('min')}',
                            style: style(14, color: c.dim),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Meter(p.today / (60 * p.goal)),
                    ],
                  ),
                ),
                Section(c.t('shortcuts')),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final s in shortcuts) ...[
                        if (s != shortcuts.first) const SizedBox(width: 10),
                        Expanded(
                          child: Sheet(
                            tap: () => c.open(s.$1),
                            pad: 8,
                            radius: 19,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                small,
                                Icon(s.$2, color: s.$3, size: 30),
                                small,
                                Text(c.t(s.$1), style: style(13), textAlign: TextAlign.center),
                                const SizedBox(height: 6),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                gap,
                Tile(
                  Icons.multitrack_audio_rounded,
                  c.t('coach'),
                  sub: c.t('coachSub'),
                  tone: c.purple,
                  tap: () => c.go('/coach'),
                ),
                Section(c.t('recommend')),
                Tile(
                  Icons.replay_rounded,
                  c.titleOf(p.review),
                  sub: c.t('modules${p.review.module}'),
                  tap: () => c.open('lesson/${p.review.id}'),
                ),
                if (list.isNotEmpty) ...[
                  Section(c.t('myChords')),
                  SizedBox(
                    height: 160,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: list.length,
                      separatorBuilder: (_, _) => space,
                      itemBuilder: (_, i) => Sheet(
                        pad: 12,
                        tap: () => c.open('chords/${list[i]}'),
                        child: Column(
                          children: [
                            Text(shape(list[i]).name, style: style(17)),
                            small,
                            Diagram(shape(list[i]), width: 87),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
                Section(c.t('recent')),
                if (p.history.isEmpty) Hint(c.t('noHistory')),
                for (final s in p.history.take(3)) ...[Recent(s), small],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class Recent extends StatelessWidget {
  final Session item;
  const Recent(this.item, {super.key});
  @override
  Widget build(BuildContext c) {
    final d = item.date;
    return Tile(
      item.finished ? Icons.check_rounded : Icons.history_rounded,
      c.titleOf(course.find(item.lesson)),
      sub: '${d.day}.${d.month.toString().padLeft(2, '0')}  ·  ${duration(item.seconds)}',
      end: Text(percent(item.ratio), style: style(16, color: c.accent)),
      tap: () => c.open('result/${item.id}'),
    );
  }
}
