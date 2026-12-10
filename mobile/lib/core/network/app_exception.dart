import 'package:dio/dio.dart';

enum AppErrorKind { offline, timeout, unauthorized, server, client, cancelled, unknown }

/// A user-presentable error. Repositories/notifiers convert any thrown error
/// with [AppException.from] so the UI can simply show [message].
class AppException implements Exception {
  const AppException(this.message, {this.kind = AppErrorKind.unknown, this.statusCode});

  static const unreachableMessage = "Can't reach the server. Check your connection and try again.";

  final String message;
  final AppErrorKind kind;
  final int? statusCode;

  bool get isNetwork => kind == AppErrorKind.offline || kind == AppErrorKind.timeout;

  factory AppException.from(Object error) {
    if (error is AppException) return error;
    if (error is DioException) return AppException.fromDio(error);
    return AppException('Something went wrong: $error');
  }

  factory AppException.fromDio(DioException e) {
    if (e.error is AppException) return e.error! as AppException;
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return const AppException(unreachableMessage, kind: AppErrorKind.timeout);
      case DioExceptionType.connectionError:
        return const AppException(unreachableMessage, kind: AppErrorKind.offline);
      case DioExceptionType.cancel:
        return const AppException('Request cancelled', kind: AppErrorKind.cancelled);
      case DioExceptionType.badCertificate:
        return const AppException('Secure connection failed', kind: AppErrorKind.offline);
      case DioExceptionType.badResponse:
        final status = e.response?.statusCode;
        final detail = _detail(e.response?.data);
        if (status == 401) {
          return AppException(detail ?? 'Your session has expired. Please sign in again.',
              kind: AppErrorKind.unauthorized, statusCode: status);
        }
        if (status != null && status >= 500) {
          return AppException(detail ?? 'Server error ($status). Please try again later.',
              kind: AppErrorKind.server, statusCode: status);
        }
        return AppException(detail ?? 'Request failed ($status)',
            kind: AppErrorKind.client, statusCode: status);
      case DioExceptionType.unknown:
        // SocketException / HttpException etc. surface here.
        return const AppException(unreachableMessage, kind: AppErrorKind.offline);
    }
  }

  /// Extracts `{"detail": ...}` (FastAPI). Validation errors carry a list.
  static String? _detail(Object? data) {
    if (data is Map) {
      final d = data['detail'];
      if (d is String && d.isNotEmpty) return d;
      if (d is List && d.isNotEmpty) {
        final first = d.first;
        if (first is Map && first['msg'] is String) return first['msg'] as String;
      }
    }
    return null;
  }

  @override
  String toString() => 'AppException($kind, $statusCode): $message';
}
