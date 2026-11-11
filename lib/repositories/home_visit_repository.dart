import 'dart:async';

import '../core/network/api_client.dart';
import '../models/app_user.dart';
import '../models/home_visit.dart';
import '../models/student.dart';
import '../models/teacher.dart';
import '../services/auth_session.dart';
import '../services/data_events.dart';
import 'api_helpers.dart';

class HomeVisitRepository {
  HomeVisitRepository({ApiClient? client})
    : _client = client ?? ApiClient.instance;

  final ApiClient _client;

  Future<String> create({
    required Student student,
    required Teacher teacher,
    required DateTime date,
    required String startTime,
    required String endTime,
    required String address,
    double? latitude,
    double? longitude,
    String subject = 'Үйден оқыту',
  }) async {
    final data = await _client.post(
      '/home-visits',
      body: {
        'studentId': student.id,
        'teacherId': teacher.id,
        'subjectId': await subjectIdByName(_client, subject),
        'date': apiDate(date),
        'startTime': startTime,
        'endTime': endTime,
        'address': address.trim(),
        'latitude': ?latitude,
        'longitude': ?longitude,
      },
    ) as Json;
    DataEvents.changed();
    return data['id'] as String;
  }

  /// Оқушы мен мұғалімге сервер тек өз журналын береді, бөтенді сұрау `403`.
  Future<List<HomeVisit>> getVisits({
    String? teacherId,
    String? studentId,
    DateTime? date,
    HomeVisitStatus? status,
    String? sort,
  }) async {
    final isAdmin = AuthSession.current?.role == UserRole.admin;
    final visits = await _client.getAllPages(
      '/home-visits',
      query: {
        if (isAdmin) 'teacherId': ?teacherId,
        if (isAdmin) 'studentId': ?studentId,
        if (date != null) 'date': apiDate(date),
        if (status != null) 'status': visitStatusToApi(status),
        'sort': ?sort,
      },
    );
    return visits.map(visitFromApi).toList();
  }

  Future<HomeVisit?> getByLessonId(String lessonId) async {
    final visits = await _client.getAllPages(
      '/home-visits',
      query: {'lessonId': lessonId},
    );
    return visits.isEmpty ? null : visitFromApi(visits.first);
  }

  Future<void> _act(String id, String action, [Object? body]) async {
    await _client.post('/home-visits/$id/$action', body: body);
    DataEvents.changed();
  }

  Future<void> startJourney(String id) => _act(id, 'start');

  /// Қашықтықты сервер есептейді: құрылғы тек координатасын жібереді.
  Future<void> markArrived(
    String id, {
    required String verification,
    double? distanceM,
    double? latitude,
    double? longitude,
  }) => _act(id, 'arrive', {
    'verification': verification.toUpperCase(),
    'latitude': ?latitude,
    'longitude': ?longitude,
  });

  Future<void> complete(String id, {String? comment}) =>
      _act(id, 'complete', {'comment': comment});

  Future<void> updateComment(String id, String comment) async {
    await _client.patch('/home-visits/$id/comment', body: {'comment': comment});
    DataEvents.changed();
  }

  Future<void> markNotHeld(String id, String reason) =>
      _act(id, 'not-held', {'reason': reason});

  Future<void> cancel(String id, String reason) =>
      _act(id, 'cancel', {'reason': reason});
}
