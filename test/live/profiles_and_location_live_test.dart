import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:home_learn/core/config/app_config.dart';
import 'package:home_learn/core/network/api_client.dart';
import 'package:home_learn/core/network/api_exception.dart';
import 'package:home_learn/core/network/token_store.dart';
import 'package:home_learn/models/app_user.dart';
import 'package:home_learn/models/teacher_location.dart';
import 'package:home_learn/repositories/account_repository.dart';
import 'package:home_learn/repositories/teacher_location_repository.dart';
import 'package:home_learn/services/auth_service.dart';
import 'package:home_learn/services/teacher_location_feed.dart';

import 'live_support.dart';

class _Memory implements TokenStore {
  AuthTokens? tokens;
  @override
  Future<AuthTokens?> read() async => tokens;
  @override
  Future<void> write(AuthTokens value) async => tokens = value;
  @override
  Future<void> clear() async => tokens = null;
}

ApiClient _client() =>
    ApiClient(baseUrl: AppConfig.apiBaseUrl, tokens: _Memory());

/// Бір нөмірде екі профиль және мұғалім геолокациясы, нақты сервермен.
/// Запуск: flutter test test/live --concurrency=1 --dart-define=API_BASE_URL=http://localhost:8080
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final skip = liveSkip;
  final stamp = DateTime.now().millisecondsSinceEpoch;
  final digits = '$stamp'.substring('$stamp'.length - 8);

  test(
    'бір нөмір: таңдау, ауысу, құқықтар бөлек; геолокация WebSocket арқылы келеді',
    () async {
      HttpOverrides.global = null;
      final admin = _client();
      await AuthService(client: admin).login(
        phone: '77000000001',
        password: 'Admin123!',
        role: UserRole.admin,
      );

      // Екінші әкімші, содан кейін оның нөміріне мұғалім профилі.
      final phone = '7705$digits';
      final password = await AccountRepository(client: admin)
          .addAdmin(fullName: 'Екі Профиль', phone: phone);
      expect(password, isNotNull);
      await expectLater(
        admin.post(
          '/admin/teachers',
          body: {'fullName': 'Екі Профиль', 'phone': phone},
        ),
        throwsA(
          isA<ApiException>().having(
            (e) => e.code,
            'code',
            'PHONE_HAS_ACCOUNT',
          ),
        ),
      );
      final teacher = await admin.post(
        '/admin/teachers',
        body: {
          'fullName': 'Екі Профиль',
          'phone': phone,
          'linkExistingAccount': true,
        },
      ) as Map<String, dynamic>;
      expect(teacher['temporaryPassword'], isNull);

      // Кіру: профиль таңдау керек.
      final person = _client();
      final auth = AuthService(client: person);
      final login = await auth.login(phone: phone, password: password!);
      expect(login.needsProfileSelection, isTrue);
      expect(login.profiles.map((p) => p.role).toSet(), {
        UserRole.admin,
        UserRole.teacher,
      });
      final asTeacher = await auth.selectProfile(
        selectionToken: login.selectionToken!,
        profileId: teacher['id'] as String,
      );
      expect(asTeacher.role, UserRole.teacher);
      // Мұғалім профилі әкімші құқығын алмайды.
      await expectLater(
        person.get('/admin/teachers'),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 403)),
      );

      // Әкімшінің картасы тікелей эфирде.
      final feed = TeacherLocationFeed(
        repository: TeacherLocationRepository(client: admin),
      );
      await feed.start();
      final live = Completer<void>();
      void onChange() {
        if (feed.state == FeedState.live && !live.isCompleted) live.complete();
      }

      feed.addListener(onChange);
      await live.future.timeout(const Duration(seconds: 20));

      // Мұғалім жұмыс күнін бастап, координат жібереді.
      final tracking = TeacherLocationRepository(client: person);
      await tracking.start();
      final arrived = Completer<TeacherLocation>();
      feed.addListener(() {
        final item = feed.byId(asTeacher.id);
        if (item?.latitude != null && !arrived.isCompleted) {
          arrived.complete(item);
        }
      });
      await tracking.send(
        latitude: 43.2389,
        longitude: 76.8897,
        accuracyMeters: 8,
        recordedAt: DateTime.now(),
      );
      final seen = await arrived.future.timeout(const Duration(seconds: 10));
      expect(seen.statusAt(DateTime.now()), TrackingStatus.online);

      // Оқушы немесе мұғалім басқалардың орнын көрмейді.
      await expectLater(
        person.get('/admin/teacher-locations'),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 403)),
      );

      // Жұмыс күнін аяқтау: картада «өшірулі».
      final disabled = Completer<void>();
      feed.addListener(() {
        if (feed.byId(asTeacher.id)?.trackingEnabled == false &&
            !disabled.isCompleted) {
          disabled.complete();
        }
      });
      await tracking.stop();
      await disabled.future.timeout(const Duration(seconds: 10));
      expect(
        feed.byId(asTeacher.id)!.statusAt(DateTime.now()),
        TrackingStatus.disabled,
      );

      final history = await TeacherLocationRepository(client: admin)
          .history(asTeacher.id, DateTime.now());
      expect(history.allPoints, hasLength(1));
      feed.dispose();

      // Профиль ауыстыру: енді әкімші құқығы бар.
      final asAdmin = await auth.switchProfile(
        login.profiles.firstWhere((p) => p.role == UserRole.admin).id,
      );
      expect(asAdmin.role, UserRole.admin);
      expect(await person.get('/admin/teachers'), isNotNull);
    },
    skip: skip,
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
