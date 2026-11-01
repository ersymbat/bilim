import 'package:flutter/foundation.dart';

/// Сервер адресі кодқа жазылмайды: ол құрастыру кезінде беріледі.
/// `flutter run --dart-define-from-file=config/emulator.json`
abstract final class AppConfig {
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL');

  static bool get isConfigured => apiBaseUrl.isNotEmpty;

  /// Қолданба іске қосылмайтын баптау қатесі. Шығарылатын нұсқа құпия сөз бен
  /// токендерді ашық HTTP арқылы жібермеуі керек.
  static String? get problem {
    if (!isConfigured) return 'Қолданбада сервер адресі бапталмаған.';
    if (kReleaseMode && !apiBaseUrl.startsWith('https://')) {
      return 'Шығарылатын нұсқаға HTTPS адресі қажет.';
    }
    return null;
  }
}
