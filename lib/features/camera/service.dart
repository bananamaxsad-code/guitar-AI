import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';

import '../audio_engine/capture.dart';
import '../hand_tracking/hands.dart';

abstract interface class HandLandmarkDetector {
  Future<Vision> infer(CameraImage frame, int ms, int rotation, bool mirror);
  Future<void> close();
}

class NativeDetector implements HandLandmarkDetector {
  static const channel = MethodChannel('guitar/hands');
  @override
  Future<void> close() => channel.invokeMethod('release');
  @override
  Future<Vision> infer(CameraImage frame, int ms, int rotation, bool mirror) async {
    final planes = frame.planes;
    final map = await channel.invokeMapMethod<String, dynamic>('detect', {
      'ms': ms,
      'width': frame.width,
      'height': frame.height,
      'front': mirror,
      'rotation': rotation,
      'row': planes[0].bytesPerRow,
      'y': planes[0].bytes,
      if (planes.length >= 3) ...{
        'u': planes[1].bytes,
        'v': planes[2].bytes,
        'chroma': planes[1].bytesPerRow,
        'stride': planes[1].bytesPerPixel ?? 1,
        'vRow': planes[2].bytesPerRow,
        'vStride': planes[2].bytesPerPixel ?? 1,
      },
    });
    final grid = map!['grid'] as Uint8List;
    final hands = <Hand>[];
    for (final h in map['hands'] as List) {
      final points = h['points'] as List;
      if (points.length != 42) continue;
      hands.add(
        Hand(
          [
            for (int i = 0; i < 42; i += 2)
              Offset((points[i] as num).toDouble(), (points[i + 1] as num).toDouble()),
          ],
          h['side'] as String,
          (h['score'] as num).toDouble(),
        ),
      );
    }
    return Vision(ms, hands, grid.reduce((a, b) => a + b) / grid.length, grid);
  }
}

abstract interface class CameraService {
  CameraController? get controller;
  Future<void> start(bool front, void Function(Vision) onFrame, void Function() onFault);
  Future<void> stop();
}

class LocalCamera implements CameraService {
  final HandLandmarkDetector detector;
  LocalCamera({HandLandmarkDetector? detector}) : detector = detector ?? NativeDetector();
  @override
  CameraController? controller;
  bool closed = false, busy = false, failed = false;
  int last = -1000, skipped = 0;
  double _averageMs = 45;
  @override
  Future<void> start(bool front, void Function(Vision) onFrame, void Function() onFault) async {
    final list = await availableCameras();
    if (closed) return;
    if (list.isEmpty) throw StateError('No camera available');
    final direction = front ? CameraLensDirection.front : CameraLensDirection.back;
    final desc = list.firstWhere((c) => c.lensDirection == direction, orElse: () => list.first);
    final mirror = desc.lensDirection == CameraLensDirection.front;
    final c = CameraController(
      desc,
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: Platform.isIOS ? ImageFormatGroup.bgra8888 : ImageFormatGroup.yuv420,
    );
    controller = c;
    await c.initialize();
    if (closed) return;
    await c.startImageStream((image) async {
      final t = nowMs;
      if (closed || failed) return;
      final interval = (_averageMs * 1.08).round().clamp(38, 90);
      if (busy || t - last < interval) {
        skipped++;
        return;
      }
      last = t;
      busy = true;
      final orientation = c.value.deviceOrientation;
      final degrees = switch (orientation) {
        DeviceOrientation.portraitUp => 0,
        DeviceOrientation.landscapeLeft => 90,
        DeviceOrientation.portraitDown => 180,
        DeviceOrientation.landscapeRight => 270,
      };
      final rotation = (desc.sensorOrientation + (mirror ? degrees : -degrees)) % 360;
      try {
        final v = await detector.infer(image, t, rotation, mirror);
        final elapsed = nowMs - t;
        _averageMs += (elapsed - _averageMs) * .2;
        if (!closed && elapsed < 350 && c.value.deviceOrientation == orientation) onFrame(v);
      } catch (_) {
        failed = true;
        if (!closed) onFault();
      } finally {
        busy = false;
      }
    });
  }

  @override
  Future<void> stop() async {
    if (closed) return;
    closed = true;
    final c = controller;
    controller = null;
    try {
      if (c?.value.isStreamingImages ?? false) await c!.stopImageStream();
    } catch (_) {}
    try {
      await c?.dispose();
    } finally {
      await detector.close();
    }
  }
}
