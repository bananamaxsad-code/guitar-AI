import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../progress/progress.dart';
import '../learning/course.dart';

/// The APK contains no privileged key. Cloud is opt-in and lazy even in a
/// configured build. Guest data remains available if a request fails.
class Cloud {
  static const url = String.fromEnvironment('SUPABASE_URL');
  static const key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  static bool get configured => url.startsWith('https://') && key.startsWith('sb_publishable_');
  static Future<sb.Supabase>? _init;
  static const limit = Duration(seconds: 12);
  static Future<sb.SupabaseClient> _get({bool signIn = true}) async {
    if (!configured) throw StateError('Cloud disabled');
    final app = await (_init ??= sb.Supabase.initialize(
      url: url,
      publishableKey: key,
      debug: false,
    )).timeout(limit);
    final client = app.client;
    if (client.auth.currentUser == null && signIn) {
      await client.auth.signInAnonymously().timeout(limit);
    }
    return client;
  }

  static Future<String> ask(String question, Progress p) async {
    final api = await _get();
    final s = p.history.firstOrNull;
    final r = await api.functions
        .invoke(
          'guitar-coach',
          body: {
            'question': question,
            'lang': p.english ? 'en' : 'ru',
            if (s != null) 'stats': {'lesson': s.lesson, 'hits': s.hits, 'attempts': s.attempts},
          },
        )
        .timeout(const Duration(seconds: 26));
    final answer = r.data['answer'] as String;
    if (answer.isEmpty) throw StateError('No answer');
    return answer;
  }

  static Json row(Session s, String uid) => {
    'id': s.id,
    'user_id': uid,
    'lesson_slug': s.lesson,
    'started_at': s.date.subtract(Duration(seconds: s.seconds)).toUtc().toIso8601String(),
    'finished_at': s.date.toUtc().toIso8601String(),
    'duration_seconds': s.seconds,
    'hits': s.hits,
    'attempts': s.attempts,
    'bpm': s.bpm,
    'finished': s.finished,
    'misses': s.misses,
    'errors': s.errors,
    'changes': s.changes,
  };
  static Session? fromRow(Json r) {
    final id = r['lesson_slug'];
    if (id is! String || r['finished_at'] == null) return null;
    final l = course.find(id);
    if (l.id != id || l.shapes.length > 2) return null;
    try {
      l.steps;
      return Session.from({
        ...r,
        'date': r['finished_at'],
        'lesson': id,
        'seconds': r['duration_seconds'],
      });
    } catch (_) {
      return null;
    }
  }

  static Future<void> sync(Progress p) async {
    final api = await _get(), uid = sb.Supabase.instance.client.auth.currentUser!.id;
    await api.from('profiles').upsert({'id': uid, 'left_handed': p.left}).timeout(limit);
    final local = p.history.toList();
    for (int i = 0; i < local.length; i += 100) {
      await api
          .from('practice_sessions')
          .upsert(
            local.skip(i).take(100).map((s) => row(s, uid)).toList(),
            onConflict: 'id',
            ignoreDuplicates: true,
          )
          .timeout(limit);
    }
    final ids = local.map((s) => s.id).toSet();
    for (int start = 0; ; start += 250) {
      final rows = await api
          .from('practice_sessions')
          .select()
          .eq('user_id', uid)
          .order('id')
          .range(start, start + 249)
          .timeout(limit);
      for (final r in rows) {
        final s = fromRow(r);
        if (s != null && ids.add(s.id)) p.history.add(s);
      }
      if (rows.length < 250) break;
    }
    p.history.sort((a, b) => b.date.compareTo(a.date));
    await p.save();
  }

  static Future<void> erase() async {
    final api = await _get(signIn: false);
    if (api.auth.currentUser == null) return;
    final r = await api.functions
        .invoke('guitar-coach/erase', headers: {'x-guitar-confirm': 'delete-self'})
        .timeout(limit);
    if (r.data['deleted'] != true) throw StateError('Deletion not confirmed');
    await api.auth.signOut(scope: sb.SignOutScope.local);
  }
}
