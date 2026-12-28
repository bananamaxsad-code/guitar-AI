import '../design_system/ui.dart';
import '../features/onboarding/onboarding.dart';
import '../features/learning/pages.dart';
import '../features/learning/course.dart';
import '../features/home/home.dart';
import '../features/ai_coach/choose.dart';
import '../features/ai_coach/conversation.dart';
import '../features/live_practice/live.dart';
import '../features/tools/tools.dart';
import '../features/chord_library/library.dart';
import '../features/profile/profile.dart';
import '../features/profile/account.dart';
import '../features/tuner/tuner.dart';
import '../features/metronome/metronome.dart';

const tabs = [
  ('home', Icons.home_outlined, Icons.home_rounded),
  ('learn', Icons.menu_book_outlined, Icons.menu_book_rounded),
  ('coach', Icons.graphic_eq_rounded, Icons.graphic_eq_rounded),
  ('tools', Icons.tune_rounded, Icons.tune_rounded),
  ('profile', Icons.person_outline_rounded, Icons.person_rounded),
];

GoRouter makeRouter(bool ready, {bool openProfile = false}) => GoRouter(
  initialLocation: ready ? (openProfile ? '/profile' : '/home') : '/intro',
  routes: [
    GoRoute(path: '/intro', builder: (_, _) => const Onboarding()),
    ShellRoute(
      builder: (c, s, child) => Tabs(s.uri.path.substring(1), child),
      routes: [
        for (int i = 0; i < tabs.length; i++)
          GoRoute(
            path: '/${tabs[i].$1}',
            pageBuilder: (_, s) => NoTransitionPage(
              key: s.pageKey,
              child: const [HomePage(), LearningPage(), Choose(), ToolsPage(), Profile()][i],
            ),
          ),
      ],
    ),
    GoRoute(
      path: '/lesson/:id',
      builder: (_, s) => LessonPage(course.find(s.pathParameters['id']!)),
    ),
    GoRoute(path: '/live/:id', builder: (_, s) => LivePage(course.find(s.pathParameters['id']!))),
    GoRoute(path: '/result/:id', builder: (_, s) => Results(s.pathParameters['id']!)),
    GoRoute(path: '/account', builder: (_, _) => const AccountPage()),
    GoRoute(path: '/talk', builder: (_, _) => const Conversation()),
    GoRoute(path: '/tuner', builder: (_, _) => const Tuner()),
    GoRoute(path: '/metronome', builder: (_, _) => const Metronome()),
    GoRoute(path: '/chords', builder: (_, _) => const ChordBook()),
    GoRoute(
      path: '/chords/:id',
      builder: (_, s) => ChordBook(initial: s.pathParameters['id']),
    ),
    GoRoute(path: '/switcher', builder: (_, _) => const ChangesPage()),
    for (final mode in ['theory', 'neck', 'noteBook', 'ear', 'import'])
      GoRoute(path: '/$mode', builder: (_, _) => ReferencePage(mode)),
  ],
);

class Tabs extends StatelessWidget {
  final String current;
  final Widget child;
  const Tabs(this.current, this.child, {super.key});
  @override
  Widget build(BuildContext c) {
    final compact = MediaQuery.sizeOf(c).width < 365 || MediaQuery.textScalerOf(c).scale(12) > 15;
    return Scaffold(
      body: child,
      bottomNavigationBar: Material(
        color: c.panel,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 6),
            child: Row(
              children: [
                for (final tab in tabs)
                  Expanded(
                    child: Semantics(
                      selected: current == tab.$1,
                      button: true,
                      child: InkWell(
                        onTap: () => c.go('/${tab.$1}'),
                        borderRadius: BorderRadius.circular(14),
                        child: Tooltip(
                          message: c.t(tab.$1),
                          child: SizedBox(
                            height: 62,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (tab.$1 == 'coach')
                                  Container(
                                    width: 45,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: mint,
                                      borderRadius: BorderRadius.circular(13),
                                    ),
                                    child: Icon(tab.$2, color: ink, size: 25),
                                  )
                                else
                                  SizedBox(
                                    height: 34,
                                    child: Icon(
                                      current == tab.$1 ? tab.$3 : tab.$2,
                                      color: current == tab.$1 ? c.accent : c.dim,
                                      size: 25,
                                    ),
                                  ),
                                if (!compact || current == tab.$1)
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      c.t(tab.$1),
                                      style: style(
                                        11.5,
                                        color: current == tab.$1 ? c.accent : c.dim,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
