import 'dart:io';

import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

enum Command { start, pause, resume, repeat, slower, explain }

Command? commandOf(String words) {
  final text = words.toLowerCase().replaceAll(RegExp(r'[.,!?]'), '').trim();
  return switch (text) {
    'начать' || 'начни' || 'начать упражнение' || 'start' || 'start exercise' => Command.start,
    'пауза' || 'стоп' || 'pause' || 'stop' => Command.pause,
    'продолжи' || 'продолжить' || 'resume' || 'continue' => Command.resume,
    'повтори' || 'повторить' || 'repeat' => Command.repeat,
    'медленнее' ||
    'покажи медленнее' ||
    'уменьши темп' ||
    'slower' ||
    'slow down' => Command.slower,
    'что не так' ||
    'что я делаю неправильно' ||
    'what went wrong' ||
    'what am i doing wrong' => Command.explain,
    _ => null,
  };
}

class SpeechInput {
  static const channel = MethodChannel('guitar/speech');
  static Future<bool> available() async {
    try {
      return Platform.isAndroid && await channel.invokeMethod<bool>('available') == true;
    } catch (_) {
      return false;
    }
  }

  static Future<String?> listen(bool en) async {
    try {
      if (!(await Permission.microphone.request()).isGranted) return null;
      return await channel
          .invokeMethod<String>('listen', en ? 'en-US' : 'ru-RU')
          .timeout(const Duration(seconds: 13));
    } catch (_) {
      return null;
    }
  }

  static Future<void> cancel() async {
    if (Platform.isAndroid) {
      try {
        await channel.invokeMethod('cancel');
      } catch (_) {}
    }
  }
}
