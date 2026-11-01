import 'package:flutter/material.dart';

import 'app/app.dart';
import 'core/config/app_config.dart';
import 'core/network/api_client.dart';
import 'services/auth_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final problem = AppConfig.problem;
  if (problem != null) {
    runApp(HomeLearnApp(startupError: StateError(problem)));
    return;
  }
  ApiClient.instance.onSessionExpired = showLoginAfterSessionExpired;
  try {
    final user = await AuthService().restoreSession();
    runApp(HomeLearnApp(signedIn: user != null));
  } catch (error) {
    runApp(HomeLearnApp(startupError: error));
  }
}
