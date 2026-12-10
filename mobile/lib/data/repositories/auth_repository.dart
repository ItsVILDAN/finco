import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/app_exception.dart';
import '../../core/network/network_providers.dart';
import '../../core/network/token_storage.dart';
import '../remote/finco_api.dart';

class AuthUser {
  const AuthUser({required this.id, required this.email});
  final String id;
  final String email;

  @override
  bool operator ==(Object other) => other is AuthUser && other.id == id && other.email == email;

  @override
  int get hashCode => Object.hash(id, email);
}

/// Talks to /auth/* and keeps the token pair in [TokenStorage].
/// All methods throw [AppException] on failure.
class AuthRepository {
  AuthRepository(this._api, this._storage);

  final FincoApi _api;
  final TokenStorage _storage;

  /// The locally remembered session (works offline). Null when signed out.
  Future<AuthUser?> restoreSession() async {
    final refresh = await _storage.readRefreshToken();
    final user = await _storage.readUser();
    if (refresh == null || user == null) return null;
    return AuthUser(id: user.id, email: user.email);
  }

  Future<AuthUser> login(String email, String password) async {
    try {
      final tokens = await _api.login(CredentialsRequest(email: email, password: password));
      await _storage.saveTokens(
          accessToken: tokens.accessToken, refreshToken: tokens.refreshToken);
      final me = await _api.me();
      await _storage.saveUser(StoredUser(id: me.id, email: me.email));
      return AuthUser(id: me.id, email: me.email);
    } catch (e) {
      final ex = AppException.from(e);
      if (ex.kind == AppErrorKind.unauthorized) {
        throw AppException('Incorrect email or password',
            kind: ex.kind, statusCode: ex.statusCode);
      }
      throw ex;
    }
  }

  Future<AuthUser> register(String email, String password) async {
    try {
      await _api.register(CredentialsRequest(email: email, password: password));
    } catch (e) {
      throw AppException.from(e);
    }
    return login(email, password);
  }

  /// Always clears the local session, even if the server can't be reached.
  Future<void> logout() async {
    final refresh = await _storage.readRefreshToken();
    try {
      if (refresh != null) await _api.logout(RefreshRequest(refreshToken: refresh));
    } catch (_) {
      // Best effort: the refresh token expires server-side anyway.
    } finally {
      await _storage.clear();
    }
  }
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(fincoApiProvider), ref.watch(tokenStorageProvider)),
);
