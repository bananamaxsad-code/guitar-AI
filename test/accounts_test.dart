import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guitar_ai/features/ai_coach/cloud.dart';
import 'package:guitar_ai/features/progress/progress.dart';
import 'package:guitar_ai/main.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

const userId = 'c65a73dd-d620-43b1-bb22-aad78c677afd';
const email = 'guitar-player@example.invalid';

class MemoryProgress implements ProgressRepository {
  Json value = {};
  @override
  Future<Json> read() async => value;
  @override
  Future<void> write(Json next) async => value = jsonDecode(jsonEncode(next)) as Json;
}

class MemoryCodeVerifier implements sb.GotrueAsyncStorage {
  final values = <String, String>{};
  @override
  Future<String?> getItem({required String key}) async => values[key];
  @override
  Future<void> setItem({required String key, required String value}) async {
    values[key] = value;
  }

  @override
  Future<void> removeItem({required String key}) async {
    values.remove(key);
  }
}

String tokenPart(Json value) => base64Url.encode(utf8.encode(jsonEncode(value))).split('=').first;

void main() {
  test('Only a single PKCE code at the registered callback is accepted', () {
    const url = Cloud.emailRedirect;
    expect(Cloud.isEmailCallback(Uri.parse('$url?code=abc-123')), isTrue);
    for (final input in [
      url,
      '$url?code=',
      '$url?code=a&code=b',
      '$url?code=123#access_token=other',
      '$url#access_token=other',
      '$url?code=a&next=other',
      '$url/other?code=a',
      'studio.guitarai.guitarai://elsewhere/callback?code=a',
      'studio.guitarai.guitarai://evil@auth/callback?code=a',
      'https://auth/callback?code=a',
    ]) {
      expect(Cloud.isEmailCallback(Uri.parse(input)), isFalse, reason: input);
    }
  });

  testWidgets('Profile opens one sign-in form with a link and optional code', (tester) async {
    final client = (await tester.runAsync(
      () async => sb.SupabaseClient(
        'https://project.example.invalid',
        'sb_publishable_test',
        authOptions: sb.AuthClientOptions(
          autoRefreshToken: false,
          pkceAsyncStorage: MemoryCodeVerifier(),
        ),
        httpClient: MockClient((req) async {
          expect(req.url.path, '/auth/v1/otp');
          return http.Response('{}', 200, headers: {'content-type': 'application/json'});
        }),
      ),
    ))!;
    final cloud = Cloud(client);
    final progress = Progress(MemoryProgress(), {
      'prefs': {'onboarded': true},
    });
    try {
      await tester.pumpWidget(
        CloudScope(cloud: cloud, child: guitarApp(progress, openProfile: true)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Аккаунт'), findsOneWidget);
      await tester.tap(find.text('Аккаунт'));
      await tester.pumpAndSettle();
      expect(find.text('Получить письмо'), findsOneWidget);
      await tester.tap(find.text('Создать'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText), email);
      await tester.tap(find.text('Получить письмо'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Откройте ссылку'), findsOneWidget);
      expect(find.byType(EditableText), findsNothing);
      await tester.tap(find.text('Ввести код из письма'));
      await tester.pumpAndSettle();
      expect(find.text('Подтвердить код'), findsOneWidget);
      await tester.tap(find.text('Изменить почту'));
      await tester.pumpAndSettle();
      expect(find.text('Получить письмо'), findsOneWidget);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      cloud.dispose();
      await tester.runAsync(client.dispose);
    }
  });

  test('Account namespace preserves guest progress and copies each session once', () async {
    final guest = Progress(MemoryProgress());
    final account = Progress(MemoryProgress(), {}, userId);
    final second = Progress(MemoryProgress(), {}, '4979b8cb-c017-4b6c-a07c-190d8d834ded');
    addTearDown(guest.dispose);
    addTearDown(account.dispose);
    addTearDown(second.dispose);
    final session = Session(
      lesson: 'open',
      seconds: 25,
      hits: 3,
      attempts: 4,
      bpm: 80,
      finished: true,
    );
    await guest.record(session);
    expect(await account.importGuest(guest), 1);
    expect(await account.importGuest(guest), 0);
    expect(await second.importGuest(guest), 1);
    expect(guest.history.single.id, session.id);
    expect(account.history.single.id, isNot(second.history.single.id));
    expect(account.history.single.seconds, session.seconds);
    await account.reset();
    expect(second.history, hasLength(1));
    expect(guest.history, hasLength(1));
  });

  test('Delivery limits and team-only emails give distinct errors', () async {
    for (final (status, code, issue) in [
      (403, 'email_address_not_authorized', EmailDeliveryIssue.restricted),
      (429, 'over_email_send_rate_limit', EmailDeliveryIssue.rateLimit),
    ]) {
      final client = sb.SupabaseClient(
        'https://project.example.invalid',
        'sb_publishable_test',
        authOptions: sb.AuthClientOptions(
          autoRefreshToken: false,
          pkceAsyncStorage: MemoryCodeVerifier(),
        ),
        httpClient: MockClient(
          (_) async => http.Response(
            jsonEncode({'code': code, 'message': 'delivery failed'}),
            status,
            headers: {'content-type': 'application/json', 'x-supabase-api-version': '2024-01-01'},
          ),
        ),
      );
      final cloud = Cloud(client);
      try {
        await expectLater(cloud.requestCode(email, create: true), throwsA(issue));
        expect(cloud.accountId, isNull);
      } finally {
        cloud.dispose();
        await client.dispose();
      }
    }
  });

  test('Email link, OTP, owner check, cloud consent and local sign-out', () async {
    final expires = DateTime.now().add(const Duration(hours: 1));
    final jwt = [
      tokenPart({'alg': 'HS256', 'typ': 'JWT'}),
      tokenPart({'exp': expires.millisecondsSinceEpoch ~/ 1000, 'sub': userId}),
      'test-signature',
    ].join('.');
    final paths = <String>[];
    final createUserValues = <bool>[];
    final client = sb.SupabaseClient(
      'https://project.example.invalid',
      'sb_publishable_test',
      authOptions: sb.AuthClientOptions(
        autoRefreshToken: false,
        pkceAsyncStorage: MemoryCodeVerifier(),
      ),
      httpClient: MockClient((req) async {
        paths.add(req.url.path);
        final body = req.body.isNotEmpty ? jsonDecode(req.body) as Json : <String, dynamic>{};
        switch (req.url.path) {
          case '/auth/v1/otp':
            expect(body['email'], email);
            expect(req.url.queryParameters['redirect_to'], Cloud.emailRedirect);
            expect(body['code_challenge_method'], 's256');
            expect(body['code_challenge'], isNotEmpty);
            createUserValues.add(body['create_user'] as bool);
            return http.Response('{}', 200, headers: {'content-type': 'application/json'});
          case '/auth/v1/token':
          case '/auth/v1/verify':
            if (req.url.path.endsWith('token')) {
              expect(req.url.queryParameters['grant_type'], 'pkce');
              expect(body['auth_code'], 'code-one');
              expect(body['code_verifier'], isNotEmpty);
            } else {
              expect(body, containsPair('type', 'email'));
              expect(body, containsPair('token', '123456'));
            }
            return http.Response(
              jsonEncode({
                'access_token': jwt,
                'refresh_token': 'test-only',
                'expires_in': 3600,
                'token_type': 'bearer',
                'user': {
                  'id': userId,
                  'email': email,
                  'email_confirmed_at': '2026-03-01T10:00:00Z',
                  'aud': 'authenticated',
                  'created_at': '2026-03-01T10:00:00Z',
                  'app_metadata': <String, dynamic>{},
                },
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          case '/functions/v1/guitar-coach':
            expect(body, {'question': 'Ритм?', 'lang': 'ru'});
            expect(req.headers['authorization'], 'Bearer $jwt');
            return http.Response(
              '{"answer":"Играй в медленном темпе."}',
              200,
              headers: {'content-type': 'application/json'},
            );
          case '/auth/v1/logout':
            return http.Response('', 204);
          default:
            throw StateError('Unexpected URL ${req.url.path}');
        }
      }),
    );
    final cloud = Cloud(client);
    final signedIn = Progress(MemoryProgress(), {}, userId);
    final guest = Progress(MemoryProgress());
    addTearDown(() async {
      cloud.dispose();
      signedIn.dispose();
      guest.dispose();
      await client.dispose();
    });
    await cloud.requestCode(email, create: true);
    await client.auth.getSessionFromUrl(Uri.parse('${Cloud.emailRedirect}?code=code-one'));
    expect(cloud.accountId, userId);
    await cloud.signOut();
    expect(cloud.accountId, isNull);
    await expectLater(
      client.auth.getSessionFromUrl(Uri.parse('${Cloud.emailRedirect}?code=code-one')),
      throwsA(isA<sb.AuthException>()),
    );
    await cloud.requestCode(email, create: false);
    expect(createUserValues, [true, false]);
    await cloud.verifyCode(email, '123456');
    expect(cloud.accountId, userId);
    expect(cloud.email, email);
    await expectLater(cloud.ask('Ритм?', guest), throwsStateError);
    await expectLater(cloud.ask('Ритм?', signedIn), throwsStateError);
    await signedIn.set('cloud', true);
    expect(await cloud.ask('Ритм?', signedIn), 'Играй в медленном темпе.');
    await cloud.signOut();
    expect(cloud.accountId, isNull);
    expect(paths.where((path) => path.startsWith('/functions/')), hasLength(1));
  });
}
