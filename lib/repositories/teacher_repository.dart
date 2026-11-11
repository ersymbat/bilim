import 'dart:async';

import '../core/network/api_client.dart';
import '../models/app_user.dart';
import '../models/school_structure.dart';
import '../models/teacher.dart';
import '../services/auth_session.dart';
import '../services/data_events.dart';
import 'api_helpers.dart';

class TeacherRepository {
  TeacherRepository({ApiClient? client})
    : _client = client ?? ApiClient.instance;

  final ApiClient _client;

  /// Сүзгі мен сұрыптауды сервер орындайды.
  Future<List<Teacher>> getAll({String? subjectId, String? sort}) async =>
      (await _client.getAllPages(
        '/admin/teachers',
        query: {'subjectId': ?subjectId, 'sort': ?sort},
      )).map(teacherFromApi).toList();

  Future<Teacher?> getById(String id) => orNullIfMissing(() async {
    final path = switch (AuthSession.current?.role) {
      UserRole.teacher => '/me',
      UserRole.student => '/me/teachers/$id',
      _ => '/admin/teachers/$id',
    };
    return teacherFromApi(await _client.get(path) as Json);
  });

  Future<List<Teacher>> getForStudent(String studentId) async => [
    for (final json in (await _client.get('/me/teachers') as List<dynamic>))
      teacherFromApi(json as Json),
  ];

  Future<String?> saveWithAccount({
    required Teacher teacher,
    required String phone,
    required TeacherAssignments assignments,
    bool linkExistingAccount = false,
  }) async {
    final body = {
      'fullName': teacher.fullName,
      'phone': phone,
      'email': teacher.email ?? '',
      'position': teacher.position,
      'workingHours': teacher.workingHours,
      'consultationHours': teacher.consultationHours,
      'subjectIds': assignments.subjectIds.toList(),
      'classIds': assignments.classIds.toList(),
      'studentIds': assignments.studentIds.toList(),
      if (linkExistingAccount) 'linkExistingAccount': true,
    };
    final data =
        await (teacher.id.isNotEmpty
                ? _client.patch('/admin/teachers/${teacher.id}', body: body)
                : _client.post('/admin/teachers', body: body))
            as Json;
    DataEvents.changed();
    return data['temporaryPassword'] as String?;
  }

  /// Мұрағат: жойылған мұғалімдер.
  Future<List<Teacher>> getArchived({String? subjectId, String? sort}) async =>
      (await _client.getAllPages(
        '/admin/teachers',
        query: {'archived': 'true', 'subjectId': ?subjectId, 'sort': ?sort},
      )).map(teacherFromApi).toList();

  Future<void> restore(String id) async {
    await _client.post('/admin/teachers/$id/restore');
    DataEvents.changed();
  }

  Future<int> delete(String id) async {
    await _client.delete('/admin/teachers/$id');
    DataEvents.changed();
    return 1;
  }
}
