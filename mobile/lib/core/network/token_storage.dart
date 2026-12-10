import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class StoredUser {
  const StoredUser({required this.id, required this.email});
  final String id;
  final String email;
}

/// Persists the session (tokens + basic user info) between app launches.
abstract class TokenStorage {
  Future<String?> readAccessToken();
  Future<String?> readRefreshToken();
  Future<StoredUser?> readUser();
  Future<void> saveTokens({required String accessToken, required String refreshToken});
  Future<void> saveUser(StoredUser user);
  Future<void> clear();
}

/// Android Keystore-backed storage, with an in-memory cache so the auth
/// interceptor does not hit the platform channel on every request.
class SecureTokenStorage implements TokenStorage {
  SecureTokenStorage([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;
  final Map<String, String?> _cache = {};

  static const _access = 'auth.access_token';
  static const _refresh = 'auth.refresh_token';
  static const _userId = 'auth.user_id';
  static const _userEmail = 'auth.user_email';

  Future<String?> _read(String key) async {
    if (_cache.containsKey(key)) return _cache[key];
    final value = await _storage.read(key: key);
    _cache[key] = value;
    return value;
  }

  Future<void> _write(String key, String value) async {
    _cache[key] = value;
    await _storage.write(key: key, value: value);
  }

  @override
  Future<String?> readAccessToken() => _read(_access);

  @override
  Future<String?> readRefreshToken() => _read(_refresh);

  @override
  Future<StoredUser?> readUser() async {
    final id = await _read(_userId);
    final email = await _read(_userEmail);
    if (id == null || email == null) return null;
    return StoredUser(id: id, email: email);
  }

  @override
  Future<void> saveTokens({required String accessToken, required String refreshToken}) async {
    await _write(_access, accessToken);
    await _write(_refresh, refreshToken);
  }

  @override
  Future<void> saveUser(StoredUser user) async {
    await _write(_userId, user.id);
    await _write(_userEmail, user.email);
  }

  @override
  Future<void> clear() async {
    for (final key in [_access, _refresh, _userId, _userEmail]) {
      _cache[key] = null;
      await _storage.delete(key: key);
    }
  }
}

/// For tests.
class InMemoryTokenStorage implements TokenStorage {
  String? accessToken;
  String? refreshToken;
  StoredUser? user;

  @override
  Future<String?> readAccessToken() async => accessToken;

  @override
  Future<String?> readRefreshToken() async => refreshToken;

  @override
  Future<StoredUser?> readUser() async => user;

  @override
  Future<void> saveTokens({required String accessToken, required String refreshToken}) async {
    this.accessToken = accessToken;
    this.refreshToken = refreshToken;
  }

  @override
  Future<void> saveUser(StoredUser user) async => this.user = user;

  @override
  Future<void> clear() async {
    accessToken = null;
    refreshToken = null;
    user = null;
  }
}

/// Broadcasts "the session ended without the user asking" (refresh failed),
/// so the auth notifier can switch to signed-out without a provider cycle.
class SessionEvents {
  final _expired = StreamController<void>.broadcast();

  Stream<void> get onExpired => _expired.stream;

  void notifyExpired() {
    if (!_expired.isClosed) _expired.add(null);
  }

  void dispose() => _expired.close();
}
