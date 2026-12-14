import 'dart:async';
import 'dart:convert';

import 'package:api_repository/api_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_authentication_client/go_authentication_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:token_storage/token_storage.dart';

void main() {
  const pair = {'access': 'new-access', 'refresh': 'new-refresh'};

  GoApiClient clientFor(String operation) {
    return GoApiClient(
      baseUrl: 'http://127.0.0.1/api/v1',
      client: MockClient((request) async {
        expect(request.url.path, '/api/v1/auth/$operation');
        return http.Response(
          jsonEncode({
            'data': {
              if (operation != 'refresh') 'user': {'id': 'one'},
              'access_token': pair['access'],
              'refresh_token': pair['refresh'],
            },
          }),
          200,
        );
      }),
    );
  }

  for (final operation in ['login', 'register']) {
    for (final fail in [false, true]) {
      test('$operation waits for one storage write (failure: $fail)', () async {
        final api = clientFor(operation);
        final started = Completer<void>();
        final finish = Completer<void>();
        final writes = <String>[];
        final storage = SharedPreferencesTokenStorage(
          read: () async => null,
          save: (value) async {
            writes.add(value);
            if (!started.isCompleted) started.complete();
            await finish.future;
            if (fail) throw StateError('storage unavailable');
          },
          clear: () async {},
        );
        final auth = GoAuthenticationClient(
          goApiClient: api,
          tokenStorage: storage,
        );
        final users = <String>[];
        final subscription = auth.user.listen((user) {
          if (!user.isAnonymous) users.add(user.id);
        });
        addTearDown(subscription.cancel);
        final result = operation == 'login'
            ? auth.logInWithPassword(
                email: 'one@example.test',
                password: 'fixture',
              )
            : auth.signUpWithPassword(
                email: 'one@example.test',
                password: 'fixture',
                fullName: 'One',
                username: 'one',
              );
        await started.future.timeout(const Duration(seconds: 2));
        await pumpEventQueue();
        expect(users, isEmpty);
        expect(api.accessToken, isNull);
        expect(api.currentUserId, isNull);
        finish.complete();
        if (fail) {
          await expectLater(result, throwsA(isA<Exception>()));
          expect(api.currentUserId, isNull);
          expect(api.accessToken, isNull);
          expect(api.refreshToken, isNull);
        } else {
          await result;
          expect(api.currentUserId, 'one');
          expect(api.accessToken, pair['access']);
          expect(api.refreshToken, pair['refresh']);
        }
        await pumpEventQueue();
        expect(users, fail ? isEmpty : equals(['one']));
        expect(jsonDecode(writes.single), pair);
      });
    }
  }

  test('refresh persists the rotated pair once through the callback', () async {
    final api = clientFor('refresh')
      ..setTokens(access: 'old-access', refresh: 'old-refresh', connect: false);
    final writes = <String>[];
    GoAuthenticationClient(
      goApiClient: api,
      tokenStorage: SharedPreferencesTokenStorage(
        read: () async => null,
        save: (value) async => writes.add(value),
        clear: () async {},
      ),
    );
    expect(await api.refreshTokens(), isTrue);
    expect(jsonDecode(writes.single), pair);
    expect(api.accessToken, pair['access']);
    expect(api.refreshToken, pair['refresh']);
  });
}
