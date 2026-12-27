---
name: guitar-audio-mvp
description: Load when working on Guitar AI microphone capture, PCM analysis, YIN pitch detection, chord chroma, tuner, metronome or rhythm feedback.
metadata:
  user-invocable: "false"
---

# Guitar Audio MVP

- Keep microphone processing local. Use `Microphone`/`Analyzer` in `lib/features/audio_engine/`; do not substitute simulated microphone data in production mode.
- PCM is little-endian mono. Preserve monotonic timestamps, bounded queues and the existing confidence gates.
- Use `Yin` for a single note and `Chroma` only as the separate polyphonic pipeline. Never use a monophonic detector to claim a full chord.
- A quiet, clipped, noisy, unstable or masked frame must not become a successful attempt.
- Run `flutter test test/music_test.dart` after changing DSP code. Add synthetic signals for new edge cases and label them as synthetic tests.
- Real guitar and physical-device latency require separate device testing; do not claim them from unit tests.
