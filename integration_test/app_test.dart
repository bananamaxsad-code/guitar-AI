import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:guitar_ai/main.dart';
import 'package:guitar_ai/features/progress/progress.dart';
import 'package:guitar_ai/features/camera/service.dart';
import 'package:guitar_ai/features/audio_engine/capture.dart';
import 'package:guitar_ai/features/audio_engine/analysis.dart';
import 'package:guitar_ai/features/hand_tracking/hands.dart';
import 'package:permission_handler/permission_handler.dart';

/// Test images must never enter a production build. If the optional local
/// fixture is missing, fetch the same MediaPipe test asset during this test.
Future<Uint8List> fixture() async {
  try {
    return (await rootBundle.load('assets/images/pointing_up.jpg')).buffer.asUint8List();
  } catch (_) {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final r = await (await client.getUrl(
        Uri.parse('https://storage.googleapis.com/mediapipe-assets/pointing_up.jpg'),
      )).close();
      expect(r.statusCode, 200);
      final data = BytesBuilder();
      await for (final bytes in r) {
        data.add(bytes);
      }
      return data.takeBytes();
    } finally {
      client.close();
    }
  }
}

Future<Map<String, dynamic>> yuv() async {
  final codec = await ui.instantiateImageCodec(await fixture(), targetWidth: 500);
  final frame = await codec.getNextFrame();
  final image = frame.image;
  final w = image.width & ~1, h = image.height & ~1;
  final rgba = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  final y = Uint8List(w * h), u = Uint8List(w * h ~/ 4), v = Uint8List(w * h ~/ 4);
  for (int j = 0; j < h; j++) {
    for (int i = 0; i < w; i++) {
      final k = (j * image.width + i) * 4;
      final r = rgba.getUint8(k), g = rgba.getUint8(k + 1), b = rgba.getUint8(k + 2);
      y[j * w + i] = 16 + ((66 * r + 129 * g + 25 * b + 128) >> 8);
      final sub = (j ~/ 2) * (w ~/ 2) + i ~/ 2;
      u[sub] = 128 + ((-38 * r - 74 * g + 112 * b + 128) >> 8);
      v[sub] = 128 + ((112 * r - 94 * g - 18 * b + 128) >> 8);
    }
  }
  image.dispose();
  codec.dispose();
  return {
    'width': w,
    'height': h,
    'row': w,
    'chroma': w ~/ 2,
    'stride': 1,
    'front': false,
    'rotation': 0,
    'y': y,
    'u': u,
    'v': v,
  };
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('MediaPipe CPU detects a real hand in the official test photograph', (tester) async {
    final args = await yuv();
    try {
      final map = await NativeDetector.channel.invokeMapMethod<String, dynamic>('detect', {
        ...args,
        'ms': 1,
      });
      final hands = map!['hands'] as List;
      expect(hands, isNotEmpty);
      expect(hands.first['points'], hasLength(42));
      expect((hands.first['points'] as List).every((n) => n.isFinite == true), true);
      expect(map['grid'], hasLength(4096));
    } finally {
      await NativeDetector().close();
    }
  }, skip: !Platform.isAndroid);
  testWidgets('Android luma grid follows camera rotation and front mirror', (tester) async {
    const width = 8, height = 4;
    final y = Uint8List.fromList(
      List.generate(width * height, (i) {
        final bottom = i ~/ width >= height ~/ 2;
        final right = i % width >= width ~/ 2;
        return 30 + (bottom ? 80 : 0) + (right ? 40 : 0);
      }),
    );
    final neutral = Uint8List.fromList(List.filled(width * height ~/ 4, 128));
    final args = {
      'width': width,
      'height': height,
      'row': width,
      'chroma': width ~/ 2,
      'stride': 1,
      'y': y,
      'u': neutral,
      'v': neutral,
      'front': true,
      'rotation': 90,
      'ms': 1,
    };
    try {
      final result = await NativeDetector.channel.invokeMapMethod<String, dynamic>('detect', args);
      final grid = result!['grid'] as Uint8List;
      final expected = [30, 110, 70, 150].map((n) => ((n - 16) * 298 + 128) >> 8);
      expect([grid[0], grid[63], grid[4032], grid[4095]], expected);
    } finally {
      await NativeDetector().close();
    }
  }, skip: !Platform.isAndroid);

  testWidgets('CameraX stream and microphone run together on a permitted device', (tester) async {
    if (!await Permission.camera.isGranted || !await Permission.microphone.isGranted) {
      fail('Grant camera and microphone on the test emulator before running this test.');
    }
    final camera = LocalCamera(), mic = Microphone();
    final video = Completer<Vision>(), sound = Completer<Sound>();
    try {
      await mic.start(
        440,
        (s) {
          if (!sound.isCompleted && s.quality != Quality.measuring) sound.complete(s);
        },
        () {
          if (!sound.isCompleted) sound.completeError('PCM stream error');
        },
      );
      await camera.start(
        true,
        (v) {
          if (!video.isCompleted) video.complete(v);
        },
        () {
          if (!video.isCompleted) video.completeError('Inference failed');
        },
      );
      expect((await video.future.timeout(const Duration(seconds: 18))).grid, hasLength(4096));
      expect((await sound.future.timeout(const Duration(seconds: 10))).ms, greaterThanOrEqualTo(0));
    } finally {
      await camera.stop();
      await mic.stop();
    }
  });
  testWidgets('Offline guest can open a lesson and choose audio only', (tester) async {
    await tester.pumpWidget(guitarApp(Progress(PreferencesRepo())));
    await tester.pumpAndSettle();
    for (final label in ['Пропустить', 'Начать урок', 'Начать занятие', 'С камерой']) {
      final target = find.text(label);
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }
    expect(find.text('Только звук'), findsOneWidget);
  });
}
