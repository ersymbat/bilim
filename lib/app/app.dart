import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../core/constants/app_strings.dart';
import '../core/theme/app_theme.dart';
import '../shared/widgets/state_views.dart';
import 'routes.dart';

/// Кез келген экраннан кіру бетіне өту үшін: сессия серверде аяқталуы мүмкін.
final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

void showLoginAfterSessionExpired() {
  final navigator = rootNavigatorKey.currentState;
  if (navigator == null) return;
  navigator.pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
  showMessage(navigator.context, 'Сессия аяқталды. Жүйеге қайта кіріңіз.');
}

class HomeLearnApp extends StatelessWidget {
  const HomeLearnApp({this.signedIn = false, this.startupError, super.key});

  /// Сақталған кіру болса, бірден жеке кабинет ашылады.
  final bool signedIn;

  /// Сақталған кіруді тексеру мүмкін болмады, мысалы сервер қолжетімсіз.
  final Object? startupError;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: rootNavigatorKey,
      title: AppStrings.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      // Күнтізбе, уақыт таңдау және жүйелік батырмалар да қазақша болуы үшін.
      locale: const Locale('kk'),
      supportedLocales: const [Locale('kk')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      initialRoute: startupError != null
          ? AppRoutes.reconnect
          : signedIn
          ? AppRoutes.shell
          : AppRoutes.welcome,
      // Әдепкіде Flutter '/home' жолын бөліп, астына сәлемдесу экранын қояды:
      // «Артқа» кірген пайдаланушыны сол экранға шығарар еді.
      onGenerateInitialRoutes: (name) => [
        AppRoutes.onGenerateRoute(
          RouteSettings(name: name, arguments: startupError),
        ),
      ],
      onGenerateRoute: AppRoutes.onGenerateRoute,
    );
  }
}
