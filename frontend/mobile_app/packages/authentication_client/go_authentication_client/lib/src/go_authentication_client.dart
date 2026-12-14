import 'dart:async';
import 'dart:convert';

import 'package:api_repository/api_repository.dart';
import 'package:authentication_client/authentication_client.dart';
import 'package:token_storage/token_storage.dart';

/// Go Backend implementation of [AuthenticationClient].
/// Communicates with Go Microservices Gateway (:8000).
class GoAuthenticationClient implements AuthenticationClient {
  GoAuthenticationClient({
    required GoApiClient goApiClient,
    required TokenStorage tokenStorage,
  })  : _apiClient = goApiClient,
        _tokenStorage = tokenStorage {
    _apiClient.onTokensUpdated = (access, refresh) {
      final payload = jsonEncode({'access': access, 'refresh': refresh});
      return _writeStorage(() => _tokenStorage.saveToken(payload));
    };
    _controller = StreamController<AuthenticationUser>.broadcast(
      onListen: () {
        _controller.add(_currentUser);
      },
    );
    unawaited(_restoreSession());
  }

  // Keep logout and subsequent account changes behind any pending save.
  // Only the queue recovers from errors. The caller observes the actual error.
  Future<void> _storageTail = Future<void>.value();

  Future<void> _writeStorage(Future<void> Function() write) {
    final result = _storageTail.then((_) => write());
    _storageTail = result.catchError((Object _) {});
    return result;
  }

  bool _restoreCancelled = false;
  bool _changingSession = false;

  Future<void> _restoreSession() async {
    try {
      final savedToken = await _tokenStorage.readToken();
      if (_restoreCancelled) return;
      if (savedToken != null && savedToken.isNotEmpty) {
        String access = savedToken;
        String refresh = '';
        if (savedToken.trim().startsWith('{')) {
          try {
            final decoded = jsonDecode(savedToken) as Map<String, dynamic>;
            access = decoded['access'] as String? ?? '';
            refresh = decoded['refresh'] as String? ?? '';
          } catch (_) {}
        }
        // Profile lookup may rotate an expired token before the chat handshake.
        _apiClient.setTokens(access: access, refresh: refresh, connect: false);
        final res = await _apiClient.getProfile('me');
        if (_restoreCancelled) return;
        final p = res['profile'] as Map<String, dynamic>? ?? res;
        final id = p['id'] as String? ?? '';
        if (id.isNotEmpty) {
          _apiClient.currentUserId = id;
          _apiClient.connectWebSocket();
          _currentUser = AuthenticationUser(
            id: id,
            email: p['email'] as String?,
            username: p['username'] as String?,
            fullName: p['full_name'] as String?,
            avatarUrl: p['avatar_url'] as String?,
            isNewUser: false,
          );
          _controller.add(_currentUser);
        }
      }
    } on ApiException catch (e) {
      if (_restoreCancelled) return;
      if (e.code == 401 || e.code == 403 || (e.code != null && e.code! >= 30000 && e.code! < 40000)) {
        _apiClient.clearTokens();
        await _writeStorage(_tokenStorage.clearToken);
      }
    } catch (_) {
      // In case of network error, leave as anonymous without wiping valid tokens
    }
  }

  final GoApiClient _apiClient;
  final TokenStorage _tokenStorage;
  late final StreamController<AuthenticationUser> _controller;
  AuthenticationUser _currentUser = AuthenticationUser.anonymous;

  @override
  Stream<AuthenticationUser> get user => _controller.stream;

  @override
  Future<void> logInWithPassword({
    required String password,
    String? email,
    String? phone,
  }) async {
    if (_changingSession) {
      throw LogInWithPasswordFailure(StateError('Session change in progress'));
    }
    _changingSession = true;
    _restoreCancelled = true;
    try {
      final effectiveEmail = email ?? '';
      final res = await _apiClient.login(
        email: effectiveEmail,
        password: password,
      );

      final userMap = res['user'] as Map<String, dynamic>? ?? {};

      _currentUser = AuthenticationUser(
        id: userMap['id'] as String? ?? '',
        email: userMap['email'] as String? ?? effectiveEmail,
        username: userMap['username'] as String?,
        fullName: userMap['full_name'] as String?,
        avatarUrl: userMap['avatar_url'] as String?,
        isNewUser: false,
      );
      _controller.add(_currentUser);
    } catch (error) {
      throw LogInWithPasswordFailure(error);
    } finally {
      _changingSession = false;
    }
  }

  @override
  Future<void> signUpWithPassword({
    required String password,
    required String fullName,
    required String username,
    String? avatarUrl,
    String? email,
    String? phone,
    String? pushToken,
  }) async {
    if (_changingSession) {
      throw SignUpWithPasswordFailure(StateError('Session change in progress'));
    }
    _changingSession = true;
    _restoreCancelled = true;
    try {
      final effectiveEmail = email ?? '';
      final effectiveUsername = username.isNotEmpty ? username : effectiveEmail.split('@').first;

      final res = await _apiClient.register(
        email: effectiveEmail,
        password: password,
        username: effectiveUsername,
        fullName: fullName,
        avatarUrl: avatarUrl,
        pushToken: pushToken,
      );

      final userMap = res['user'] as Map<String, dynamic>? ?? {};

      _currentUser = AuthenticationUser(
        id: userMap['id'] as String? ?? '',
        email: userMap['email'] as String? ?? effectiveEmail,
        username: userMap['username'] as String?,
        fullName: userMap['full_name'] as String?,
        avatarUrl: userMap['avatar_url'] as String?,
        isNewUser: false,
      );
      _controller.add(_currentUser);
    } catch (error) {
      throw SignUpWithPasswordFailure(error);
    } finally {
      _changingSession = false;
    }
  }

  @override
  Future<void> logOut() async {
    if (_changingSession) {
      throw LogOutFailure(StateError('Session change in progress'));
    }
    _changingSession = true;
    _restoreCancelled = true;
    try {
      await _apiClient.logout();
      await _writeStorage(_tokenStorage.clearToken);
      _currentUser = AuthenticationUser.anonymous;
      _controller.add(_currentUser);
    } catch (error) {
      throw LogOutFailure(error);
    } finally {
      _changingSession = false;
    }
  }
}
