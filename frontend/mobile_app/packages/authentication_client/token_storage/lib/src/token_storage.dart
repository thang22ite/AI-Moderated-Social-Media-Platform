/// {@template token_storage}
/// Token storage for the authentication client.
/// {@endtemplate}
abstract class TokenStorage {
  /// Returns the current token.
  Future<String?> readToken();

  /// Saves the current token.
  Future<void> saveToken(String token);

  /// Clears the current token.
  Future<void> clearToken();
}

/// {@template in_memory_token_storage}
/// In-memory token storage for the authentication client.
/// {@endtemplate}
class InMemoryTokenStorage implements TokenStorage {
  String? _token;

  @override
  Future<String?> readToken() async => _token;

  @override
  Future<void> saveToken(String token) async => _token = token;

  @override
  Future<void> clearToken() async => _token = null;
}

/// {@template shared_preferences_token_storage}
/// Persistent token storage backed by persistent storage or SharedPreferences.
/// {@endtemplate}
class SharedPreferencesTokenStorage implements TokenStorage {
  /// Handles the boolean result of SharedPreferences writes. Its in-memory
  /// cache can change even when the platform rejects a write.
  factory SharedPreferencesTokenStorage.checked({
    required String? Function() read,
    required Future<bool> Function(String) save,
    required Future<bool> Function() clear,
  }) {
    Future<void> write(String? value) async {
      final previous = read();
      try {
        final ok = await (value == null ? clear() : save(value));
        if (!ok) throw StateError('Session storage write failed');
      } catch (_) {
        if (read() == value && previous != value) {
          await (previous == null ? clear() : save(previous));
        }
        rethrow;
      }
    }

    return SharedPreferencesTokenStorage(
      read: () async => read(),
      save: write,
      clear: () => write(null),
    );
  }

  const SharedPreferencesTokenStorage({
    required Future<String?> Function() read,
    required Future<void> Function(String) save,
    required Future<void> Function() clear,
  })  : _read = read,
        _save = save,
        _clear = clear;

  final Future<String?> Function() _read;
  final Future<void> Function(String) _save;
  final Future<void> Function() _clear;

  @override
  Future<String?> readToken() => _read();

  @override
  Future<void> saveToken(String token) => _save(token);

  @override
  Future<void> clearToken() => _clear();
}
