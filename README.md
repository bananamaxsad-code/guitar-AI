# Guitar AI

Тренажёр для гитары на русском и английском. Настройте гитару, выберите один из 24 уроков и сыграйте упражнение. Тренер сопоставляет звук с заданием и при наличии камеры учитывает положение пальцев. Начать можно без регистрации и интернета. Все уроки и инструменты доступны каждому.

### Скачать Guitar AI 0.2.1 для Android 9+

| Вариант | Большинство телефонов | 32-битный ARM | Эмулятор |
|---|---|---|---|
| С аккаунтом Supabase | **[ARM64](https://github.com/bananamaxsad-code/guitar-AI/raw/refs/heads/main/dist/GuitarAI-online-arm64-v8a.apk)** | [ARMv7](https://github.com/bananamaxsad-code/guitar-AI/raw/refs/heads/main/dist/GuitarAI-online-armeabi-v7a.apk) | [x86-64](https://github.com/bananamaxsad-code/guitar-AI/raw/refs/heads/main/dist/GuitarAI-online-x86_64.apk) |
| Офлайн без доступа в интернет | [ARM64](https://github.com/bananamaxsad-code/guitar-AI/raw/refs/heads/main/dist/GuitarAI-arm64-v8a.apk) | [ARMv7](https://github.com/bananamaxsad-code/guitar-AI/raw/refs/heads/main/dist/GuitarAI-armeabi-v7a.apk) | [x86-64](https://github.com/bananamaxsad-code/guitar-AI/raw/refs/heads/main/dist/GuitarAI-x86_64.apk) |

У обеих сборок один идентификатор приложения и тестовая подпись. Гостевой режим доступен в каждой. [SHA-256](dist/SHA256SUMS.txt) · [Результаты тестов](docs/TEST_REPORT.md) · [Настройка сервера](docs/RELEASE_GUIDE.md#аккаунты-и-облачный-тренер)

Для первого входа в сетевой сборке выберите «Профиль» → «Аккаунт» → «Создать» → «Получить письмо». Откройте ссылку из последнего письма на том же телефоне. История гостя копируется с вашего согласия. Синхронизация запускается вручную.

**Ограничения тестового сервера.** Встроенная почта Supabase доставляет письма только участникам проекта. Для остальных адресов нужен [собственный SMTP](https://supabase.com/docs/guides/auth/auth-smtp). Облачные ответы требуют ключа OpenAI на сервере и согласия в аккаунте. При недоступности сервера тренер показывает локальную подсказку. Камера и микрофон обрабатываются на устройстве.

<p align="center">
  <img src="docs/emulator-home.png" width="31%" alt="План на сегодня">
  <img src="docs/screenshots/tuner.png" width="31%" alt="Настройка первой струны">
  <img src="docs/screenshots/chord.png" width="31%" alt="Аппликатура аккорда">
</p>

## Установка на телефон

1. Скачайте один APK. Для большинства современных Android-телефонов подходит ARM64. При подключении по USB архитектуру можно узнать командой `adb shell getprop ro.product.cpu.abi`.
2. Откройте скачанный файл на телефоне. Если Android запросит разрешение на установку из этого источника, разрешите её для браузера или файлового менеджера на время установки. После установки разрешение можно отключить.
3. Откройте Guitar AI, укажите опыт и ведущую руку или выберите «Пропустить». В тюнере нажмите «Включить микрофон» и сыграйте одну открытую струну.
4. На главной странице нажмите «Начать урок». Для проверки аккорда Am откройте «AI Coach» → «Постановка пальцев». Поставьте телефон горизонтально, включите камеру и микрофон. При первом обращении система запросит разрешения.
5. Для разметки грифа коснитесь четырёх пересечений в указанном порядке. Начните с шестой струны на верхнем порожке, затем шестая на пятом ладу, первая на пятом ладу и первая на порожке. Закрепите телефон и повторите разметку при смещении гитары. Можно заниматься только со звуком.

[Все скриншоты с эмулятора](docs/screenshots/README.md)

## Возможности

- Тюнер с выбором строя, струны и опорного A4. Метроном с акцентами и вводом темпа постукиванием.
- Библиотека аккордов со схемами для правшей и левшей, упражнение по отдельным струнам, чтение своего TXT.
- Уроки с демонстрациями, заданиями, ритмом, адаптацией темпа, историей и рекомендациями. Прогресс хранится на устройстве.
- Локальная обработка PCM и видеопотока. Android использует MediaPipe для поиска рук. Система воздерживается от оценки при слабом сигнале. Одновременное распознавание нескольких нот экспериментальное.
- Подсказки на экране и системная озвучка. Голосовые команды по кнопке зависят от локального распознавателя Android. В офлайн-APK нет разрешения на интернет. При подключении Supabase история синхронизируется по кнопке. Облачный диалог включается в настройках аккаунта.

## Запуск исходного проекта

Проверенная среда Windows включает Flutter 3.50.4 с Dart 3.14.4, Android SDK Platform 37, Build-Tools 36.0.0 и Android Studio. Проект компилирует Java и Kotlin для JVM 17. Установите [Flutter SDK](https://docs.flutter.dev/install) и [Android Studio](https://developer.android.com/studio), через SDK Manager добавьте также Platform-Tools и Command-line Tools. Добавьте в PATH каталог `bin` Flutter и `platform-tools` Android SDK.

В PowerShell на Windows или в терминале macOS выполните команды по очереди. Для телефона включите отладку по USB и подтвердите подключение. Для эмулятора запустите Android Virtual Device.

```sh
git clone https://github.com/bananamaxsad-code/guitar-AI.git
cd guitar-AI
flutter doctor -v
flutter doctor --android-licenses
flutter pub get
flutter devices
flutter run
```

При нескольких устройствах укажите `flutter run -d DEVICE_ID`. Для iOS на Mac установите Xcode и инструменты, указанные в [руководстве Flutter](https://docs.flutter.dev/platform-integration/ios/setup). После `flutter pub get` откройте `ios/Runner.xcworkspace`, выберите команду подписи и iPhone. Запустите через Xcode или `flutter run -d DEVICE_ID`. Реализация Apple Vision ещё не проверена на iOS.

### Проверка и сборка

Выполняйте команды последовательно. Flutter обновляет общий регистратор плагинов для разных типов сборки.

```sh
flutter analyze
flutter test
flutter build apk --release --split-per-abi
adb install -r build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

Для универсального файла выполните `flutter build apk --release`. Он появится в `build/app/outputs/flutter-apk/app-release.apk`. Подпись, команды интеграционных тестов и запуск сервера описаны в [инструкции](docs/RELEASE_GUIDE.md). Для офлайн-режима ключи не нужны. Сборке с аккаунтами нужны публичный URL проекта и публикуемый ключ Supabase. Ключ OpenAI хранится в секретах Edge Function. Шаблон публичных настроек находится в [.env.example](.env.example).

## Материалы проекта

| Раздел | Ссылки |
|---|---|
| Проектирование | [Исследование](docs/PRODUCT_RESEARCH.md) · [Дизайн](docs/DESIGN_SYSTEM.md) · [Архитектура](docs/ARCHITECTURE.md) · [Skills](docs/SKILLS.md) |
| Практика | [Уроки](docs/LESSON_ENGINE.md) · [Звук](docs/AUDIO_ENGINE.md) · [Камера](docs/COMPUTER_VISION.md) · [Совместная оценка](docs/SENSOR_FUSION.md) · [Тренер](docs/AI_COACH.md) |
| Качество | [Приватность](docs/PRIVACY.md) · [Производительность](docs/PERFORMANCE.md) · [Проверка моделей](docs/MODEL_VALIDATION.md) · [Тесты](docs/TEST_REPORT.md) · [План развития](docs/ROADMAP.md) |
| Ресурсы | [Гитара в Blender](design/Guitar.blend) · [Скрипт построения](scripts/guitar_model.py) · [Лицензии](docs/licenses/) |
