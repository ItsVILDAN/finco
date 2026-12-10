/// Backend configuration.
///
/// Override at build/run time with
/// `flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8000/api/v1`.
abstract final class ApiConfig {
  /// The Android emulator reaches the host machine at 10.0.2.2.
  static const baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000/api/v1',
  );

  static const connectTimeout = Duration(seconds: 10);

  /// Statement parsing and AI analysis can take a while.
  static const receiveTimeout = Duration(seconds: 60);
  static const sendTimeout = Duration(seconds: 60);
}
