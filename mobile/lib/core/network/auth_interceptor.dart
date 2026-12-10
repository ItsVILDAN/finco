import 'package:dio/dio.dart';

import 'token_storage.dart';

/// Adds `Authorization: Bearer <access>` and, on a 401, tries exactly one
/// `/auth/refresh` (storing the rotated pair) before retrying the request.
/// If refreshing fails the session is cleared and [SessionEvents] fires.
///
/// It is a [QueuedInterceptor], so concurrent 401s refresh only once: later
/// ones notice the token already changed and simply retry.
class AuthInterceptor extends QueuedInterceptor {
  AuthInterceptor({
    required this._storage,
    required this._plainDio,
    required this._events,
  });

  final TokenStorage _storage;

  /// A Dio without this interceptor, used for refresh + retry (re-entering a
  /// queued interceptor from its own error handler would deadlock).
  final Dio _plainDio;
  final SessionEvents _events;

  static const _retriedKey = 'auth_retried';
  static const _publicPaths = ['/auth/login', '/auth/register', '/auth/refresh', '/health'];

  static bool _isPublic(RequestOptions o) => _publicPaths.any((p) => o.path.endsWith(p));

  @override
  Future<void> onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    if (!_isPublic(options)) {
      final token = await _storage.readAccessToken();
      if (token != null) options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    final options = err.requestOptions;
    if (err.response?.statusCode != 401 ||
        _isPublic(options) ||
        options.extra[_retriedKey] == true) {
      return handler.next(err);
    }

    final sentHeader = options.headers['Authorization'];
    final current = await _storage.readAccessToken();

    String newAccess;
    if (current != null && sentHeader != 'Bearer $current') {
      // Another request already refreshed while this one was in flight.
      newAccess = current;
    } else {
      final (token, rejected) = await _refresh();
      if (token == null) {
        // Only a definitive rejection ends the session; being offline must not.
        if (rejected) {
          await _storage.clear();
          _events.notifyExpired();
        }
        return handler.next(err);
      }
      newAccess = token;
    }

    try {
      final retry = options.copyWith(
        headers: {...options.headers, 'Authorization': 'Bearer $newAccess'},
        extra: {...options.extra, _retriedKey: true},
        data: options.data is FormData ? (options.data as FormData).clone() : options.data,
      );
      final response = await _plainDio.fetch<dynamic>(retry);
      handler.resolve(response);
    } on DioException catch (e) {
      handler.next(e);
    }
  }

  /// Returns the new access token, or `(null, rejected)` where `rejected`
  /// means the server refused the refresh (as opposed to a network failure).
  Future<(String?, bool)> _refresh() async {
    final refreshToken = await _storage.readRefreshToken();
    if (refreshToken == null) return (null, true);
    try {
      final res = await _plainDio.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: {'refresh_token': refreshToken},
      );
      final data = res.data;
      final access = data?['access_token'] as String?;
      final refresh = data?['refresh_token'] as String?;
      if (access == null || refresh == null) return (null, true);
      await _storage.saveTokens(accessToken: access, refreshToken: refresh);
      return (access, false);
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      return (null, status != null && status >= 400 && status < 500);
    }
  }
}
