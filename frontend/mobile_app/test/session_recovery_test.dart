import 'dart:async';
import 'dart:convert';

import 'package:api_repository/api_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_authentication_client/go_authentication_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:token_storage/token_storage.dart';

const _saved = '{"access":"old","refresh":"r"}';
http.Response _expired() => http.Response('{"code":30001}', 401);
http.Response _pair() => http.Response(
  '{"data":{"access_token":"new","refresh_token":"rotated",'
  '"user":{"id":"one"}}}',
  200,
);

GoApiClient _client(Future<http.Response> Function(http.Request) handler) =>
    GoApiClient(
      baseUrl: 'http://127.0.0.1/api/v1',
      client: MockClient(handler),
    );

Map<String, dynamic> _fields(String data) =>
    jsonDecode(data) as Map<String, dynamic>;

void main() {
  test('logout blocks a later manual refresh and a background 401', () async {
    final started = Completer<void>();
    final release = Completer<void>();
    var rotations = 0;
    final api = _client((req) async {
      if (req.url.path.endsWith('/logout')) {
        expect(_fields(req.body)['refresh_token'], 'r');
        started.complete();
        await release.future;
        return http.Response('{"data":{"logged_out":true}}', 200);
      }
      if (req.url.path.endsWith('/refresh')) {
        rotations++;
        return _pair();
      }
      return _expired();
    })..setTokens(access: 'old', refresh: 'r', connect: false);
    final logout = api.logout();
    await started.future;
    final refreshing = api.refreshTokens();
    await expectLater(api.getProfile('me'), throwsA(isA<ApiException>()));
    release.complete();
    await logout;
    expect(await refreshing, isFalse);
    expect(rotations, 0);
    expect(api.refreshToken, isNull);
  });

  test('failed logout releases refresh for the same session', () async {
    final api = _client(
      (req) async => req.url.path.endsWith('/refresh')
          ? _pair()
          : http.Response('{"code":90001}', 500),
    )..setTokens(access: 'old', refresh: 'r', connect: false);
    await expectLater(api.logout(), throwsA(isA<ApiException>()));
    expect(await api.refreshTokens(), isTrue);
    expect(api.refreshToken, 'rotated');
  });

  test(
    'previous refresh cannot queue a save during an account change',
    () async {
      final response = Completer<http.Response>();
      final started = Completer<void>();
      final release = Completer<void>();
      String? stored;
      final api = _client((req) async {
        if (req.url.path.endsWith('/refresh')) return response.future;
        return http.Response(
          '{"data":{"access_token":"two","refresh_token":"r2",'
          '"user":{"id":"two"}}}',
          200,
        );
      })..setTokens(access: 'old', refresh: 'r', connect: false);
      final auth = GoAuthenticationClient(
        goApiClient: api,
        tokenStorage: SharedPreferencesTokenStorage(
          read: () async => null,
          save: (value) async {
            if (!started.isCompleted) started.complete();
            await release.future;
            stored = value;
          },
          clear: () async => stored = null,
        ),
      );
      final old = expectLater(
        api.refreshTokens(),
        throwsA(isA<ApiException>()),
      );
      final login = auth.logInWithPassword(
        email: 'two@example.test',
        password: 'fixture',
      );
      await started.future;
      await expectLater(auth.logOut(), throwsA(isA<Exception>()));
      response.complete(_pair());
      await pumpEventQueue();
      release.complete();
      await login;
      await old;
      expect(api.currentUserId, 'two');
      expect(_fields(stored!)['refresh'], 'r2');
    },
  );

  test('upload keeps tokens on refresh failure and can retry', () async {
    var refreshes = 0;
    var uploads = 0;
    final api = _client((request) async {
      expect(request.url.path, '/api/v1/auth/refresh');
      refreshes++;
      return refreshes == 1 ? http.Response('{}', 500) : _pair();
    })..setTokens(access: 'old', refresh: 'r', connect: false);
    Future<String> upload() =>
        api.uploadMediaBytes(bytes: [1], filename: 'test.png');
    await http.runWithClient(
      () async {
        await expectLater(
          upload(),
          throwsA(isA<ApiException>().having((e) => e.code, 'code', 500)),
        );
        expect(api.refreshToken, 'r');
        expect(uploads, 1);
        expect(await upload(), 'http://127.0.0.1/media/test.png');
        expect(uploads, 3);
      },
      () => MockClient((request) async {
        uploads++;
        return request.headers['Authorization'] == 'Bearer new'
            ? http.Response('{"data":{"url":"/media/test.png"}}', 200)
            : _expired();
      }),
    );
  });

  for (final late in [false, true]) {
    test('two 401s share rotation even when second is late: $late', () async {
      final release = Completer<void>();
      var refreshes = 0;
      var reads = 0;
      final api = _client((request) async {
        if (request.url.path.endsWith('/refresh')) {
          refreshes++;
          if (!late) await release.future;
          return refreshes == 1 ? _pair() : _expired();
        }
        reads++;
        if (request.headers['Authorization'] == 'Bearer new') {
          return http.Response('{"data":{"id":"one"}}', 200);
        }
        if (late && reads == 2) await release.future;
        return _expired();
      })..setTokens(access: 'old', refresh: 'r', connect: false);
      final results = Future.wait([api.getProfile('me'), api.getProfile('me')]);
      await pumpEventQueue();
      release.complete();
      expect((await results).map((p) => p['id']), ['one', 'one']);
      expect(refreshes, 1);
      expect(reads, 4);
    });
  }

  for (final action in ['logout', 'switch']) {
    test('late 401 never replays a request after $action', () async {
      final reply = Completer<http.Response>();
      var reads = 0;
      final api = _client((request) async {
        if (request.url.path.endsWith('/logout')) {
          return http.Response('{"data":{"logged_out":true}}', 200);
        }
        reads++;
        return reply.future;
      })..setTokens(access: 'old', refresh: 'r', connect: false);
      final result = expectLater(
        api.getProfile('me'),
        throwsA(isA<ApiException>()),
      );
      await pumpEventQueue();
      if (action == 'logout') {
        await api.logout();
      } else {
        api.setTokens(access: 'other', refresh: 'other-r', connect: false);
      }
      reply.complete(_expired());
      await result;
      expect(reads, 1);
      expect(api.accessToken, action == 'logout' ? isNull : equals('other'));
    });
  }

  test('shared refresh failure is released for the next attempt', () async {
    var refreshes = 0;
    final api = _client((req) async {
      if (req.url.path.endsWith('/refresh')) {
        refreshes++;
        return refreshes == 1 ? http.Response('{}', 500) : _pair();
      }
      return req.headers['Authorization'] == 'Bearer new'
          ? http.Response('{"data":{"id":"one"}}', 200)
          : _expired();
    })..setTokens(access: 'old', refresh: 'r', connect: false);
    await Future.wait([
      for (var i = 0; i < 2; i++)
        expectLater(
          api.getProfile('me'),
          throwsA(isA<ApiException>().having((e) => e.code, 'status', 500)),
        ),
    ]);
    expect(refreshes, 1);
    expect((await api.getProfile('me'))['id'], 'one');
    expect(refreshes, 2);
  });
  for (final action in ['logout', 'login']) {
    test('slow refresh save cannot overwrite a later $action', () async {
      final pending = Completer<void>();
      final started = Completer<void>();
      String? stored;
      final api = _client((request) async {
        if (request.url.path.endsWith('/logout')) {
          expect(_fields(request.body)['refresh_token'], 'rotated');
          return http.Response('{"data":{"logged_out":true}}', 200);
        }
        if (request.url.path.endsWith('/login')) {
          return http.Response(
            '{"data":{"access_token":"two","refresh_token":"r2",'
            '"user":{"id":"two"}}}',
            200,
          );
        }
        return _pair();
      })..setTokens(access: 'old', refresh: 'r', connect: false);
      final auth = GoAuthenticationClient(
        goApiClient: api,
        tokenStorage: SharedPreferencesTokenStorage(
          read: () async => null,
          save: (value) async {
            if (!started.isCompleted) {
              started.complete();
              await pending.future;
            }
            stored = value;
          },
          clear: () async {
            stored = null;
          },
        ),
      );
      final refreshing = api.refreshTokens();
      await started.future;
      final next = action == 'logout'
          ? auth.logOut()
          : auth.logInWithPassword(
              email: 'two@example.test',
              password: 'fixture',
            );
      await pumpEventQueue();
      pending.complete();
      await refreshing;
      await next;
      expect(api.currentUserId, action == 'logout' ? isNull : equals('two'));
      if (action == 'logout') {
        expect(stored, isNull);
      } else {
        expect(_fields(stored!)['refresh'], 'r2');
      }
    });
  }
  test('failed rotation save is reported and does not block logout', () async {
    final api = _client(
      (req) async => req.url.path.endsWith('/logout')
          ? http.Response('{"data":{"logged_out":true}}', 200)
          : _pair(),
    )..setTokens(access: 'old', refresh: 'r', connect: false);
    var cleared = false;
    final auth = GoAuthenticationClient(
      goApiClient: api,
      tokenStorage: SharedPreferencesTokenStorage(
        read: () async => null,
        save: (_) async => throw StateError('failed'),
        clear: () async {
          cleared = true;
        },
      ),
    );
    await expectLater(api.refreshTokens(), throwsStateError);
    expect(api.refreshToken, 'rotated');
    await auth.logOut();
    expect(cleared, isTrue);
  });
  test(
    'failed account change restores the cached pair and previous bearer',
    () async {
      String? cached = _saved;
      final storage = SharedPreferencesTokenStorage.checked(
        read: () => cached,
        save: (value) async {
          cached = value;
          return value == _saved;
        },
        clear: () async => true,
      );
      final api =
          _client((request) async {
              if (request.url.path.endsWith('/login')) return _pair();
              expect(request.headers['Authorization'], 'Bearer old');
              return http.Response('{"data":{"id":"previous"}}', 200);
            })
            ..setTokens(
              access: 'old',
              refresh: 'r',
              userId: 'previous',
              connect: false,
            )
            ..onTokensUpdated = (a, r) =>
                storage.saveToken(jsonEncode({'access': a, 'refresh': r}));
      await expectLater(
        api.login(email: 'two@example.test', password: 'fixture'),
        throwsStateError,
      );
      expect(cached, _saved);
      expect(api.currentUserId, 'previous');
      expect(api.refreshToken, 'r');
      await api.getProfile('me');
    },
  );
  for (final status in [500, 401]) {
    test(
      'restore clears storage only for rejected refresh ($status)',
      () async {
        final storage = InMemoryTokenStorage();
        await storage.saveToken(_saved);
        var attempts = 0;
        final api = _client((request) async {
          if (request.url.path.endsWith('/refresh')) {
            attempts++;
            return attempts == 1 ? http.Response('{}', status) : _pair();
          }
          if (request.headers['Authorization'] == 'Bearer new') {
            return http.Response('{"data":{"id":"one"}}', 200);
          }
          return _expired();
        });
        final auth = GoAuthenticationClient(
          goApiClient: api,
          tokenStorage: storage,
        );
        await pumpEventQueue();
        expect((await auth.user.first).isAnonymous, isTrue);
        expect(attempts, 1);
        expect(
          await storage.readToken(),
          status == 401 ? isNull : equals(_saved),
        );
        if (status == 500) {
          expect((await api.getProfile('me'))['id'], 'one');
          expect(attempts, 2);
          expect(
            _fields((await storage.readToken())!)['refresh'],
            'rotated',
          );
        }
      },
    );
  }
}
