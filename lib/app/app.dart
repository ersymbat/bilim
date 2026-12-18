import 'package:flutter/material.dart';

import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import '../core/constants/app_strings.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/theme_store.dart';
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

class HomeLearnApp extends StatefulWidget {
  const HomeLearnApp({this.signedIn = false, this.startupError, super.key});

  /// Сақталған кіру болса, бірден жеке кабинет ашылады.
  final bool signedIn;

  /// Сақталған кіруді тексеру мүмкін болмады, мысалы сервер қолжетімсіз.
  final Object? startupError;

  @override
  State<HomeLearnApp> createState() => _HomeLearnAppState();
}

class _HomeLearnAppState extends State<HomeLearnApp> {
  StreamSubscription<Uri>? _linkSubscription;

  @override
  void initState() {
    super.initState();
    _linkSubscription = AppLinks().uriLinkStream.listen(_handleDeepLink);
  }

  void _handleDeepLink(Uri uri) {
    if (uri.scheme != 'narxoz' || uri.host != 'store') return;
    final segments = uri.pathSegments;
    if (segments.length < 2 || segments.first != 'product') return;
    final id = segments[1];
    rootNavigatorKey.currentState?.pushNamed(AppRoutes.shell, arguments: 0);
    if (rootNavigatorKey.currentContext != null) {
      showMessage(rootNavigatorKey.currentContext!, 'Тауар ашылды: $id');
    }
  }

  @override
  void dispose() {
    _linkSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeStore = context.watch<ThemeStore>();
    return MaterialApp(
      navigatorKey: rootNavigatorKey,
      title: AppStrings.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeStore.mode,
      // Күнтізбе, уақыт таңдау және жүйелік батырмалар да қазақша болуы үшін.
      locale: const Locale('kk'),
      supportedLocales: const [Locale('kk')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      initialRoute: widget.startupError != null
          ? AppRoutes.reconnect
          : widget.signedIn
          ? AppRoutes.shell
          : AppRoutes.welcome,
      // Әдепкіде Flutter '/home' жолын бөліп, астына сәлемдесу экранын қояды:
      // «Артқа» кірген пайдаланушыны сол экранға шығарар еді.
      onGenerateInitialRoutes: (name) => [
        AppRoutes.onGenerateRoute(
          RouteSettings(name: name, arguments: widget.startupError),
        ),
      ],
      onGenerateRoute: AppRoutes.onGenerateRoute,
    );
  }
}
