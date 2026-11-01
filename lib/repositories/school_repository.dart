import 'dart:async';

import '../core/network/api_client.dart';
import '../models/app_user.dart';
import '../models/school_structure.dart';
import '../services/auth_session.dart';
import '../services/data_events.dart';
import 'api_helpers.dart';

class SchoolRepository {
  SchoolRepository({ApiClient? client})
    : _client = client ?? ApiClient.instance;

  final ApiClient _client;

  Future<List<SchoolClass>> getClasses() async => [
    for (final json in (await _client.get('/admin/classes') as List<dynamic>))
      classFromApi(json as Json),
  ];

  /// Мұғалім тек өзін, әкімші кез келген мұғалімді көреді.
  Future<Json> _teacher(String teacherId) async => await _client.get(
    AuthSession.current?.role == UserRole.teacher
        ? '/me'
        : '/admin/teachers/$teacherId',
  ) as Json;

  Future<List<SchoolClass>> getClassesForTeacher(String teacherId) async {
    final me = await _teacher(teacherId);
    final classes = (me['classes'] as List<dynamic>?)?.cast<Json>() ?? const [];
    return classes.map(classFromApi).toList();
  }

  Future<String> saveClass({
    String? id,
    required String name,
    String? curatorAccountId,
  }) async {
    final body = {'name': name.trim(), 'curatorUserId': ?curatorAccountId};
    final data =
        await (id == null
                ? _client.post('/admin/classes', body: body)
                : _client.patch('/admin/classes/$id', body: body))
            as Json;
    DataEvents.changed();
    return data['id'] as String;
  }

  Future<void> deleteClass(String id) async {
    await _client.delete('/admin/classes/$id');
    DataEvents.changed();
  }

  Future<List<Subject>> getSubjects() => subjectsForCurrentUser(_client);

  Future<List<Subject>> getSubjectsForTeacher(String teacherId) async {
    final me = await _teacher(teacherId);
    return (me['subjects'] as List<dynamic>)
        .cast<Json>()
        .map(subjectFromApi)
        .toList();
  }

  Future<String> saveSubject({String? id, required String name}) async {
    final body = {'name': name.trim()};
    final data =
        await (id == null
                ? _client.post('/admin/subjects', body: body)
                : _client.patch('/admin/subjects/$id', body: body))
            as Json;
    DataEvents.changed();
    return data['id'] as String;
  }

  Future<void> deleteSubject(String id) async {
    await _client.delete('/admin/subjects/$id');
    DataEvents.changed();
  }

  Future<TeacherAssignments> getTeacherAssignments(String teacherId) async {
    final data = await _client.get('/admin/teachers/$teacherId') as Json;
    Set<String> ids(Object? list) =>
        (list as List<dynamic>? ?? const []).cast<String>().toSet();
    return TeacherAssignments(
      subjectIds: (data['subjects'] as List<dynamic>)
          .map((item) => (item as Json)['id'] as String)
          .toSet(),
      classIds: ids(data['classIds']),
      studentIds: ids(data['studentIds']),
    );
  }

  Future<Set<String>> getDirectTeacherIds(String studentId) async {
    final data = await _client.get('/admin/students/$studentId') as Json;
    return (data['directTeacherIds'] as List<dynamic>? ?? const [])
        .cast<String>()
        .toSet();
  }

  Future<List<StudentSubject>> getSubjectsForStudent(String studentId) async =>
      [
        for (final json in (await _client.get('/me/subjects') as List<dynamic>))
          StudentSubject(
            subject: (json as Json)['subject'] as String,
            teacherId: json['teacherId'] as String,
            teacherName: json['teacherName'] as String,
          ),
      ];
}
