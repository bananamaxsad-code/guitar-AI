---
name: guitar-pitch-detection
description: Use when changing PCM capture, fundamental detection, tuner response or pitch confidence.
---
# guitar pitch detection

Decode little-endian PCM16 mono using the negotiated rate. Keep a bounded ring in the worker isolate. Run YIN on a recent decimated window with a cumulative normalized difference and sub-sample interpolation. As a reference, MIDI 40 at A4 440 should be about 82.407 Hz. Never label a clipped or masked buffer as stable.

Run test/music_test.dart and test/coach_test.dart. Exercise 44.1 and 48 kHz, Drop D, a prominent second harmonic, note transitions, silence and noise. Report cents and octave errors separately. An isolated synthesized signal is a unit fixture only.
