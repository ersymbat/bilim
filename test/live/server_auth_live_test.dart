import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'package:home_learn/app/app.dart';
import 'package:home_learn/core/config/app_config.dart';
import 'package:home_learn/core/network/api_client.dart';
import 'package:home_learn/core/network/api_exception.dart';
import 'package:home_learn/core/network/token_store.dart';
import 'package:home_learn/models/app_user.dart';
import 'package:home_learn/services/auth_session.dart';
import 'package:home_learn/services/auth_service.dart';
import 'package:home_learn/shared/widgets/app_button.dart';

import 'live_support.dart';

/// Настоящий экран входа и настоящий сервер. Защищённая память здесь подменена:
/// её плагин работает только на устройстве.
/// Запуск: flutter test test/live --concurrency=1 --dart-define=API_BASE_URL=http://localhost:8080
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final skip = liveSkip;

  const phone = '77000000001';
  const password = 'Admin123!';

  setUpAll(() async {
    FlutterSecureStorage.setMockInitialValues({});
  });

  setUp(() async {
    // Тестовая среда по умолчанию запрещает настоящие запросы.
    HttpOverrides.global = null;
    await ApiClient.instance.clearSession();
    AuthSession.clear();
  });

  ApiClient freshClient() =>
      ApiClient(baseUrl: AppConfig.apiBaseUrl, tokens: SecureTokenStore());

  testWidgets('экран входа: ошибки сервера и вход администратора', (
    tester,
  ) async {
    Future<void> settleAfterTap() async {
      final button = find.byType(AppButton);
      await tester.ensureVisible(button);
      await tester.tap(button);
      // Первый вход на только что запущенном сервере может идти несколько секунд.
      await tester.pump();
      for (var i = 0; i < 300; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();
        final loading = find.byType(CircularProgressIndicator).evaluate();
        if (i > 3 && loading.isEmpty) break;
      }
      await tester.pump(const Duration(seconds: 1));
    }

    await tester.pumpWidget(const HomeLearnApp());
    await tester.pumpAndSettle();
    expect(find.text('Әкімшіні тіркеу'), findsNothing);
    await tester.tap(find.text('Кіру'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Әкімші'));
    await tester.pump();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), phone);
    await tester.enterText(fields.at(1), 'wrong-password');
    await settleAfterTap();
    expect(find.text('Телефон нөмірі немесе құпия сөз қате.'), findsOneWidget);
    expect(AuthSession.current, isNull);

    await tester.tap(find.text('Мұғалім'));
    await tester.pump();
    await tester.enterText(fields.at(1), password);
    await settleAfterTap();
    expect(find.textContaining('«Әкімші» рөліне тиесілі'), findsOneWidget);
    expect(AuthSession.current, isNull);

    await tester.tap(find.text('Әкімші'));
    await tester.pump();
    await settleAfterTap();
    expect(AuthSession.current?.role, UserRole.admin);
    expect(find.byType(TextFormField), findsNothing);
    // Таймауты запросов идут в поддельном времени теста: даём им истечь.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 30));
  }, skip: skip != null);

  test(
    'сессия переживает перезапуск, токены обновляются и отзываются',
    () async {
      final login = await AuthService(client: freshClient())
          .login(phone: phone, password: password, role: UserRole.admin);
      expect(login.user?.role, UserRole.admin);
      final store = SecureTokenStore();
      final saved = (await store.read())!;

      // Перезапуск: новый клиент читает токены из защищённой памяти.
      final restored = await AuthService(client: freshClient())
          .restoreSession();
      expect(restored?.id, login.user?.id);
      expect(restored?.fullName, isNotEmpty);

      // Истёкший access-токен: клиент сам получает новую пару.
      await store.write(
        AuthTokens(accessToken: 'expired', refreshToken: saved.refreshToken),
      );
      final client = freshClient();
      final results = await Future.wait<dynamic>([
        client.get('/me'),
        client.get('/me/dashboard'),
        client.get('/news'),
      ]);
      expect((results.first as Map)['role'], 'ADMIN');
      final rotated = (await store.read())!;
      expect(rotated.refreshToken, isNot(saved.refreshToken));

      // Выход: новый токен больше не принимается сервером.
      await client.logout();
      expect(await store.read(), isNull);
      await expectLater(
        freshClient().postPublic(
          '/auth/refresh',
          body: {'refreshToken': rotated.refreshToken},
        ),
        throwsA(
          isA<ApiException>().having(
            (e) => e.code,
            'code',
            'INVALID_REFRESH_TOKEN',
          ),
        ),
      );
    },
    skip: skip,
  );

  test('сервер недоступен: понятная ошибка и вход сохраняется', () async {
    final store = SecureTokenStore();
    await store.write(const AuthTokens(accessToken: 'a', refreshToken: 'r'));
    final offline = ApiClient(
      baseUrl: 'http://127.0.0.1:9',
      tokens: store,
      timeout: const Duration(seconds: 5),
    );

    await expectLater(
      AuthService(client: offline).restoreSession(),
      throwsA(isA<NetworkException>()),
    );
    expect(await store.read(), isNotNull);
    await store.clear();
  }, skip: skip);
}
