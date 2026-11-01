import 'dart:async';

import '../core/network/api_client.dart';
import '../models/lesson.dart';
import '../services/data_events.dart';
import 'api_helpers.dart';

class ScheduleRepository {
  ScheduleRepository({ApiClient? client})
    : _client = client ?? ApiClient.instance;

  final ApiClient _client;

  /// Сервер бір сұрауда 62 күннен артық бермейді.
  Future<List<Lesson>> _between(DateTime from, DateTime to) async {
    final lessons = (await _client.get(
      '/lessons',
      query: {'from': apiDate(from), 'to': apiDate(to)},
    ) as List<dynamic>).cast<Json>().map(lessonFromApi).toList();
    if (!lessons.any((lesson) => lesson.iconType == 'home')) return lessons;
    // Болмаған бару кестеде сабақ болып тұрмауы керек: уақыт бос, ал оның
    // тарихы үйге бару журналында сақталады.
    final closed = <String>{};
    for (var day = from; !day.isAfter(to); day = _next(day)) {
      for (final status in const ['CANCELLED', 'NOT_HELD']) {
        final visits = await _client.getAllPages(
          '/home-visits',
          query: {'date': apiDate(day), 'status': status},
        );
        closed.addAll(visits.map((item) => item['lessonId'] as String));
      }
    }
    return lessons.where((lesson) => !closed.contains(lesson.id)).toList();
  }

  static DateTime _next(DateTime day) =>
      DateTime(day.year, day.month, day.day + 1);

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
    };
    if (lesson.id.isNotEmpty) {
      await _client.patch('/lessons/${lesson.id}', body: body);
    } else {
      await _client.post('/lessons', body: body);
    }
    DataEvents.changed();
  }

  Future<int> delete(String id) async {
    await _client.delete('/lessons/$id');
    DataEvents.changed();
    return 1;
  }
}
