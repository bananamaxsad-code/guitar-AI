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

Для 32-битных телефонов замените `arm64-v8a` на `armeabi-v7a`, для эмулятора x86-64 на `x86_64`. Универсальный APK создаётся командой `flutter build apk --release`. В [dist](../dist/) размещены два варианта для каждой архитектуры. Файлы с `-online-` подключены к Supabase. Для сверки выполните в PowerShell `Get-FileHash dist/*.apk -Algorithm SHA256` и сравните с [контрольными суммами](../dist/SHA256SUMS.txt).

После установки **обязательно откройте упражнение с камерой**. Проверьте появление сообщения `HandLandmarker VIDEO inference completed` через `adb logcat -s GuitarVision`, поворот, паузу и возобновление. R8 может повлиять на классы Room, стек вызовов Flogger и JNI-поля пакетов MediaPipe. Правила сохранения находятся в `android/app/proguard-rules.pro`. При сборке без двух публичных настроек манифест `src/offline` удаляет доступ к сети. Проверяйте разрешения через `aapt dump permissions`, подпись через `apksigner verify --verbose`.

### Подпись

Без `android/key.properties` Gradle применяет ключ отладки. Такие APK предназначены для испытаний. Для магазина создайте и сохраните собственный ключ согласно [руководству Flutter](https://docs.flutter.dev/deployment/android). Укажите локально в `android/key.properties` свойства `storeFile` (абсолютный путь или путь от каталога android), `storePassword`, `keyAlias` и `keyPassword`. Не добавляйте файл, ключ и пароли в Git. Соберите `flutter build appbundle --release` и проверьте подпись. Перед переходом на другую подпись экспортируйте прогресс. Для Android пакеты с несовместимыми подписями не являются обновлением друг друга.

## Аккаунты и облачный тренер

В проекте Guitar AI уже применены миграции 001–003, добавлен адрес возврата в приложение и опубликована функция `guitar-coach`. Повторно выполнять SQL вручную не нужно. Для собственного проекта выполните следующие шаги.

1. Создайте проект Supabase в своей организации. Получите HTTPS URL и ключ `sb_publishable_` в настройках API.
2. В Authentication включите регистрацию и подтверждение email, а также вход по ссылке или коду. В URL Configuration → Redirect URLs добавьте только адрес приложения `studio.guitarai.guitarai://auth/callback` без звёздочек. Стандартные письма содержат ссылку. Для адресов вне команды Supabase подключите [свой SMTP](https://supabase.com/docs/guides/auth/auth-smtp). Если предпочитаете коды и можете редактировать шаблоны, вставьте [HTML с кодом](../supabase/templates/email-code.html) в письма для регистрации и повторного входа.
3. В Edge Functions → Secrets добавьте `OPENAI_API_KEY` и при необходимости `OPENAI_COACH_MODEL`. Supabase предоставляет функции `SUPABASE_URL` и `SUPABASE_SERVICE_ROLE_KEY`. Клиент их не запрашивает, кроме публичного URL проекта.
4. Примените все миграции и разверните функцию с проверкой JWT. Обработчик также сверяет пользователя и подтверждение email. Используйте [Supabase CLI](https://supabase.com/docs/guides/local-development/cli/getting-started).

```sh
supabase login
supabase link --project-ref PROJECT_REF
supabase db push
supabase functions deploy guitar-coach
```

5. Скопируйте `.env.example` в локальный `.env`. Заполните только `SUPABASE_URL` и `SUPABASE_PUBLISHABLE_KEY`. Добавьте `--dart-define-from-file=.env` к `flutter run` или `flutter build apk --release --split-per-abi`. Такой APK получит разрешение на интернет.
6. Проверьте настройки входа и отказ в доступе без сессии командой `node --env-file=.env supabase/tests/hosted.mjs` (Node.js 22+). Проверка не запрашивает письмо и не передаёт данные пользователя.
7. В приложении откройте «Профиль» → «Аккаунт». Выберите «Создать», запросите письмо и откройте последнюю ссылку на том же устройстве. Если письмо содержит цифры, нажмите «Ввести код из письма». Проверьте повторный вход, копирование гостевых занятий, синхронизацию с другого устройства и раздел «Спросить тренера» после включения облачного режима. Для проверки удаления используйте отдельный тестовый аккаунт.

## iOS и публикация

На Mac с настроенным Xcode выполните `flutter doctor -v`, `flutter pub get` и `open ios/Runner.xcworkspace`. Выберите Runner, команду подписи, уникальный Bundle ID и физический iPhone. Проверьте описания разрешений, отказ и повторный запрос, оверлей обеих камер и работу Apple Vision. После тестов на устройстве используйте `flutter build ipa --release` и [инструкцию по выпуску iOS](https://docs.flutter.dev/deployment/ios).

Перед выпуском в обоих магазинах пройдите проверку разрешений и описаний данных, экспорта и удаления, подписей, иконок, локализации и автономной работы. Проверьте нагрев и задержку на реальных устройствах. Публикация в магазинах не выполнялась.
