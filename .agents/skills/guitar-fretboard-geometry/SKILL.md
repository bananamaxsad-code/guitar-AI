---
name: guitar-fretboard-geometry
description: Use when changing fret projection, calibration, camera transforms or the neck overlay.
---
# guitar fretboard geometry

Keep the four visible intersections in order 6/nut, 6/fret 5, 1/fret 5, 1/nut. In neck coordinates, use x = (1−2^(−f/12))/(1−2^(−5/12)) and y = index/5. For example, the 12th fret of the 648 mm model is 324 mm from the nut. Never use equally spaced frets in the video view.

Invert the projective transform for observations. Reject folded and nearly singular polygons. Apply front camera mirroring exactly once and clear the calibration after rotation or lost texture. Run the mirror, rotation, anchor and round-trip cases in test/vision_test.dart. Verify the four intersections with a real instrument before accepting geometry changes.
