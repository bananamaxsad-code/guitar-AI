# Сборка и выпуск

## Проверки перед сборкой

Начните с [подготовки SDK](../README.md). Запускайте команды в корне проекта. У Android-тестов и релизной сборки разные регистраторы плагинов, поэтому завершите одну команду до запуска следующей.

```sh
flutter doctor -v
flutter pub get
flutter analyze
flutter test
```

[Интеграционные тесты](https://docs.flutter.dev/testing/integration-tests) требуют отдельного тестового Android-устройства с камерой и микрофоном. Ниже выбран Android 15 x86-64 с идентификатором `emulator-5554`. Используйте чистый эмулятор, чтобы избежать конфликта версии и подписи. Предварительная установка позволяет выдать разрешения до начала тестов.

```sh
flutter build apk --debug --target-platform android-x64
adb -s emulator-5554 install -r build/app/outputs/flutter-apk/app-debug.apk
adb -s emulator-5554 shell pm grant studio.guitarai.guitar_ai android.permission.CAMERA
adb -s emulator-5554 shell pm grant studio.guitarai.guitar_ai android.permission.RECORD_AUDIO
flutter test integration_test/app_test.dart -d emulator-5554 --no-pub -r expanded
```

Для проверки распознавания используется [тестовая фотография Google](https://storage.googleapis.com/mediapipe-assets/pointing_up.jpg). При наличии сети на эмуляторе тест получает её автоматически. Если сеть доступна только на компьютере, временно поместите изображение в `assets/images/pointing_up.jpg` в отдельной копии проекта. SHA-256 исходника равен `ecf8ca2611d08fa25948a4fc10710af9120e88243a54da6356bacea17ff3e36e`. Удалите тестовую фотографию до релизной сборки. Каталог изображений целиком включается в Flutter bundle.

Для проверки сервера без облачных учётных данных установите Node.js с npm. Локальный PostgreSQL работает через PGlite. Второй тест использует Deno через npx.

```sh
npm ci --prefix supabase/tests --ignore-scripts
node supabase/tests/isolation.mjs
npx --yes deno test --allow-env=WS_NO_BUFFER_UTIL,WS_NO_UTF_8_VALIDATE,NODE_ENV --check --node-modules-dir=none --lock=supabase/functions/deno.lock supabase/functions/guitar-coach/index_test.ts
```

## Android

```sh
flutter build apk --release --split-per-abi
adb shell getprop ro.product.cpu.abi
adb install -r build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
adb shell am start -W -n studio.guitarai.guitar_ai/.MainActivity
```

Для 32-битных телефонов замените `arm64-v8a` на `armeabi-v7a`, для эмулятора x86-64 на `x86_64`. Универсальный APK создаётся командой `flutter build apk --release`. В Git загружены три отдельных APK в [dist](../dist/). Для сверки выполните в PowerShell `Get-FileHash dist/*.apk -Algorithm SHA256` и сравните с [контрольными суммами](../dist/SHA256SUMS.txt).

После установки **обязательно откройте упражнение с камерой**. Проверьте появление сообщения `HandLandmarker VIDEO inference completed` через `adb logcat -s GuitarVision`, поворот, паузу и возобновление. R8 может повлиять на классы Room, стек вызовов Flogger и JNI-поля пакетов MediaPipe. Правила сохранения находятся в `android/app/proguard-rules.pro`. При сборке без двух публичных настроек манифест `src/offline` удаляет доступ к сети. Проверяйте разрешения через `aapt dump permissions`, подпись через `apksigner verify --verbose`.

### Подпись

Без `android/key.properties` Gradle применяет ключ отладки. Такие APK предназначены для испытаний. Для магазина создайте и сохраните собственный ключ согласно [руководству Flutter](https://docs.flutter.dev/deployment/android). Укажите локально в `android/key.properties` свойства `storeFile` (абсолютный путь или путь от каталога android), `storePassword`, `keyAlias` и `keyPassword`. Не добавляйте файл, ключ и пароли в Git. Соберите `flutter build appbundle --release` и проверьте подпись. Перед переходом на другую подпись экспортируйте прогресс. Для Android пакеты с несовместимыми подписями не являются обновлением друг друга.

## Необязательная конфигурация сервера

По умолчанию ничего развёртывать не требуется. Для отдельного тестового проекта выполните следующие действия.

1. В Supabase включите [анонимный вход](https://supabase.com/docs/guides/auth/auth-anonymous), настройте защиту от автоматических регистраций. В SQL Editor последовательно примените [001_initial.sql](../supabase/migrations/001_initial.sql) и [002_session_integrity.sql](../supabase/migrations/002_session_integrity.sql) на новой базе. Проверьте [политики RLS](https://supabase.com/docs/guides/database/postgres/row-level-security) с двумя разными пользователями.
2. Создайте приватный файл секретов вне репозитория. Добавьте в него серверный `OPENAI_API_KEY` и при необходимости `OPENAI_REALTIME_MODEL` с именем доступной модели. Убедитесь, что у Edge Function есть серверные переменные `SUPABASE_URL` и `SUPABASE_SERVICE_ROLE_KEY`. Сервисный ключ никогда не передаётся приложению.
3. Установите [Supabase CLI](https://supabase.com/docs/guides/local-development/cli/getting-started). Выполните команды ниже, подставив идентификатор проекта и путь к приватному файлу. Флаг `--no-verify-jwt` передаёт проверку токена обработчику `auth.getUser`. Не отключайте эту проверку в функции. Проверьте ответы 401 при отсутствии заголовка Authorization и 405 для GET.

```sh
supabase login
supabase link --project-ref PROJECT_REF
supabase secrets set --env-file PATH_TO_PRIVATE_SERVER_ENV
supabase functions deploy guitar-coach --no-verify-jwt
```

4. Скопируйте `.env.example` в `.env` командой `Copy-Item .env.example .env` в PowerShell или `cp .env.example .env` на macOS. Заполните только `SUPABASE_URL` со схемой HTTPS и `SUPABASE_PUBLISHABLE_KEY` с префиксом `sb_publishable_`. Значения Dart defines доступны в приложении.
5. Выполните `flutter run --dart-define-from-file=.env`. В профиле включите облачный режим. Проверьте повторную синхронизацию, отказ сервера, ответ преподавателя, возврат к локальной подсказке и удаление тестового профиля. Для сборки добавьте `--dart-define-from-file=.env` к команде сборки. Такой APK получает сетевое разрешение.

## iOS и публикация

На Mac с настроенным Xcode выполните `flutter doctor -v`, `flutter pub get` и `open ios/Runner.xcworkspace`. Выберите Runner, команду подписи, уникальный Bundle ID и физический iPhone. Проверьте описания разрешений, отказ и повторный запрос, оверлей обеих камер и работу Apple Vision. После тестов на устройстве используйте `flutter build ipa --release` и [инструкцию по выпуску iOS](https://docs.flutter.dev/deployment/ios).

Перед выпуском в обоих магазинах пройдите проверку разрешений и описаний данных, экспорта и удаления, подписей, иконок, локализации и автономной работы. Проверьте нагрев и задержку на реальных устройствах. Публикация в магазинах и подключение живого сервера в рамках этой сборки не выполнялись.
