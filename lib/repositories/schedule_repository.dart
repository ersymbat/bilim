import 'dart:async';

import '../core/network/api_client.dart';
import '../models/lesson.dart';
import '../services/data_events.dart';
import 'api_helpers.dart';

class ScheduleRepository {
  ScheduleRepository({ApiClient? client})
    : _client = client ?? ApiClient.instance;

  final ApiClient _client;

  /// Сервер бір сұрауда 62 күннен артық бермейді. Болмаған сабақ кестеде
  /// көрсетілмейді: уақыт бос, ал оның тарихы сабақтар журналында.
  Future<List<Lesson>> _between(DateTime from, DateTime to) async {
    final lessons = (await _client.get(
      '/lessons',
      query: {'from': apiDate(from), 'to': apiDate(to)},
    ) as List<dynamic>).cast<Json>().map(lessonFromApi);
    return lessons.where((lesson) => lesson.status.occupiesTime).toList();
  }

  /// Кімнің сабақтары екенін токен анықтайды.
  Future<List<Lesson>> getLessons(DateTime date, {String? studentId}) =>
      _between(date, date);

  Future<List<Lesson>> getLessonsForTeacher(DateTime date, String teacherId) =>
      _between(date, date);

  Future<void> createLesson(Lesson lesson, {required String studentId}) async {
    final body = {
      'studentId': studentId,
      'teacherId': lesson.teacherId,
      'subjectId': await subjectIdByName(_client, lesson.subject),
      'date': apiDate(lesson.date),
      'startTime': lesson.startTime,
      'endTime': lesson.endTime,
      'topic': lesson.topic,
      'lessonFormat': lesson.lessonFormat,
      'comment': ?lesson.comment,
    };
    if (lesson.id.isNotEmpty) {
      await _client.patch('/lessons/${lesson.id}', body: body);
    } else {
      await _client.post('/lessons', body: body);
    }
    DataEvents.changed();
  }

  /// Сабақтар журналы. Рөл бойынша шектеуді сервер өзі қолданады.
  Future<({List<Lesson> items, int totalPages})> journal({
    DateTime? from,
    DateTime? to,
    String? studentId,
    String? classId,
    String? teacherId,
    String? subjectId,
    LessonStatus? status,
    bool newestFirst = false,
    int page = 0,
  }) async {
    final data = await _client.get(
      '/lessons/journal',
      query: {
        if (from != null) 'from': apiDate(from),
        if (to != null) 'to': apiDate(to),
        'studentId': ?studentId,
        'classId': ?classId,
        'teacherId': ?teacherId,
        'subjectId': ?subjectId,
        'status': ?status?.apiValue,
        'sort': newestFirst ? 'desc' : 'asc',
        'page': '$page',
        'size': '50',
      },
    ) as Json;
    return (
      items: (data['items'] as List<dynamic>)
          .cast<Json>()
          .map(lessonFromApi)
          .toList(),
      totalPages: (data['totalPages'] as num).toInt(),
    );
  }

  Future<void> changeStatus(
    String id,
    LessonStatus status, {
    String? comment,
  }) async {
    await _client.post(
      '/lessons/$id/status',
      body: {'status': status.apiValue, 'comment': ?comment},
    );
    DataEvents.changed();
  }

  Future<int> delete(String id) async {
    await _client.delete('/lessons/$id');
    DataEvents.changed();
    return 1;
  }
}
