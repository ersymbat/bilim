import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:home_learn/core/config/app_config.dart';
import 'package:home_learn/core/network/api_client.dart';
import 'package:home_learn/core/network/api_exception.dart';
import 'package:home_learn/core/network/token_store.dart';

import 'live_support.dart';

/// Настоящий сервер и несколько «устройств»: у каждого свой клиент и свои токены.
/// Запуск: flutter test test/live --concurrency=1 --dart-define=API_BASE_URL=http://localhost:8080
class _Device {
  _Device() : store = _Memory() {
    client = _client();
  }

  final _Memory store;
  late ApiClient client;
  int expired = 0;

  ApiClient _client() =>
      ApiClient(baseUrl: AppConfig.apiBaseUrl, tokens: store)
        ..onSessionExpired = () => expired++;

  Future<Map<String, dynamic>> signIn(String phone, String password) async {
    final data = await client.postPublic(
      '/auth/login',
      body: {'phone': phone, 'password': password},
    ) as Map<String, dynamic>;
    await client.saveTokens(ApiClient.tokensFrom(data));
    return data['user'] as Map<String, dynamic>;
  }

  /// Срок токена истёк: новый клиент читает из памяти только негодный access.
  Future<void> expireAccessToken() async {
    await store.write(
      AuthTokens(
        accessToken: 'expired',
        refreshToken: store.tokens!.refreshToken,
      ),
    );
    client = _client();
  }
}

class _Memory implements TokenStore {
  AuthTokens? tokens;
  @override
  Future<AuthTokens?> read() async => tokens;
  @override
  Future<void> write(AuthTokens value) async => tokens = value;
  @override
  Future<void> clear() async => tokens = null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final skip = liveSkip;
  final stamp = DateTime.now().millisecondsSinceEpoch;
  final digits = '$stamp'.substring('$stamp'.length - 8);
  var counter = 0;

  late _Device admin;
  late String subjectId;
  late String classId;

  String nextPhone() => '78${++counter}$digits';

  Future<(String, String, String)> newStudent(String name) async {
    final phone = nextPhone();
    final data = await admin.client.post(
      '/admin/students',
      body: {
        'fullName': name,
        'phone': phone,
        'school': '№25',
        'classId': classId,
      },
    ) as Map<String, dynamic>;
    return (data['id'] as String, phone, data['temporaryPassword'] as String);
  }

  Future<(String, String, String)> newTeacher(String name) async {
    final phone = nextPhone();
    final data = await admin.client.post(
      '/admin/teachers',
      body: {
        'fullName': name,
        'phone': phone,
        'subjectIds': [subjectId],
        'classIds': [classId],
      },
    ) as Map<String, dynamic>;
    return (data['id'] as String, phone, data['temporaryPassword'] as String);
  }

  setUpAll(() async {
    HttpOverrides.global = null;
    if (skip != null) return;
    admin = _Device();
    await admin.signIn('77000000001', 'Admin123!');
    final subject = await admin.client.post(
      '/admin/subjects',
      body: {'name': 'Көп $stamp'},
    ) as Map<String, dynamic>;
    subjectId = subject['id'] as String;
    final schoolClass = await admin.client.post(
      '/admin/classes',
      body: {'name': 'Көп $stamp'},
    ) as Map<String, dynamic>;
    classId = schoolClass['id'] as String;
  });

  setUp(() => HttpOverrides.global = null);

  test(
    'учитель и ученик работают одновременно на разных устройствах',
    () async {
      final (studentId, studentPhone, studentPassword) = await newStudent(
        'Оқушы',
      );
      final (teacherId, teacherPhone, teacherPassword) = await newTeacher(
        'Мұғалім',
      );
      final (otherId, otherPhone, otherPassword) = await newStudent('Сыныптас');
      final teacher = _Device();
      final student = _Device();
      final other = _Device();
      await Future.wait([
        teacher.signIn(teacherPhone, teacherPassword),
        student.signIn(studentPhone, studentPassword),
        other.signIn(otherPhone, otherPassword),
      ]);

      Future<bool> notified(_Device device, String relatedId) async {
        final items = await device.client.getAllPages('/notifications');
        return items.any((item) => item['relatedId'] == relatedId);
      }

      final issued = await teacher.client.post(
        '/assignments',
        body: {
          'subjectId': subjectId,
          'title': 'Теңдеу',
          'description': '№ 5',
          'dueDate': DateTime.now()
              .add(const Duration(days: 30))
              .toIso8601String()
              .substring(0, 10),
          'studentIds': [studentId],
        },
      ) as List<dynamic>;
      final assignmentId = (issued.single as Map)['assignmentId'] as String;

      // Ученик видит задание и уведомление без повторного входа, сосед их не видит.
      expect(await notified(student, assignmentId), isTrue);
      expect(await notified(other, assignmentId), isFalse);
      final work = '/assignments/$assignmentId/students/$studentId';
      expect(((await student.client.get(work)) as Map)['status'], 'NEW');
      await expectLater(
        other.client.get(work),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 404)),
      );
      await expectLater(
        other.client.get('/assignments/$assignmentId/students/$otherId'),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 404)),
      );

      await student.client.post(
        '/assignments/$assignmentId/submissions',
        body: {'answer': 'x = 5'},
      );
      final submitted = await teacher.client.get(work) as Map;
      expect(submitted['status'], 'SUBMITTED');
      expect(submitted['studentAnswer'], 'x = 5');

      await teacher.client.post(
        '$work/review',
        body: {'action': 'GRADE', 'grade': 90, 'comment': 'Жақсы'},
      );
      expect(((await student.client.get(work)) as Map)['grade'], 90);

      // Переписка в обе стороны, одновременно.
      await Future.wait([
        student.client.post(
          '/messages',
          body: {'recipientId': teacherId, 'body': 'Сұрақ'},
        ),
        teacher.client.post(
          '/messages',
          body: {'recipientId': studentId, 'body': 'Жауап'},
        ),
      ]);
      final bodies = [
        for (final item in await student.client.getAllPages('/messages'))
          item['body'],
      ];
      expect(bodies, containsAll(['Сұрақ', 'Жауап']));
      expect(await other.client.getAllPages('/messages'), isEmpty);
    },
    skip: skip,
  );

  test('один аккаунт на двух устройствах: токены и выход не мешают', () async {
    final (_, phone, password) = await newStudent('Екі құрылғы');
    final first = _Device();
    final second = _Device();
    await first.signIn(phone, password);
    await second.signIn(phone, password);
    expect(
      first.store.tokens!.refreshToken,
      isNot(second.store.tokens!.refreshToken),
    );

    // Оба устройства одновременно обновляют токены, по своей цепочке.
    await first.expireAccessToken();
    await second.expireAccessToken();
    final results = await Future.wait([
      first.client.get('/me'),
      second.client.get('/me'),
    ]);
    expect((results[0] as Map)['id'], (results[1] as Map)['id']);
    expect(first.expired + second.expired, 0);

    await first.client.logout();
    expect(await first.client.hasSession, isFalse);
    expect(
      ((await second.client.get('/me')) as Map)['fullName'],
      'Екі құрылғы',
    );
    await second.expireAccessToken();
    expect(
      ((await second.client.get('/me')) as Map)['fullName'],
      'Екі құрылғы',
    );
    expect(second.expired, 0, reason: 'выход на первом не закрыл второе');
  }, skip: skip);

  test(
    '20 параллельных запросов с истёкшим токеном не закрывают сессию',
    () async {
      final (_, phone, password) = await newStudent('Қатар сұраулар');
      final device = _Device();
      await device.signIn(phone, password);
      await device.expireAccessToken();

      final results = await Future.wait([
        for (var i = 0; i < 20; i++) device.client.get('/me'),
      ]);

      expect(results, hasLength(20));
      expect(device.expired, 0);
      expect(await device.client.hasSession, isTrue);
      // Цепочка цела: следующий токен тоже обновляется.
      await device.expireAccessToken();
      await device.client.get('/me');
      expect(device.expired, 0);
    },
    skip: skip,
  );

  test('смена пароля на одном устройстве закрывает другое', () async {
    final (_, phone, password) = await newStudent('Құпия сөз');
    final first = _Device();
    final second = _Device();
    await first.signIn(phone, password);
    await second.signIn(phone, password);

    await first.client.post(
      '/auth/change-password',
      body: {'currentPassword': password, 'newPassword': 'NewPass123!'},
    );

    await second.expireAccessToken();
    await expectLater(second.client.get('/me'), throwsA(isA<ApiException>()));
    expect(second.expired, 1, reason: 'второе устройство просит войти заново');
    expect(await second.client.hasSession, isFalse);
    await second.signIn(phone, 'NewPass123!');
    expect(((await second.client.get('/me')) as Map)['phone'], phone);
  }, skip: skip);

  test('сброс пароля и удаление отключают пользователя в работе', () async {
    final (studentId, phone, password) = await newStudent('Жойылады');
    final device = _Device();
    await device.signIn(phone, password);

    await admin.client.post('/admin/users/$studentId/reset-password');
    await device.expireAccessToken();
    await expectLater(device.client.get('/me'), throwsA(isA<ApiException>()));
    expect(device.expired, 1);

    final (otherId, otherPhone, otherPassword) = await newStudent('Жойылады 2');
    final other = _Device();
    await other.signIn(otherPhone, otherPassword);
    await admin.client.delete('/admin/students/$otherId');

    // Несколько запросов сразу: окно входа открывается один раз.
    final outcomes = await Future.wait([
      for (var i = 0; i < 5; i++)
        other.client
            .get('/me')
            .then<Object?>((_) => null, onError: (Object e) => e),
    ]);
    expect(outcomes.whereType<ApiException>(), hasLength(5));
    expect(other.expired, 1);
    expect(await other.client.hasSession, isFalse);
  }, skip: skip);

  test('нельзя сделать себя администратором или учителем', () async {
    final (_, phone, password) = await newStudent('Рөл');
    final device = _Device();
    final user = await device.signIn(phone, password);
    expect(user['role'], 'STUDENT');

    await expectLater(
      device.client.patch('/me', body: {'role': 'ADMIN'}),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 400)),
    );
    await expectLater(
      device.client.post(
        '/admin/admins',
        body: {'fullName': 'Х', 'phone': '77'},
      ),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 403)),
    );
    await expectLater(
      device.client.postPublic(
        '/auth/login',
        body: {'phone': phone, 'password': password, 'role': 'ADMIN'},
      ),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 400)),
    );
    expect(((await device.client.get('/me')) as Map)['role'], 'STUDENT');
  }, skip: skip);
}
