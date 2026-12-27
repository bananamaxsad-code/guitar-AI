---
name: guitar-lesson-engine
description: Load when changing Guitar AI lessons, chord diagrams, adaptive recommendations, practice sessions or saved progress.
metadata:
  user-invocable: "false"
---

# Guitar Lesson Engine

- Keep lessons original and technical. Do not add copyrighted songs, tabs or recordings without permission.
- `Course` defines the lesson sequence; `SessionEngine` must advance only from real assessed attempts. Missing or uncertain evidence means no invented score.
- Chord diagrams are generated from `Chord` voicings. Validate pitch classes and fingering with the existing music tests.
- Progress is stored locally through `ProgressRepository`. Record each session id only once and preserve offline operation.
- Run `flutter test test/vision_test.dart` and `flutter test test/music_test.dart` after changing lesson or progress logic.
