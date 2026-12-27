import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'design_system/ui.dart';
import 'app/router.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarContrastEnforced: false,
      systemNavigationBarIconBrightness: Brightness.light,
      statusBarIconBrightness: Brightness.light,
    ),
  );
  final repo = PreferencesRepo();
  Progress p;
  try {
    p = Progress(repo, await repo.read());
  } catch (_) {
    p = Progress(repo)..saveError = true;
  }
  runApp(guitarApp(p));
}

Widget guitarApp(Progress p) =>
    ProviderScope(overrides: [progressProvider.overrideWith((ref) => p)], child: const GuitarApp());

class GuitarApp extends ConsumerStatefulWidget {
  const GuitarApp({super.key});
  @override
  ConsumerState<GuitarApp> createState() => _GuitarAppState();
}

class _GuitarAppState extends ConsumerState<GuitarApp> {
  late final router = makeRouter(ref.read(progressProvider).onboarded);
  late final dark = theme(false), light = theme(true);
  @override
  void dispose() {
    router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(progressProvider);
    return Scope(
      notifier: p,
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        title: 'Guitar AI',
        theme: light,
        darkTheme: dark,
        themeMode: p.light ? ThemeMode.light : ThemeMode.dark,
        locale: Locale(p.english ? 'en' : 'ru'),
        supportedLocales: const [Locale('ru'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        routerConfig: router,
      ),
    );
  }
}
