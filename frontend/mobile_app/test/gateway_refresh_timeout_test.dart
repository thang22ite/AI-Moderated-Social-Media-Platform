import 'dart:async';
import 'dart:convert';

import 'package:api_repository/api_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_authentication_client/go_authentication_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:token_storage/token_storage.dart';

void main() {
  test('logout preserves stored session until retry succeeds', () async {
    var attempts = 0;
    final transport = MockClient((req) async {
      if (req.url.path.endsWith('/login')) {
        return http.Response(
          '{"data":{"user":{"id":"one"},'
          '"access_token":"a","refresh_token":"r"}}',
          200,
        );
      }
      attempts++;
      expect(req.headers['Authorization'], 'Bearer a');
      expect(jsonDecode(req.body), {'refresh_token': 'r'});
      return attempts == 1
          ? http.Response('{"code":90001,"message":"failed"}', 500)
          : http.Response('{"data":{"logged_out":true}}', 200);
    });
    final api = GoApiClient(client: transport);
    final storage = InMemoryTokenStorage();
    final auth = GoAuthenticationClient(
      goApiClient: api,
      tokenStorage: storage,
    );
    await auth.logInWithPassword(email: 'one@example.test', password: 'test');
    final saved = await storage.readToken();
    expect(saved, isNotNull);
    await expectLater(auth.logOut(), throwsA(isA<Exception>()));
    expect(await storage.readToken(), saved);
    expect(api.accessToken, 'a');
    expect(api.refreshToken, 'r');
    expect((await auth.user.first).id, 'one');
    await auth.logOut();
    expect(attempts, 2);
    expect(await storage.readToken(), isNull);
    expect(api.refreshToken, isNull);
    expect((await auth.user.first).isAnonymous, isTrue);
  });

  test('refresh service failure keeps credentials for logout retry', () async {
    final api =
        GoApiClient(
            client: MockClient((req) async {
              if (req.url.path.endsWith('/refresh')) {
                return http.Response('{"code":90001}', 500);
              }
              return http.Response('{"code":30002}', 401);
            }),
          )
          ..accessToken = 'expired'
          ..refreshToken = 'r';
    await expectLater(api.logout(), throwsA(isA<ApiException>()));
    expect(api.refreshToken, 'r');
  });

  test('logout retries once with both rotated tokens', () async {
    final requests = <http.Request>[];
    final transport = MockClient((request) async {
      requests.add(request);
      if (requests.length == 1) return http.Response('{}', 401);
      if (request.url.path.endsWith('/auth/refresh')) {
        return http.Response(
          '{"data":{"access_token":"a2","refresh_token":"r2"}}',
          200,
        );
      }
      return http.Response('{"data":{"logged_out":true}}', 200);
    });
    final api = GoApiClient(client: transport)
      ..accessToken = 'a1'
      ..refreshToken = 'r1';
    await api.logout();
    expect(requests.map((r) => r.url.pathSegments.last), [
      'logout',
      'refresh',
      'logout',
    ]);
    expect(jsonDecode(requests.first.body), {'refresh_token': 'r1'});
    expect(jsonDecode(requests[1].body), {'refresh_token': 'r1'});
    expect(jsonDecode(requests.last.body), {'refresh_token': 'r2'});
    expect(requests.last.headers['Authorization'], 'Bearer a2');
    expect(api.refreshToken, isNull);
    expect(api.accessToken, isNull);
  });

  for (final slowRefresh in [true, false]) {
    final step = slowRefresh ? 'refresh' : 'retried reaction';
    testWidgets('$step times out without another mutation', (tester) async {
      final delayed = Completer<http.Response>();
      final requests = <http.Request>[];
      final transport = MockClient((request) async {
        requests.add(request);
        if (requests.length == 1) {
          return http.Response('{"code":30002,"message":"expired"}', 401);
        }
        if (!slowRefresh && request.url.path.endsWith('/auth/refresh')) {
          return http.Response('{"data":{"access_token":"new"}}', 200);
        }
        return delayed.future;
      });
      final api =
          GoApiClient(baseUrl: 'http://localhost/api/v1', client: transport)
            ..accessToken = 'old'
            ..refreshToken = 'fixture';
      final outcome = expectLater(
        api.addReaction(messageId: 'fixture', emoji: '👍'),
        throwsA(
          slowRefresh
              ? isA<ApiException>().having((e) => e.code, 'code', 30002)
              : isA<TimeoutException>(),
        ),
      );
      await tester.pump();
      expect(requests[1].url.path, '/api/v1/auth/refresh');
      await tester.pump(const Duration(seconds: 15));
      await outcome;
      delayed.complete(http.Response('{"data":{"access_token":"late"}}', 200));
      await tester.pump();
      expect(requests, hasLength(slowRefresh ? 2 : 3));
      expect(api.accessToken, slowRefresh ? 'old' : 'new');
      if (!slowRefresh) {
        expect(requests.last.url, requests.first.url);
        expect(requests.last.method, requests.first.method);
        expect(requests.last.bodyBytes, requests.first.bodyBytes);
        expect(requests.last.headers['Authorization'], 'Bearer new');
      }
    });
  }
}
