import '../../design_system/ui.dart';

class Onboarding extends StatefulWidget {
  const Onboarding({super.key});
  @override
  State<Onboarding> createState() => _OnboardingState();
}

class _OnboardingState extends State<Onboarding> {
  int page = 0;
  static const labels = [
    'onTitle',
    'onYears',
    'onGuitar',
    'onHand',
    'onGenre',
    'onFocus',
    'onGoal',
  ];
  static const keys = ['level', 'years', 'guitar', 'left', 'genre', 'focus', 'goal'];
  static const choices = [
    ['lvl0', 'lvl1', 'lvl2', 'lvl3', 'lvl4'],
    ['years0', 'years1', 'years2', 'years3'],
    ['guitar0', 'guitar1', 'guitar2'],
    ['right', 'left'],
    ['genre0', 'genre1', 'genre2', 'genre3', 'genre4'],
    ['focus0', 'focus1', 'focus2', 'focus3'],
    ['5', '10', '15', '20', '30'],
  ];
  final answers = <String, dynamic>{};
  void done({bool skip = false}) {
    final p = context.p;
    if (!skip) {
      p.prefs.addAll(answers);
      p.prefs.remove('resume');
    }
    p.set('onboarded', true);
    context.go('/home');
  }

  @override
  Widget build(BuildContext c) {
    final p = c.p;
    final key = keys[page];
    final selected =
        answers[key] ??
        p.prefs[key] ??
        (page == 3
            ? false
            : page == 6
            ? 10
            : 0);
    final wide = MediaQuery.sizeOf(c).aspectRatio > 1.15;
    final head = Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          page == 2 || page == 3 ? 'assets/images/frets.png' : 'assets/images/studio.png',
          fit: BoxFit.cover,
          alignment: Alignment.centerRight,
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.black54, Colors.transparent, Theme.of(c).scaffoldBackgroundColor],
              stops: const [0, .54, 1],
            ),
          ),
        ),
        SafeArea(
          bottom: false,
          child: Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(19, 5, 12, 0),
              child: Row(
                children: [
                  if (page == 0) ...[
                    const PickLogo(),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Guitar AI',
                          maxLines: 1,
                          style: style(21, color: paper, weight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ] else
                    IconButton(
                      onPressed: () => setState(() => page--),
                      icon: const Icon(Icons.arrow_back_rounded, color: paper),
                      tooltip: c.t('back'),
                    ),
                  if (page != 0) const Spacer(),
                  TextButton(
                    onPressed: () => p.set('english', !p.english),
                    child: Text(p.english ? 'RU' : 'EN', style: style(14, color: mint)),
                  ),
                  TextButton(
                    onPressed: () => done(skip: true),
                    child: Text(c.t('guest'), style: style(14, color: paper)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
    final form = Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22),
          child: Row(
            children: [
              for (int i = 0; i < 7; i++)
                Expanded(
                  child: AnimatedContainer(
                    duration: c.motion,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    height: 4,
                    decoration: BoxDecoration(
                      color: i <= page ? c.accent : c.layer,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: AnimatedSwitcher(
            duration: c.motion,
            child: ListView(
              key: ValueKey(page),
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 10),
              children: [
                Text(c.t(labels[page]), style: style(27, weight: FontWeight.w800)),
                small,
                Hint(c.t(page == 0 ? 'onIntro' : 'onTip')),
                gap,
                for (int i = 0; i < choices[page].length; i++)
                  Builder(
                    builder: (c) {
                      final label = choices[page][i];
                      final dynamic value = page == 3
                          ? i == 1
                          : page == 6
                          ? int.parse(label)
                          : i;
                      final active = selected == value;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 9),
                        child: Semantics(
                          selected: active,
                          button: true,
                          child: Material(
                            shape: RoundedRectangleBorder(
                              side: BorderSide(
                                color: active ? c.accent : Colors.transparent,
                                width: 1.4,
                              ),
                              borderRadius: BorderRadius.circular(17),
                            ),
                            color: active ? c.accent.withValues(alpha: .09) : c.panel,
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () => setState(() => answers[key] = value),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 15),
                                child: Row(
                                  children: [
                                    if (page == 0) ...[
                                      Row(
                                        crossAxisAlignment: CrossAxisAlignment.end,
                                        children: [
                                          for (int j = 0; j < 5; j++)
                                            Container(
                                              width: 3.5,
                                              height: 6 + j * 3.2,
                                              margin: const EdgeInsets.only(right: 2),
                                              decoration: BoxDecoration(
                                                borderRadius: BorderRadius.circular(3),
                                                color: j <= i
                                                    ? (active ? c.accent : c.fg)
                                                    : c.dim.withValues(alpha: .25),
                                              ),
                                            ),
                                        ],
                                      ),
                                      space,
                                    ],
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            page == 6 ? '$label ${c.t('min')}' : c.t(label),
                                            style: style(15.5, color: active ? c.accent : c.fg),
                                          ),
                                          if (page == 3) Hint(c.t('${label}Tip')),
                                        ],
                                      ),
                                    ),
                                    Icon(
                                      active ? Icons.check_circle_rounded : Icons.circle_outlined,
                                      color: active ? c.accent : c.dim.withValues(alpha: .5),
                                      size: 22,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 8, 22, 14),
          child: SizedBox(
            width: double.infinity,
            child: Primary(c.t(page == 6 ? 'ready' : 'next'), () {
              answers[key] = selected;
              if (page == 6) {
                done();
              } else {
                setState(() => page++);
              }
            }, icon: Icons.arrow_forward_rounded),
          ),
        ),
      ],
    );
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: wide ? 1050 : 640),
          child: wide
              ? Row(
                  children: [
                    Expanded(child: head),
                    Expanded(child: SafeArea(child: form)),
                  ],
                )
              : Column(
                  children: [
                    SizedBox(
                      height: (MediaQuery.sizeOf(c).height * .29).clamp(112, 300),
                      child: head,
                    ),
                    Expanded(child: SafeArea(top: false, child: form)),
                  ],
                ),
        ),
      ),
    );
  }
}
