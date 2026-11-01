import 'package:home_learn/core/config/app_config.dart';

/// Живые тесты создают пользователей и входят с учебным паролем, поэтому
/// запускаются только на локальном сервере. Причина пропуска или null.
String? get liveSkip {
  if (!AppConfig.isConfigured) return 'нужен API_BASE_URL';
  final host = Uri.parse(AppConfig.apiBaseUrl).host;
  const local = {'localhost', '127.0.0.1', '10.0.2.2'};
  return local.contains(host) ? null : 'только локальный сервер, а не $host';
}
