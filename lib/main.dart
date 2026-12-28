import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'design_system/ui.dart';
import 'features/ai_coach/cloud.dart';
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
  Cloud? cloud;
  try {
    cloud = await Cloud.initialize();
  } catch (_) {
    // A storage or backend initialization failure leaves guest mode available.
  }
  final progress = await _loadProfile(cloud?.accountId);
  runApp(_ProfileHost(progress, cloud));
}

Future<Progress> _loadProfile(String? accountId) async {
  final repo = PreferencesRepo(accountId: accountId);
  try {
    final stored = await repo.read();
    if (accountId != null && stored.isEmpty) {
      final guest = await PreferencesRepo().read();
      final prefs = Json.from(guest['prefs'] ?? {});
      for (final k in ['cloud', 'usedCloud', 'resume']) {
        prefs.remove(k);
      }
      return Progress(repo, {'prefs': prefs}, accountId);
    }
    return Progress(repo, stored, accountId);
  } catch (_) {
    return Progress(repo, const {}, accountId)..saveError = true;
  }
}

class _ProfileHost extends StatefulWidget {
  const _ProfileHost(this.initial, this.cloud);
  final Progress initial;
  final Cloud? cloud;

  @override
  State<_ProfileHost> createState() => _ProfileHostState();
}

class _ProfileHostState extends State<_ProfileHost> {
  late Progress _profile = widget.initial;
  int _revision = 0;
  bool _changedProfile = false;

  @override
  void initState() {
    super.initState();
    widget.cloud?.addListener(_onAuthChange);
    _onAuthChange();
  }

  Future<void> _onAuthChange() async {
    final revision = ++_revision;
    final id = widget.cloud?.accountId;
    if (id == _profile.accountId) return;
    await _profile.pending;
    if (!mounted || revision != _revision) return;
    final profile = await _loadProfile(id);
    if (!mounted || revision != _revision) {
      profile.dispose();
      return;
    }
    setState(() {
      _profile = profile;
      _changedProfile = true;
    });
  }

  @override
  void dispose() {
    widget.cloud?.removeListener(_onAuthChange);
    widget.cloud?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CloudScope(
    cloud: widget.cloud,
    child: guitarApp(_profile, openProfile: _changedProfile && _profile.onboarded),
  );
}

Widget guitarApp(Progress p, {bool openProfile = false}) => ProviderScope(
  key: ObjectKey(p),
  overrides: [progressProvider.overrideWith((ref) => p)],
  child: GuitarApp(openProfile: openProfile),
);

class GuitarApp extends ConsumerStatefulWidget {
  const GuitarApp({super.key, this.openProfile = false});
  final bool openProfile;
  @override
  ConsumerState<GuitarApp> createState() => _GuitarAppState();
}

class _GuitarAppState extends ConsumerState<GuitarApp> {
  late final router = makeRouter(
    ref.read(progressProvider).onboarded,
    openProfile: widget.openProfile,
  );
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
