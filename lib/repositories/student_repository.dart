import 'dart:async';

import '../core/network/api_client.dart';
import '../models/app_user.dart';
import '../models/student.dart';
import '../services/auth_session.dart';
import '../services/data_events.dart';
import 'api_helpers.dart';

class StudentRepository {
  StudentRepository({ApiClient? client})
    : _client = client ?? ApiClient.instance;

  final ApiClient _client;

  /// Сүзгі мен сұрыптауды сервер орындайды.
  Future<List<Student>> getAll({String? classId, String? sort}) async =>
      (await _client.getAllPages(
        '/admin/students',
        query: {'classId': ?classId, 'sort': ?sort},
      )).map(studentFromApi).toList();

  Future<List<Student>> getForTeacher(
    String teacherId, {
    String? classId,
    String? sort,
  }) async => (await _client.getAllPages(
    '/teacher/students',
    query: {'classId': ?classId, 'sort': ?sort},
  )).map(studentFromApi).toList();

  Future<List<Student>> getForClass(String classId) async =>
      (await _client.getAllPages(
        '/admin/students',
        query: {'classId': classId},
      )).map(studentFromApi).toList();

  /// Карточканы әр рөл өз сұрауымен алады: бөтен оқушы сервер жағында жабық.
  Future<Student?> getById(String id) => orNullIfMissing(() async {
    final path = switch (AuthSession.current?.role) {
      UserRole.student => '/me',
      UserRole.teacher => '/teacher/students/$id',
      _ => '/admin/students/$id',
    };
    return studentFromApi(await _client.get(path) as Json);
  });

  Future<Student?> getByIdForTeacher({
    required String studentId,
    required String teacherId,
  }) => orNullIfMissing(
    () async => studentFromApi(
      await _client.get('/teacher/students/$studentId') as Json,
    ),
  );

  /// Оқушы, аккаунт және тағайындаулар бір сұраумен, бір транзакцияда жазылады.
  Future<String?> saveWithAccount({
    required Student student,
    required String phone,
    required Set<String> directTeacherIds,
    bool linkExistingAccount = false,
  }) async {
    final body = {
      'fullName': student.fullName,
      'phone': phone,
      'school': student.school,
      'classId': student.classId,
      'homeAddress': student.homeAddress,
      'latitude': student.latitude,
      'longitude': student.longitude,
      'healthStatus': student.healthStatus,
      'attendancePercentage': student.attendancePercentage,
      'academicPerformance': student.academicPerformance,
      'directTeacherIds': directTeacherIds.toList(),
      if (linkExistingAccount) 'linkExistingAccount': true,
    };
    final isExisting = student.id.isNotEmpty;
    final data =
        await (isExisting
                ? _client.patch('/admin/students/${student.id}', body: body)
                : _client.post('/admin/students', body: body))
            as Json;
    DataEvents.changed();
    return data['temporaryPassword'] as String?;
  }

  Future<int> delete(String id) async {
    await _client.delete('/admin/students/$id');
    DataEvents.changed();
    return 1;
  }
}
