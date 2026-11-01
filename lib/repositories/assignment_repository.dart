import 'dart:async';

import '../core/network/api_client.dart';
import '../models/app_user.dart';
import '../models/assignment.dart';
import '../services/auth_session.dart';
import '../services/data_events.dart';
import 'api_helpers.dart';

class AssignmentRepository {
  AssignmentRepository({ApiClient? client})
    : _client = client ?? ApiClient.instance;

  final ApiClient _client;

  Future<List<Assignment>> _list([Map<String, String>? query]) async =>
      (await _client.getAllPages(
        '/assignments',
        query: query,
      )).map(assignmentFromApi).toList();

  Future<List<Assignment>> getForStudent(String studentId) => _list(
    AuthSession.current?.role == UserRole.student
        ? null
        : {'studentId': studentId},
  );

  Future<List<Assignment>> getForTeacher(
    String teacherId, {
    String? studentId,
  }) => _list(studentId == null ? null : {'studentId': studentId});

  Future<List<Assignment>> getAll() => _list();

  Future<List<Assignment>> getVisibleTo(AppUser user) => switch (user.role) {
    UserRole.admin => getAll(),
    UserRole.teacher => getForTeacher(user.teacherId ?? user.id),
    UserRole.student => getForStudent(user.studentId ?? user.id),
  };

  /// Бір тапсырманы бірнеше оқушы алады, сондықтан жұмыс екі идентификатормен анықталады.
  Future<Assignment?> getByIdFor(
    AppUser user,
    String id, {
    String? studentId,
  }) async {
    final student = user.studentId ?? studentId;
    if (student == null) return null;
    return orNullIfMissing(
      () async => assignmentFromApi(
        await _client.get('/assignments/$id/students/$student') as Json,
      ),
    );
  }

  Future<void> createForStudents({
    required Assignment template,
    required Iterable<String> studentIds,
  }) async {
    await _client.post(
      '/assignments',
      body: {
        'subjectId': await subjectIdByName(_client, template.subject),
        'title': template.title,
        'description': template.description,
        'dueDate': apiDate(template.dueDate),
        'studentIds': studentIds.toList(),
      },
    );
    DataEvents.changed();
  }

  Future<void> submitAnswer({
    required String assignmentId,
    required String studentId,
    required String answer,
  }) async {
    await _client.post(
      '/assignments/$assignmentId/submissions',
      body: {'answer': answer.trim()},
    );
    DataEvents.changed();
  }

  Future<void> review({
    required String assignmentId,
    required String teacherId,
    String? studentId,
    int? grade,
    String? comment,
  }) async {
    await _client.post(
      '/assignments/$assignmentId/students/$studentId/review',
      body: {
        'action': grade == null ? 'RETURN' : 'GRADE',
        'grade': ?grade,
        'comment': comment,
      },
    );
    DataEvents.changed();
  }
}
