---
name: guitar-vision-mvp
description: Load when working on Guitar AI camera preview, native MediaPipe hand landmarks, fretboard calibration, AR overlays or visual-audio fusion.
metadata:
  user-invocable: "false"
---

# Guitar Vision MVP

- Android hand tracking is implemented by the `guitar/hands` method channel in `MainActivity.kt` using MediaPipe Tasks Vision. Do not replace it with fabricated landmarks.
- Preserve frame throttling, bounded inference, rotation/mirroring handling and model cleanup. Recycle native bitmaps after each inference.
- Calibration uses four ordered neck corners. Invalidate the model when the neck moves, lighting is insufficient or alignment fails.
- A visible fingertip is not proof of a fretted string. Require stable visual evidence and audio confirmation before reporting a confirmed error.
- Run `flutter test test/vision_test.dart`. Physical camera, occlusion and real-guitar accuracy still require device testing.
- The iOS implementation uses VNDetectHumanHandPoseRequest in AppDelegate.swift. Validate orientation and confidence on an iPhone before claiming iOS support.
