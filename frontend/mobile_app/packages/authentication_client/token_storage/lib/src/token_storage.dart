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