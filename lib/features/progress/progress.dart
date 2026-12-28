import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../learning/course.dart';
import '../sensor_fusion/evaluate.dart';

typedef Json = Map<String, dynamic>;

class Session {
  final String id, lesson;
  final DateTime date;
  final int seconds, hits, attempts, bpm;
  final bool finished;
  final List<String> misses;
  final List<int> errors, changes;
  Session({
    required this.lesson,
    required this.seconds,
    required this.hits,
    required this.attempts,
    required this.bpm,
    required this.finished,
    this.misses = const [],
    this.errors = const [],
    this.changes = const [],
    String? id,
    DateTime? date,
  }) : id = id ?? const Uuid().v4(),
       date = date ?? DateTime.now();
  factory Session.finish(SessionEngine e, int seconds, int bpm) => Session(
    lesson: e.lesson.id,
    seconds: seconds,
    hits: e.success,
    attempts: e.attempts,
    bpm: bpm,
    finished: e.complete,
    misses: e.missed,
    errors: e.errors,
    changes: e.changes,
  );
  factory Session.from(Json j) => Session(
    id: j['id'],
    lesson: j['lesson'],
    date: DateTime.parse(j['date']).toLocal(),
    seconds: j['seconds'],
    hits: j['hits'],
    attempts: j['attempts'],
    bpm: j['bpm'],
    finished: j['finished'],
    misses: List<String>.from(j['misses']),
    errors: List<int>.from(j['errors']),
    changes: List<int>.from(j['changes']),
  );
  Json toJson() => {
    'id': id,
    'lesson': lesson,
    'date': date.toUtc().toIso8601String(),
    'seconds': seconds,
    'hits': hits,
    'attempts': attempts,
    'bpm': bpm,
    'finished': finished,
    'misses': misses,
    'errors': errors,
    'changes': changes,
  };
  double? get ratio => attempts == 0 ? null : hits / attempts;
}

abstract interface class ProgressRepository {
  Future<Json> read();
  Future<void> write(Json value);
}

class PreferencesRepo implements ProgressRepository {
  PreferencesRepo({String? accountId})
    : key = accountId == null ? 'guitar.v1' : 'guitar.account.$accountId.v1';

  final String key;
  final db = SharedPreferencesAsync();
  @override
  Future<Json> read() async => jsonDecode(await db.getString(key) ?? '{}') as Json;
  @override
  Future<void> write(Json value) => db.setString(key, jsonEncode(value));
}

final progressProvider = ChangeNotifierProvider<Progress>(
  (ref) => throw StateError('Progress must be supplied at startup'),
);
String duration(int seconds) =>
    '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
String percent(double? value) => value == null ? '—' : '${(value * 100).round()}%';

class Progress extends ChangeNotifier {
  final ProgressRepository repo;
  Json prefs;
  List<Session> history;
  bool saveError = false;
  Future<void> pending = Future.value();
  Progress(this.repo, [Json initial = const {}, this.accountId])
    : prefs = Json.from(initial['prefs'] ?? {}),
      history = [for (final entry in initial['history'] ?? []) Session.from(entry)];
  final String? accountId;

  bool get onboarded => prefs['onboarded'] ?? false;
  bool get english => prefs['english'] ?? false;
  bool get left => prefs['left'] ?? false;
  bool get light => prefs['light'] ?? false;
  bool get voice => prefs['voice'] ?? true;
  bool get front => prefs['front'] ?? true;
  bool get camera => prefs['camera'] ?? true;
  int get goal => prefs['goal'] ?? 10;
  int get level => prefs['level'] ?? 0;
  int get latency => prefs['latency'] ?? 0;
  double get a4 => (prefs['a4'] as num?)?.toDouble() ?? 440;
  bool get cloud => prefs['cloud'] ?? false;
  Json export() => {'prefs': prefs, 'history': history.map((s) => s.toJson()).toList()};
  Future<void> save() {
    notifyListeners();
    return pending = pending.then((_) async {
      try {
        await repo.write(export());
        if (saveError) {
          saveError = false;
          notifyListeners();
        }
      } catch (_) {
        saveError = true;
        notifyListeners();
      }
    });
  }

  Future<void> set(String key, dynamic value) {
    prefs[key] = value;
    return save();
  }

  Future<void> record(Session item) {
    if (history.any((s) => s.id == item.id)) return Future.value();
    history.insert(0, item);
    if (item.finished) prefs.remove('resume');
    return save();
  }

  Future<int> importGuest(Progress guest) async {
    final uid = accountId;
    if (uid == null || guest.accountId != null) {
      throw StateError('Import requires a guest profile and a signed-in account');
    }
    final ids = history.map((session) => session.id).toSet();
    var imported = 0;
    for (final session in guest.history) {
      final id = const Uuid().v5(uid, session.id);
      if (ids.add(id)) {
        history.add(Session.from({...session.toJson(), 'id': id}));
        imported++;
      }
    }
    if (imported > 0) {
      history.sort((a, b) => b.date.compareTo(a.date));
      await save();
    }
    if (saveError) throw StateError('Could not save practice history');
    return imported;
  }

  Future<void> reset() {
    history.clear();
    prefs.clear();
    return save();
  }

  int get seconds => history.fold(0, (total, s) => total + s.seconds);
  int on(DateTime day) => history
      .where((s) => s.date.year == day.year && s.date.month == day.month && s.date.day == day.day)
      .fold(0, (n, s) => n + s.seconds);
  int get today => on(DateTime.now());
  List<int> get week => List.generate(7, (i) => on(DateTime.now().subtract(Duration(days: 6 - i))));
  int get streak {
    var days = today == 0 ? 1 : 0;
    final start = days;
    while (on(DateTime.now().subtract(Duration(days: days))) > 0) {
      days++;
    }
    return days - start;
  }

  Set<String> get passed => {
    for (final s in history)
      if (s.finished) s.lesson,
  };
  int get done => course.all.where((l) => passed.contains(l.id)).length;
  Set<String> get learned => {for (final id in passed) ...course.find(id).shapes};
  double? mastery(Exercise kind) {
    int n = 0, hits = 0;
    for (final s in history.where((s) => course.find(s.lesson).kind == kind).take(10)) {
      n += s.attempts;
      hits += s.hits;
    }
    return n < 4 ? null : hits / n;
  }

  int tempo(Lesson lesson) {
    final last = history.where((s) => s.lesson == lesson.id && s.attempts > 0).firstOrNull;
    final base = lesson.bpm + (level >= 3 ? 10 : 0);
    if (last == null) return base;
    return (last.bpm +
            (last.ratio! < .65
                ? -6
                : last.finished && last.ratio! > .89
                ? 4
                : 0))
        .clamp(40, 160);
  }

  Lesson get recommended {
    final unfinished = prefs['resume'];
    if (unfinished != null) return course.find(unfinished);
    final recent = history.where((s) => s.attempts >= 2).firstOrNull;
    if (recent != null && recent.ratio! < .68) return course.find(recent.lesson);
    final start = switch (level) {
      0 => 0,
      1 => 1,
      2 => 2,
      3 => 3,
      _ => 4,
    };
    final preferred = prefs['focus'] == 3 && level > 0
        ? 8
        : prefs['focus'] == 1 && level > 0
        ? 4
        : prefs['focus'] == 2 && level > 0
        ? 5
        : start;
    for (final l in [...course.all.where((l) => l.module >= preferred), ...course.all]) {
      if (!passed.contains(l.id)) return l;
    }
    return review;
  }

  Lesson get review {
    final seen = <String>{};
    final recent = history.where((s) => s.ratio != null && seen.add(s.lesson)).toList();
    if (recent.isEmpty) return course.all[level > 1 ? 4 : 1];
    recent.sort((a, b) => a.ratio!.compareTo(b.ratio!));
    return course.find(recent.first.lesson);
  }
}
