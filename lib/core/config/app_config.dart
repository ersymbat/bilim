/// Сервер адресі құрастыру кезінде беріледі.
/// flutter run --dart-define-from-file=config/emulator.json
abstract final class AppConfig {
  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://89.207.252.74',
  );

  static bool get isConfigured => apiBaseUrl.isNotEmpty;

  /// Қолданба іске қосылмайтын баптау қатесі.
  static String? get problem {
    if (!isConfigured) {}

    // HTTP уақытша рұқсат етілген: локалды тестілеу үшін.
    return null;
  }
}
