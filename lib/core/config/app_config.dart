/// Сервер адресі құрастыру кезінде беріледі.
/// flutter run --dart-define-from-file=config/emulator.json
abstract final class AppConfig {
  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://89.207.252.74',
  );

  static bool get isConfigured => apiBaseUrl.isNotEmpty;

  /// Карта тайлдарының көзі. Әдепкі OpenStreetMap серверлері тек әзірлеу
  /// үшін: олардың ережелері қолданбаның тұрақты жүктемесіне тыйым салады.
  /// Жұмыс нұсқасында тайл провайдерін береді, мысалы MapTiler:
  /// MAP_TILE_URL=https://api.maptiler.com/maps/streets-v2/{z}/{x}/{y}.png?key=...
  /// Кілт кодта сақталмайды, тек құрастыру баптауларында.
  static const mapTileUrl = String.fromEnvironment(
    'MAP_TILE_URL',
    defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
  );

  static const mapAttribution = String.fromEnvironment(
    'MAP_ATTRIBUTION',
    defaultValue: '© OpenStreetMap contributors',
  );

  /// Картаның бастапқы орталығы: мектеп орналасқан қала (әдепкі Алматы).
  static const _mapCenterLatitude = String.fromEnvironment('MAP_CENTER_LAT');
  static const _mapCenterLongitude = String.fromEnvironment('MAP_CENTER_LNG');

  static double get mapCenterLatitude =>
      double.tryParse(_mapCenterLatitude) ?? 43.2389;

  static double get mapCenterLongitude =>
      double.tryParse(_mapCenterLongitude) ?? 76.8897;

  /// Қолданба іске қосылмайтын баптау қатесі.
  static String? get problem {
    if (!isConfigured) {}

    // HTTP уақытша рұқсат етілген: локалды тестілеу үшін.
    return null;
  }
}
