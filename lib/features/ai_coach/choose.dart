import '../../design_system/ui.dart';

class Choose extends StatelessWidget {
  const Choose({super.key});
  @override
  Widget build(BuildContext c) => Frame(c.t('coach'), [
    ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Stack(
        children: [
          Positioned.fill(child: Image.asset('assets/images/frets.png', fit: BoxFit.cover)),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0xf3090b0e)],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 88, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.t('free'), style: style(25, color: paper)),
                small,
                Hint(c.t('liveTip'), color: paper),
                gap,
                Primary(c.t('startNow'), () => c.open('live/free')),
              ],
            ),
          ),
        ],
      ),
    ),
    gap,
    Tile(
      Icons.forum_outlined,
      c.t('talk'),
      sub: c.t('localAdvice'),
      tone: c.purple,
      tap: () => c.open('talk'),
    ),
    Section(c.t('pickMode')),
    for (final a in [
      ('chords', Icons.grid_4x4_rounded, 'chords'),
      ('notes', Icons.music_note_outlined, 'live/setup'),
      ('rhythm', Icons.graphic_eq_rounded, 'live/pulse'),
      ('fingers', Icons.back_hand_outlined, 'live/shape-Am'),
      ('switcher', Icons.swap_horiz_rounded, 'switcher'),
      ('continue', Icons.school_outlined, 'live/${c.p.recommended.id}'),
    ]) ...[Tile(a.$2, c.t(a.$1), tap: () => c.open(a.$3)), small],
    Hint(c.t('explain')),
  ], tab: true);
}
