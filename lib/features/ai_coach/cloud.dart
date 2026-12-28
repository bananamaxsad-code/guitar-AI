import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../learning/course.dart';
import '../progress/progress.dart';

class CloudScope extends InheritedNotifier<Cloud> {
  const CloudScope({super.key, required Cloud? cloud, required super.child})
    : super(notifier: cloud);

  static Cloud? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CloudScope>()?.notifier;
}

enum EmailDeliveryIssue implements Exception { restricted, rateLimit }

class Cloud extends ChangeNotifier {
  Cloud(this._api) {
    _authChanges = _api.auth.onAuthStateChange.listen(
      (state) {
        if (state.session != null) linkFailed = false;
        notifyListeners();
      },
      onError: (Object error) {
        if (error is sb.AuthException && _api.auth.currentSession == null) {
          linkFailed = true;
          notifyListeners();
        }
      },
    );
  }

  static const url = String.fromEnvironment('SUPABASE_URL');
  static const key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  static const limit = Duration(seconds: 15);
  static const emailRedirect = 'studio.guitarai.guitarai://auth/callback';
  bool linkFailed = false;

  // Only the SDK may exchange the one-use code with the verifier on this device.
  static bool isEmailCallback(Uri uri) {
    if (uri.scheme != 'studio.guitarai.guitarai' ||
        uri.authority != 'auth' ||
        uri.path != '/callback' ||
        uri.fragment.isNotEmpty) {
      return false;
    }
    final params = uri.queryParametersAll;
    final codes = params['code'];
    return params.length == 1 &&
        codes != null &&
        codes.length == 1 &&
        RegExp(r'^[a-zA-Z0-9._~-]{1,512}$').hasMatch(codes.single);
  }

  static bool get configured {
    final endpoint = Uri.tryParse(url);
    return endpoint != null &&
        endpoint.scheme == 'https' &&
        endpoint.hasAuthority &&
        endpoint.userInfo.isEmpty &&
        key.startsWith('sb_publishable_');
  }

  final sb.SupabaseClient _api;
  late final StreamSubscription<sb.AuthState> _authChanges;

  sb.User? get _member {
    final user = _api.auth.currentUser;
    return user != null && !user.isAnonymous && user.emailConfirmedAt != null ? user : null;
  }

  String? get accountId => _member?.id;
  String? get email => _member?.email;

  static Future<Cloud?> initialize() async {
    if (!configured) return null;
    final storage = _SessionStorage('guitar.auth.${Uri.parse(url).authority}');
    final app = await sb.Supabase.initialize(
      url: url,
      publishableKey: key,
      debug: false,
      authOptions: sb.FlutterAuthClientOptions(
        authFlowType: sb.AuthFlowType.pkce,
        detectSessionInUriPredicate: isEmailCallback,
        pkceAsyncStorage: storage,
        localStorage: storage,
      ),
    );
    return Cloud(app.client);
  }

  Future<void> requestCode(String email, {required bool create}) async {
    linkFailed = false;
    try {
      await _api.auth
          .signInWithOtp(email: email, shouldCreateUser: create, emailRedirectTo: emailRedirect)
          .timeout(limit);
    } on sb.AuthException catch (error) {
      if (error.code == 'email_address_not_authorized') throw EmailDeliveryIssue.restricted;
      if (error.statusCode == '429' || error.code == 'over_email_send_rate_limit') {
        throw EmailDeliveryIssue.rateLimit;
      }
      rethrow;
    }
  }

  Future<void> verifyCode(String email, String code) async {
    await _api.auth.verifyOTP(email: email, token: code, type: sb.OtpType.email).timeout(limit);
    if (_member == null) throw StateError('Email was not verified');
  }

  Future<void> signOut() => _api.auth.signOut(scope: sb.SignOutScope.local).timeout(limit);

  String _owner(Progress p) {
    final uid = accountId;
    if (uid == null || uid != p.accountId) throw StateError('Account changed');
    return uid;
  }

  Future<String> ask(String question, Progress p) async {
    final uid = _owner(p);
    if (!p.cloud) throw StateError('Cloud coach is off');
    final last = p.history.firstOrNull;
    final reply = await _api.functions
        .invoke(
          'guitar-coach',
          body: {
            'question': question,
            'lang': p.english ? 'en' : 'ru',
            if (last != null)
              'stats': {'lesson': last.lesson, 'hits': last.hits, 'attempts': last.attempts},
          },
        )
        .timeout(const Duration(seconds: 25));
    if (_owner(p) != uid || !p.cloud) throw StateError('Cloud coach is off');
    final data = reply.data;
    if (data is! Map || data['answer'] is! String || (data['answer'] as String).trim().isEmpty) {
      throw const FormatException('Missing answer');
    }
    return data['answer'] as String;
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
    if (id is! String || r['finished_at'] == null || course.find(id).id != id) return null;
    try {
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

  Future<void> sync(Progress p) async {
    final uid = _owner(p);
    await _api.from('profiles').upsert({'id': uid, 'left_handed': p.left}).timeout(limit);
    final local = p.history.toList();
    for (int i = 0; i < local.length; i += 100) {
      _owner(p);
      await _api
          .from('practice_sessions')
          .upsert(
            local.skip(i).take(100).map((s) => row(s, uid)).toList(),
            onConflict: 'id',
            ignoreDuplicates: true,
          )
          .timeout(limit);
    }
    final remote = <Session>[];
    String? cursor;
    while (true) {
      _owner(p);
      final query = _api.from('practice_sessions').select().eq('user_id', uid);
      final rows = await (cursor == null ? query : query.gt('id', cursor))
          .order('id')
          .limit(250)
          .timeout(limit);
      for (final r in rows) {
        final session = fromRow(r);
        if (session != null) remote.add(session);
      }
      if (rows.length < 250) break;
      cursor = rows.last['id'] as String;
    }
    _owner(p);
    final ids = p.history.map((s) => s.id).toSet();
    p.history.addAll(remote.where((s) => ids.add(s.id)));
    p.history.sort((a, b) => b.date.compareTo(a.date));
    await p.save();
    if (p.saveError) throw StateError('Could not cache progress');
  }

  Future<void> erase(Progress p) async {
    _owner(p);
    final result = await _api.functions
        .invoke('guitar-coach/erase', headers: {'x-guitar-confirm': 'delete-self'})
        .timeout(limit);
    if (result.data case {'deleted': true}) {
      await p.reset();
      await signOut();
    } else {
      throw StateError('Deletion not confirmed');
    }
  }

  @override
  void dispose() {
    unawaited(_authChanges.cancel());
    super.dispose();
  }
}

class _SessionStorage extends sb.LocalStorage implements sb.GotrueAsyncStorage {
  _SessionStorage(this._key);
  final String _key;
  final _storage = const FlutterSecureStorage();
  Future<void> _pending = Future.value();

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> hasAccessToken() async => await accessToken() != null;

  @override
  Future<String?> accessToken() async {
    await _pending;
    return _storage.read(key: _key);
  }

  Future<void> _enqueue(Future<void> Function() task) {
    final result = _pending.then((_) => task());
    _pending = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  @override
  Future<void> persistSession(String value) =>
      _enqueue(() => _storage.write(key: _key, value: value));

  @override
  Future<void> removePersistedSession() => _enqueue(() => _storage.delete(key: _key));

  @override
  Future<String?> getItem({required String key}) async {
    await _pending;
    return _storage.read(key: '$_key.$key');
  }

  @override
  Future<void> setItem({required String key, required String value}) =>
      _enqueue(() => _storage.write(key: '$_key.$key', value: value));

  @override
  Future<void> removeItem({required String key}) =>
      _enqueue(() => _storage.delete(key: '$_key.$key'));
}
