import 'dart:convert';

import 'package:api_repository/api_repository.dart';
import 'package:database_client/database_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_authentication_client/go_authentication_client.dart';
import 'package:persistent_storage/persistent_storage.dart';
import 'package:token_storage/token_storage.dart';
import 'package:user_repository/user_repository.dart';

void main() {
  const url = String.fromEnvironment('M4_GATEWAY_URL');
  test('M4 restores a rotated session and clears it on logout', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    const key = 'user_access_token';
    final storage = SharedPreferencesTokenStorage(
      read: () async => prefs.getString(key),
      save: (value) async => prefs.setString(key, value),
      clear: () async => prefs.remove(key),
    );
    UserRepository open(GoApiClient api) {
      return UserRepository(
        authenticationClient: GoAuthenticationClient(
          goApiClient: api,
          tokenStorage: storage,
        ),
        databaseClient: GoDatabaseClient(goApiClient: api),
      );
    }

    final name = 'm405_${DateTime.now().microsecondsSinceEpoch}';
    final email = '$name@example.test';
    const password = 'fixture-only-password';
    final creator = GoApiClient(baseUrl: url);
    await creator.register(email: email, username: name, password: password);
    final id = creator.currentUserId!;
    // Force logout's own 401 retry while a second refresh tries to start.
    final initialRefresh = creator.refreshToken!;
    final rotations = <String>[];
    creator
      ..accessToken = 'expired-fixture-access'
      ..onTokensUpdated = (_, refresh) => rotations.add(refresh);
    final logout = creator.logout();
    expect(await creator.refreshTokens(), isFalse);
    await logout;
    expect(rotations, hasLength(1));
    expect(rotations.single != initialRefresh, isTrue);
    for (final token in [initialRefresh, rotations.single]) {
      final probe = GoApiClient(baseUrl: url)..refreshToken = token;
      expect(await probe.refreshTokens(), isFalse);
    }
    final users = open(GoApiClient(baseUrl: url));
    await users.logInWithPassword(email: email, password: password);
    final saved = jsonDecode(prefs.getString(key)!) as Map<String, dynamic>;
    final old = saved['refresh'] as String;
    saved['access'] = 'invalid-fixture-access';
    await prefs.setString(key, jsonEncode(saved));
    final client = GoApiClient(baseUrl: url);
    addTearDown(client.disconnectWebSocket);
    final connected = client.webSocketStream.firstWhere(
      (event) => event['status'] == 'connected',
    );
    final restored = open(client);
    final user = await restored.user
        .firstWhere((u) => !u.isAnonymous)
        .timeout(const Duration(seconds: 10));
    expect(user.id, id);
    await connected.timeout(const Duration(seconds: 5));
    final current = jsonDecode(prefs.getString(key)!) as Map<String, dynamic>;
    final rotated = current['refresh'] as String;
    expect(rotated.isNotEmpty && rotated != old, isTrue);
    await restored.logOut();
    expect(await storage.readToken(), isNull);
    final reopened = open(GoApiClient(baseUrl: url));
    expect((await reopened.user.first).isAnonymous, isTrue);
    for (final value in [old, rotated]) {
      final probe = GoApiClient(baseUrl: url)..refreshToken = value;
      expect(await probe.refreshTokens(), isFalse);
    }
  }, skip: url.isEmpty);
}
