import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:guitar_ai/main.dart';
import 'package:guitar_ai/app/router.dart';
import 'package:guitar_ai/design_system/ui.dart';
import 'package:guitar_ai/features/learning/course.dart';
import 'package:guitar_ai/features/chord_library/diagram.dart';

class Local implements ProgressRepository {
  Json data = {};
  @override
  Future<Json> read() async => data;
  @override
  Future<void> write(Json value) async {
    data = value;
  }
}

Future<void> showApp(
  WidgetTester t,
  Progress p, {
  Size size = const Size(410, 890),
  double scale = 1,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(() {
    t.view.resetPhysicalSize();
    t.view.resetDevicePixelRatio();
    t.platformDispatcher.clearTextScaleFactorTestValue();
  });
  await t.pumpWidget(guitarApp(p));
  await t.pumpAndSettle();
}

Future<void> tapText(WidgetTester t, String label) async {
  final found = find.text(label).first;
  await t.ensureVisible(found);
  await t.pumpAndSettle();
  await t.tap(found);
  await t.pumpAndSettle();
}

Future<void> back(WidgetTester t) async {
  await t.binding.handlePopRoute();
  await t.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final loader = FontLoader('Manrope')..addFont(rootBundle.load('assets/fonts/Manrope.ttf'));
    await loader.load();
  });
  testWidgets('Complete onboarding, mirrored setup, goal and lesson route', (t) async {
    final p = Progress(Local());
    await showApp(t, p);
    for (final a in [
      'Уже немного играю',
      'Меньше года',
      'Акустическая',
      'Левша',
      'Рок',
      'Чувство ритма',
      '15 мин',
    ]) {
      await tapText(t, a);
      await tapText(t, a == '15 мин' ? 'Перейти к занятиям' : 'Дальше');
    }
    expect(p.goal, 15);
    expect(p.left, true);
    expect(p.onboarded, true);
    await tapText(t, 'Начать урок');
    await tapText(t, 'Начать занятие');
    await tapText(t, 'С камерой');
    expect(find.text('Только звук'), findsOneWidget);
    await back(t);
    await back(t);
    expect(find.text('Продолжить'), findsOneWidget);
  });
  testWidgets('Guest, tuner reference, metronome controls, tools, lesson and chord navigation', (
    t,
  ) async {
    final p = Progress(Local());
    await showApp(t, p);
    await tapText(t, 'Пропустить');
    await tapText(t, 'Тюнер');
    await tapText(t, 'A2');
    expect(find.textContaining('110.00'), findsOneWidget);
    await back(t);
    await tapText(t, 'Метроном');
    await t.tap(find.byIcon(Icons.add_rounded));
    await t.pumpAndSettle();
    expect(find.text('81'), findsOneWidget);
    await tapText(t, '3');
    await back(t);
    await tapText(t, 'Обучение');
    await tapText(t, 'Открытые струны');
    await back(t);
    await tapText(t, 'AI Coach');
    await tapText(t, 'Аккорды');
    await tapText(t, 'Am');
    expect(t.widget<Diagram>(find.byType(Diagram)).chord.id, 'Am');
    await back(t);
    await tapText(t, 'Инструменты');
    await tapText(t, 'Интерактивный гриф');
    expect(find.text('E2'), findsOneWidget);
    await back(t);
    await tapText(t, 'Профиль');
    expect(find.text('Освоение навыков'), findsOneWidget);
  });
  for (final size in [const Size(320, 620), const Size(825, 380), const Size(950, 1250)]) {
    testWidgets('Adaptive screens at $size, larger English text and left-handed light theme', (
      t,
    ) async {
      final p = Progress(Local(), {
        'prefs': {'english': true, 'left': true, 'light': true},
      });
      await showApp(t, p, size: size, scale: 1.28);
      await tapText(t, 'Skip');
      final router = GoRouter.of(t.element(find.byType(Tabs)));
      for (final path in [
        '/learn',
        '/tools',
        '/profile',
        '/coach',
        '/home',
        '/tuner',
        '/metronome',
        '/chords',
        '/switcher',
        '/lesson/shape-Am',
        '/live/shape-Am',
        '/theory',
        '/ear',
        '/noteBook',
        '/neck',
        '/import',
      ]) {
        router.go(path);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: path);
      }
    });
  }
  testWidgets('All lessons have both languages and a real target', (t) async {
    for (final l in course.all) {
      expect(l.steps, isNotEmpty);
      if (!l.id.contains('-')) {
        expect(messages[l.id], isNotNull);
        expect(messages['${l.id}Body'], isNotNull);
      }
    }
  });
}
