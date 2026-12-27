---
name: guitar-chord-recognition
description: Use when changing chord templates, chroma matching, voicings or the string-by-string check.
---
# guitar chord recognition

Derive pitch classes from sounding strings. Am x02210 has pitch classes A, C, E. The single-note YIN path can check the strings one by one. Use the independent FFT path for strums. Require all classes, separation from competing templates and repeated frames before showing a candidate.

Maintain the mute/open/finger invariant and mirror display only. Do not rank playing accuracy from a chord candidate. Run the complete catalogue and abstention tests in test/music_test.dart. Validate confusion between major and minor on licensed recordings before broadening the live classifier.
