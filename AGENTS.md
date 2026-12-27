# Guitar AI — agent guidance

## Scope

Work in the repository root. Preserve unrelated files in the parent workspace. Guitar AI is a Flutter mobile app for guitar practice.

## Architecture

- Feature-first code under `lib/features/`; shared UI in `lib/design_system/`; music theory in `lib/core/`.
- `Microphone` captures PCM and sends it to an isolate. `Analyzer` owns YIN/Chroma and quality gates.
- Android `MainActivity.kt` owns MediaPipe inference through the `guitar/hands` method channel. The iOS counterpart in AppDelegate.swift uses Apple Vision and awaits device validation.
- `CameraView` calibrates the neck; `VisualEvidence` and `Fusion` combine camera and audio evidence.
- `SessionEngine` advances lessons only from assessed attempts. `Progress` persists local sessions through `ProgressRepository`.

## Required behavior

- No payment, subscription, Premium or paywall concepts.
- No raw audio/video upload or background recording. Camera and microphone require explicit user permission.
- Never invent landmarks, notes, accuracy or test results. Low confidence means abstention or an audio-only fallback.
- Keep heavy processing off the UI thread and preserve bounded queues and lifecycle cleanup.
- Keep user-facing text in the localization system. Russian is the primary language; English is also supported.
- Do not embed API secrets in client code. `.env.example` may contain placeholders only.

## Checks

Use Flutter from PATH. Add the SDK's bin directory first if needed. Run release builds separately from integration tests because Flutter generates plugin registrants for each mode.

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

Run DSP tests after audio changes and vision/fusion tests after camera, geometry or lesson changes. Document physical-device testing separately; an emulator is not proof of real guitar accuracy.

## Skills

Official Flutter/Dart skills are already installed and pinned in `skills-lock.json`; do not install duplicates. Project-specific skills are in `.agents/skills/guitar-*`. Read `docs/SKILLS.md` before adding or changing skills.
