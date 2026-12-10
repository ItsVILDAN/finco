import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/remote/finco_api.dart';
import 'api_config.dart';
import 'auth_interceptor.dart';
import 'token_storage.dart';

final apiBaseUrlProvider = Provider<String>((ref) => ApiConfig.baseUrl);

/// Override with [InMemoryTokenStorage] in tests.
final tokenStorageProvider = Provider<TokenStorage>((ref) => SecureTokenStorage());

final sessionEventsProvider = Provider<SessionEvents>((ref) {
  final events = SessionEvents();
  ref.onDispose(events.dispose);
  return events;
});

BaseOptions _baseOptions(String baseUrl) => BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: ApiConfig.connectTimeout,
      receiveTimeout: ApiConfig.receiveTimeout,
      sendTimeout: ApiConfig.sendTimeout,
      contentType: Headers.jsonContentType,
      responseType: ResponseType.json,
    );

/// Dio with the bearer/refresh interceptor.
final dioProvider = Provider<Dio>((ref) {
  final baseUrl = ref.watch(apiBaseUrlProvider);
  final plain = Dio(_baseOptions(baseUrl));
  final dio = Dio(_baseOptions(baseUrl))
    ..interceptors.add(AuthInterceptor(
      storage: ref.watch(tokenStorageProvider),
      plainDio: plain,
      events: ref.watch(sessionEventsProvider),
    ));
  ref.onDispose(() {
    dio.close(force: true);
    plain.close(force: true);
  });
  return dio;
});

final fincoApiProvider = Provider<FincoApi>((ref) => FincoApi(ref.watch(dioProvider)));
