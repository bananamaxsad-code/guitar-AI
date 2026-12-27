import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guitar_ai/features/audio_engine/capture.dart';
import 'package:guitar_ai/features/camera/service.dart';
import 'package:integration_test/integration_test.dart';
import 'package:permission_handler/permission_handler.dart';

/// Measures only the portion from the first Dart callback to a delivered
/// observation. Capture hardware, playback and rendering are outside this span.
/// No microphone blocks, images or landmarks are stored or printed.
Map<String, num> timings(List<int> values, int durationMs) {
  final sorted = values.toList()..sort();
  int percentile(double p) => sorted[(sorted.length * p).ceil() - 1];
  return {
    'samples': sorted.length,
    'perSecond': (sorted.length * 10000 / durationMs).round() / 10,
    'p50ms': percentile(.50),
    'p95ms': percentile(.95),
    'maxMs': sorted.last,
  };
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const seconds = int.fromEnvironment('METER_SECONDS', defaultValue: 60);
  for (final mode in ['mic', 'camera', 'combined']) {
    testWidgets(
      'Sensor delivery timing: $mode',
      (tester) async {
        final audio = mode != 'camera', video = mode != 'mic';
        if (audio) expect(await Permission.microphone.isGranted, isTrue);
        if (video) expect(await Permission.camera.isGranted, isTrue);
        final camera = video ? LocalCamera() : null;
        final mic = audio ? Microphone() : null;
        final sound = <int>[], frames = <int>[], faults = <String>[];
        bool measuring = false;
        try {
          await mic?.start(440, (s) {
            if (measuring) sound.add(nowMs - s.ms);
          }, () => faults.add('mic'));
          await camera?.start(true, (v) {
            if (measuring) frames.add(nowMs - v.ms);
          }, () => faults.add('camera'));
          await Future<void>.delayed(const Duration(seconds: 3));
          final skips = camera?.skipped ?? 0, drops = mic?.dropped ?? 0;
          final start = nowMs;
          measuring = true;
          await Future<void>.delayed(const Duration(seconds: seconds));
          measuring = false;
          final elapsed = nowMs - start;
          expect(faults, isEmpty);
          if (video) expect(frames, isNotEmpty);
          if (audio) expect(sound, isNotEmpty);
          debugPrint(
            'SENSOR_TIMING ${jsonEncode({
              'mode': mode,
              'ms': elapsed,
              'debug': kDebugMode,
              if (camera != null) 'vision': {...timings(frames, elapsed), 'throttled': camera.skipped - skips},
              if (mic != null) 'audio': {...timings(sound, elapsed), 'queueDrops': mic.dropped - drops, 'rate': mic.rate},
            })}',
          );
        } finally {
          await Future.wait([if (camera != null) camera.stop(), if (mic != null) mic.stop()]);
        }
      },
      skip: !Platform.isAndroid && !Platform.isIOS,
      timeout: const Timeout(Duration(seconds: seconds + 45)),
    );
  }
}
