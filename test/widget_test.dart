import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:home_learn/app/app.dart';
import 'package:home_learn/features/auth/login_screen.dart';

void main() {
  testWidgets('restored session opens one route with no welcome underneath', (
    tester,
  ) async {
    await tester.pumpWidget(const HomeLearnApp(signedIn: true));
    await tester.pump();
    // Сессия жоқ кезде кабинет қорғалған, ал асты бос: «Артқа» ештеңеге апармайды.
    expect(find.text('Алдымен жүйеге кіріңіз'), findsOneWidget);
    expect(
      tester.state<NavigatorState>(find.byType(Navigator).first).canPop(),
      isFalse,
    );
  });

  testWidgets('login offers three roles and validates empty phone', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('kk'),
        supportedLocales: const [Locale('kk')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const LoginScreen(),
      ),
    );
    expect(find.text('Әкімші'), findsOneWidget);
    expect(find.text('Мұғалім'), findsOneWidget);
    expect(find.text('Оқушы'), findsOneWidget);
    expect(find.text('Ата-ана'), findsNothing);

    await tester.tap(find.widgetWithText(ElevatedButton, 'Кіру'));
    await tester.pump();
    expect(find.text('Телефон нөмірін толтыру қажет'), findsOneWidget);
  });
}
