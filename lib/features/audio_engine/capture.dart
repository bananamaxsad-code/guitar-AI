import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:record/record.dart';

import 'analysis.dart';

final clock = Stopwatch()..start();
int get nowMs => clock.elapsedMilliseconds;

abstract interface class AudioCaptureService {
  Future<void> start(
    double a4,
    void Function(Sound) onSample,
    void Function() onFailure, {
    bool poly = true,
  });
  Future<void> stop();
}

class MicDenied implements Exception {}

typedef _Block = ({Uint8List pcm, int rate, int ms, bool mask});
void _analyze((SendPort, double, bool) init) {
  final (port, a4, poly) = init;
  final recv = ReceivePort();
  port.send(recv.sendPort);
  Analyzer? analyzer;
  recv.listen((message) {
    final b = message as _Block;
    if (analyzer?.rate != b.rate) analyzer = Analyzer(b.rate, a4, poly: poly);
    port.send(analyzer!.add(b.pcm, b.ms, masked: b.mask));
  });
}

class Microphone implements AudioCaptureService {
  final recorder = AudioRecorder();
  final receive = ReceivePort();
  Isolate? worker;
  StreamSubscription<Uint8List>? sub;
  bool closed = false, speaking = false;
  int quietUntil = 0, rate = 48000, dropped = 0;
  bool Function(int ms)? tickMask;
  @override
  Future<void> start(
    double a4,
    void Function(Sound) onSample,
    void Function() onFailure, {
    bool poly = true,
  }) async {
    if (!await recorder.hasPermission()) throw MicDenied();
    if (closed) return;
    final ready = Completer<SendPort>();
    int queued = 0;
    receive.listen((msg) {
      if (msg is SendPort) {
        ready.complete(msg);
        return;
      }
      queued--;
      if (!closed && msg is Sound && nowMs - msg.ms < 350) onSample(msg);
    });
    final isolate = await Isolate.spawn(_analyze, (receive.sendPort, a4, poly));
    if (closed) {
      isolate.kill(priority: Isolate.immediate);
      return;
    }
    worker = isolate;
    final send = await ready.future.timeout(const Duration(seconds: 3));
    if (closed) return;
    await recorder.setOnConfigChanged((config) => rate = config.sampleRate);
    if (closed) return;
    final stream = await recorder.startStream(
      const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        numChannels: 1,
        sampleRate: 48000,
        streamBufferSize: 2048,
        androidConfig: AndroidRecordConfig(audioSource: AndroidAudioSource.unprocessed),
      ),
    );
    if (closed) return;
    sub = stream.listen(
      (bytes) {
        if (closed) return;
        if (queued >= 4) {
          dropped++;
          return;
        }
        final t = nowMs;
        queued++;
        send.send((
          pcm: bytes,
          rate: rate,
          ms: t,
          mask: speaking || t < quietUntil || (tickMask?.call(t) ?? false),
        ));
      },
      onError: (_) {
        if (!closed) onFailure();
      },
      onDone: () {
        if (!closed) onFailure();
      },
    );
  }

  @override
  Future<void> stop() async {
    if (closed) return;
    closed = true;
    worker?.kill(priority: Isolate.immediate);
    receive.close();
    try {
      await sub?.cancel();
      await recorder.stop();
    } catch (_) {}
    await recorder.dispose();
  }
}
