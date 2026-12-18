import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'core/config/app_config.dart';
import 'core/network/api_client.dart';
import 'core/theme/theme_store.dart';
import 'services/offline_cache.dart';
import 'services/auth_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = await SharedPreferences.getInstance();
  final themeStore = ThemeStore(preferences);
  final offlineCache = OfflineCache(preferences);
  final problem = AppConfig.problem;
  if (problem != null) {
    runApp(
      _providers(
        themeStore,
        offlineCache,
        HomeLearnApp(startupError: StateError(problem)),
      ),
    );
    return;
  }
  ApiClient.instance.onSessionExpired = showLoginAfterSessionExpired;
  try {
    final user = await AuthService().restoreSession();
    runApp(
      _providers(
        themeStore,
        offlineCache,
        HomeLearnApp(signedIn: user != null),
      ),
    );
  } catch (error) {
    runApp(
      _providers(themeStore, offlineCache, HomeLearnApp(startupError: error)),
    );
  }
}

Widget _providers(
  ThemeStore themeStore,
  OfflineCache offlineCache,
  Widget child,
) => MultiProvider(
  providers: [
    ChangeNotifierProvider.value(value: themeStore),
    Provider.value(value: offlineCache),
  ],
  child: child,
);
