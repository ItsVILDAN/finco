import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:finco/core/network/app_exception.dart';
import 'package:finco/core/network/auth_interceptor.dart';
import 'package:finco/core/network/token_storage.dart';
import 'package:flutter_test/flutter_test.dart';

/// Answers requests with [handler]; records the Authorization headers seen.
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.handler);
  final (int, Object?) Function(RequestOptions o) handler;
  final seen = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? body,
    Future<void>? cancel,
  ) async {
    seen.add('${o.path} ${o.headers['Authorization']}');
    final (status, data) = handler(o);
    return ResponseBody.fromString(
      jsonEncode(data),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late InMemoryTokenStorage storage;
  late SessionEvents events;

  (Dio, _FakeAdapter) build((int, Object?) Function(RequestOptions o) handler) {
    final adapter = _FakeAdapter(handler);
    final plain = Dio(BaseOptions(baseUrl: 'http://test/api/v1'))..httpClientAdapter = adapter;
    final dio = Dio(BaseOptions(baseUrl: 'http://test/api/v1'))
      ..httpClientAdapter = adapter
      ..interceptors.add(AuthInterceptor(storage: storage, plainDio: plain, events: events));
    return (dio, adapter);
  }

  setUp(() {
    storage = InMemoryTokenStorage()
      ..accessToken = 'old-access'
      ..refreshToken = 'old-refresh'
      ..user = const StoredUser(id: '1', email: 'me@finco.app');
    events = SessionEvents();
  });

  test('401 -> refresh rotates tokens and retries once', () async {
    final (dio, adapter) = build((o) {
      if (o.path == '/auth/refresh') {
        return (
          200,
          {
            'access_token': 'new-access',
            'refresh_token': 'new-refresh',
            'token_type': 'bearer',
            'expires_in': 900,
          },
        );
      }
      final auth = o.headers['Authorization'];
      return auth == 'Bearer new-access'
          ? (200, {'id': '1', 'email': 'me@finco.app'})
          : (401, {'detail': 'expired'});
    });

    final res = await dio.get<Map<String, dynamic>>('/auth/me');

    expect(res.data!['email'], 'me@finco.app');
    expect(storage.accessToken, 'new-access');
    expect(storage.refreshToken, 'new-refresh');
    expect(adapter.seen, [
      '/auth/me Bearer old-access',
      '/auth/refresh null',
      '/auth/me Bearer new-access',
    ]);
  });

  test('rejected refresh clears the session and emits expiry', () async {
    var expired = false;
    events.onExpired.listen((_) => expired = true);
    final (dio, _) = build((o) => (401, {'detail': 'Invalid token'}));

    final error = await dio
        .get<dynamic>('/transactions')
        .then<Object?>((_) => null, onError: (Object e) => e);
    await pumpEventQueue();

    expect(AppException.from(error!).kind, AppErrorKind.unauthorized);
    expect(storage.refreshToken, isNull);
    expect(expired, isTrue);
  });
}
