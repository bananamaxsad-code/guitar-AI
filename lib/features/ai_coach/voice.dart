import 'package:flutter_tts/flutter_tts.dart';

import '../audio_engine/capture.dart';

abstract interface class CoachingService {
  Future<void> say(String text, bool english, Microphone mic, {bool force = false});
  Future<void> stop();
}

class LocalCoach implements CoachingService {
  FlutterTts? _speaker;
  int _last = -10000, _sequence = 0;
  bool speaking = false;
  @override
  Future<void> say(String text, bool english, Microphone mic, {bool force = false}) async {
    if (speaking || mic.closed || (!force && nowMs - _last < 6500)) return;
    final version = ++_sequence;
    _last = nowMs;
    speaking = true;
    mic.speaking = true;
    try {
      final speaker = _speaker ??= FlutterTts();
      await speaker.awaitSpeakCompletion(true);
      await speaker.setLanguage(english ? 'en-US' : 'ru-RU');
      if (!mic.closed && version == _sequence) {
        await speaker.speak(text).timeout(const Duration(seconds: 12));
      }
    } catch (_) {
      await stop();
    } finally {
      if (version == _sequence) speaking = false;
      mic.speaking = false;
      mic.quietUntil = nowMs + 310;
    }
  }

  @override
  Future<void> stop() async {
    _sequence++;
    speaking = false;
    try {
      await _speaker?.stop();
    } catch (_) {}
  }
}
