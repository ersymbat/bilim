import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:home_learn/core/config/app_config.dart';
import 'package:home_learn/core/network/api_client.dart';
import 'package:home_learn/core/network/token_store.dart';
import 'package:home_learn/models/app_user.dart';
import 'package:home_learn/models/lesson.dart';
import 'package:home_learn/repositories/lesson_series_repository.dart';
import 'package:home_learn/repositories/schedule_repository.dart';
import 'package:home_learn/services/auth_service.dart';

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

/// Кезең кестесі репозиторий арқылы, нақты сервермен.
/// Запуск: flutter test test/live --concurrency=1 --dart-define=API_BASE_URL=http://localhost:8080
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final skip = liveSkip;
  final stamp = DateTime.now().millisecondsSinceEpoch;
  final digits = '$stamp'.substring('$stamp'.length - 8);

  test(
    'кесте құрылады, қиылыс ештеңе жасамайды, өзгерту мен жою болашаққа ғана',
    () async {
      HttpOverrides.global = null;
      final client = ApiClient(
        baseUrl: AppConfig.apiBaseUrl,
        tokens: _Memory(),
      );
      final login = await AuthService(client: client).login(
        phone: '77000000001',
        password: 'Admin123!',
        role: UserRole.admin,
      );
      expect(login.user, isNotNull);

      final subject = await client.post(
        '/admin/subjects',
        body: {'name': 'Кесте $stamp'},
      ) as Map;
      final schoolClass = await client.post(
        '/admin/classes',
        body: {'name': 'Кесте $stamp'},
      ) as Map;
      final student = await client.post(
        '/admin/students',
        body: {
          'fullName': 'Кесте Оқушы',
          'phone': '797$digits',
          'school': '№1',
          'classId': schoolClass['id'],
        },
      ) as Map;
      final teacher = await client.post(
        '/admin/teachers',
        body: {
          'fullName': 'Кесте Мұғалім',
          'phone': '798$digits',
          'subjectIds': [subject['id']],
        },
      ) as Map;
      final studentId = student['id'] as String;
      final teacherId = teacher['id'] as String;
      final subjectId = subject['id'] as String;

      // Болашақтағы дүйсенбіден басталатын екі апта.
      var monday = DateTime.now().add(const Duration(days: 60));
      monday = DateTime(
        monday.year,
        monday.month,
        monday.day - (monday.weekday - 1),
      );
      final end = monday.add(const Duration(days: 13));
      final series = LessonSeriesRepository(client: client);
      final schedule = ScheduleRepository(client: client);

      final preview = await series.preview(
        studentIds: [studentId],
        teacherId: teacherId,
        subjectId: subjectId,
        startDate: monday,
        endDate: end,
        weekdays: {1, 3},
        startTime: '15:00',
        durationMinutes: 45,
      );
      expect(preview.dates, hasLength(4));
      expect(preview.conflicts, isEmpty);

      final created = await series.create(
        studentIds: [studentId],
        teacherId: teacherId,
        subjectId: subjectId,
        startDate: monday,
        endDate: end,
        weekdays: {1, 3},
        startTime: '15:00',
        durationMinutes: 45,
        topic: 'Теңдеулер',
      );
      expect(created, 4);

      await expectLater(
        series.create(
          studentIds: [studentId],
          teacherId: teacherId,
          subjectId: subjectId,
          startDate: monday,
          endDate: end,
          weekdays: {1},
          startTime: '15:15',
          durationMinutes: 30,
        ),
        throwsA(
          isA<SeriesConflictException>().having(
            (e) => e.conflicts.length,
            'count',
            greaterThanOrEqualTo(2),
          ),
        ),
      );

      final mine = (await series.list(studentId: studentId)).single;
      expect(mine.weekdays, [1, 3]);
      expect(mine.totalLessons, 4);

      await series.update(
        mine.id,
        from: monday,
        startTime: '16:00',
        durationMinutes: 60,
      );
      final journal = await schedule.journal(studentId: studentId);
      expect(journal.items.map((lesson) => lesson.startTime).toSet(), {
        '16:00',
      });
      expect(
        journal.items.every((lesson) => lesson.seriesId == mine.id),
        isTrue,
      );
      expect(journal.items.first.status, LessonStatus.planned);

      await series.deleteFuture(mine.id, monday);
      expect((await schedule.journal(studentId: studentId)).items, isEmpty);
      expect(await series.list(studentId: studentId), isEmpty);

      await client.delete('/admin/students/$studentId');
      await client.delete('/admin/teachers/$teacherId');
    },
    skip: skip,
  );
}
