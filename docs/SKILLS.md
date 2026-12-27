# Skills и инструменты

В [.agents/skills](../.agents/skills/) находятся 36 наборов рекомендаций. Они используются при разработке. Приложение не загружает их на телефон. Проверялись уже установленные наборы, источники, авторы, лицензии и содержимое. Для Swift, Android, DSP и машинного зрения дополнительно использовались документация и тесты библиотек. Сторонние расширения с неподтверждённым происхождением не подключались.

## Источники и версии

- [flutter/agent-plugins](https://github.com/flutter/agent-plugins/tree/4525385100af3536abbe04230bcf2fea265ae56d) — 10 рекомендаций Flutter. При установке отобраны имена Flutter, чтобы один раз установить общие рекомендации Dart из первоисточника.
- [dart-lang/skills](https://github.com/dart-lang/skills/tree/f8b0bb938461e87c0fd0bd440f9777b7febc6c76) — 15 рекомендаций Dart. Для обоих репозиториев применялся CLI `npx skills@1.12.2 add` с агентом `universal`. Все 25 имён, пути, ревизии и хеши записаны в [skills-lock.json](../skills-lock.json).
- [supabase/agent-skills](https://github.com/supabase/agent-skills/tree/c9be0e931b7930f7d02126d04774d904c381e7d7) — `supabase-postgres-best-practices` 1.1.1, установлен через встроенный `skill-installer`. Ревизия записана здесь отдельно от lock-файла. [Лицензии](licenses/).
- Рассмотрены [OpenAI Skills](https://github.com/openai/skills) и встроенные средства Codex. Использованы доступные `openai-docs`, `skill-creator` и `refero-design`. Внешние средства не получают ключи приложения.

## Что применялось в проекте

| Задача | Рекомендации |
|---|---|
| Модули и навигация | `flutter-apply-architecture-best-practices`, `flutter-setup-declarative-routing` |
| Интерфейс и два языка | `flutter-build-responsive-layout`, `flutter-setup-localization` |
| Проверка Flutter | `flutter-add-widget-test`, `flutter-add-integration-test` |
| Проверка Dart | `dart-add-unit-test`, `dart-run-static-analysis` |
| Отдельные записи пользователей и ограничения БД | `supabase-postgres-best-practices` |

Остальные установленные рекомендации Dart и Flutter доступны для дальнейшей разработки. Их наличие не означает запуск всех описанных в них процедур.

## Собственные рекомендации

У каждого из десяти каталогов есть файл `SKILL.md`. Валидатор `quick_validate.py` из `skill-creator` проверил все десять.

| Файл | Назначение |
|---|---|
| [guitar-audio-mvp](../.agents/skills/guitar-audio-mvp/SKILL.md) | Поток PCM, контроль качества сигнала, тюнер и ритм |
| [guitar-pitch-detection](../.agents/skills/guitar-pitch-detection/SKILL.md) | Одна нота, YIN и проверка частоты |
| [guitar-chord-recognition](../.agents/skills/guitar-chord-recognition/SKILL.md) | Полифония и неоднозначные аккорды |
| [guitar-vision-mvp](../.agents/skills/guitar-vision-mvp/SKILL.md) | Камера, MediaPipe и калибровка |
| [guitar-fretboard-geometry](../.agents/skills/guitar-fretboard-geometry/SKILL.md) | Проекция струн и ладов |
| [guitar-hand-tracking](../.agents/skills/guitar-hand-tracking/SKILL.md) | Положение пальцев, видимость и стабильность |
| [real-time-audio-vision-fusion](../.agents/skills/real-time-audio-vision-fusion/SKILL.md) | Согласование наблюдений по времени |
| [guitar-lesson-engine](../.agents/skills/guitar-lesson-engine/SKILL.md) | Задания, диаграммы и прогресс |
| [guitar-ai-coach](../.agents/skills/guitar-ai-coach/SKILL.md) | Речь и защита от оценки собственного воспроизведения |
| [mobile-performance-testing](../.agents/skills/mobile-performance-testing/SKILL.md) | Методика проверок на телефоне |

## Инструменты

GitHub MCP использовался при проверке репозитория. Сборка и тестирование выполнялись через Flutter, Dart, Android SDK, ADB, Deno и PGlite. Для этой сессии отсутствовали выделенные серверы MCP для Flutter, Figma и Supabase. Доступ к каталогу Refero был ограничен, что отражено в [обзоре](PRODUCT_RESEARCH.md). Иллюстрации для экранов созданы отдельно от камеры. После недоступности соединения Blender MCP модель и рендер построены через установленный Blender в фоновом режиме по [скрипту](../scripts/guitar_model.py).
