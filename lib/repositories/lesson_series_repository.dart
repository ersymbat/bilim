import '../core/network/api_client.dart';
import '../core/network/api_exception.dart';
import '../models/lesson_series.dart';
import '../services/data_events.dart';
import 'api_helpers.dart';

/// Кестеде қиылысатын күндер бар: сервер ештеңе жасамады.
class SeriesConflictException implements Exception {
  const SeriesConflictException(this.conflicts, this.message);

  final List<SeriesConflict> conflicts;
  final String message;
}

/// Кезеңге арналған кесте. Тек әкімшіге.
class LessonSeriesRepository {
  LessonSeriesRepository({ApiClient? client})
    : _client = client ?? ApiClient.instance;

  final ApiClient _client;

  Map<String, Object> _body({
    required List<String> studentIds,
    required String teacherId,
    required String subjectId,
    required DateTime startDate,
    required DateTime endDate,
    required Set<int> weekdays,
    required String startTime,
    required int durationMinutes,
    String? topic,
    String? lessonFormat,
    String? comment,
    Set<DateTime> excludedDates = const {},
  }) => {
    'studentIds': studentIds,
    'teacherId': teacherId,
    'subjectId': subjectId,
    'startDate': apiDate(startDate),
    'endDate': apiDate(endDate),
    'weekdays': weekdays.toList()..sort(),
    'startTime': startTime,
    'durationMinutes': durationMinutes,
    'topic': ?topic,
    'lessonFormat': ?lessonFormat,
    'comment': ?comment,
    if (excludedDates.isNotEmpty)
      'excludedDates': [for (final date in excludedDates) apiDate(date)],
  };

  static List<SeriesConflict> _conflicts(Object? list) => [
    for (final item in (list as List<dynamic>? ?? const []).cast<Json>())
      SeriesConflict(
        date: DateTime.parse(item['date'] as String),
        kind: item['kind'] == 'TEACHER'
            ? SeriesConflictKind.teacher
            : SeriesConflictKind.student,
        studentName: item['studentName'] as String?,
      ),
  ];

  Future<SeriesPreview> preview({
    required List<String> studentIds,
    required String teacherId,
    required String subjectId,
    required DateTime startDate,
    required DateTime endDate,
    required Set<int> weekdays,
    required String startTime,
    required int durationMinutes,
    Set<DateTime> excludedDates = const {},
  }) async {
    final data = await _client.post(
      '/lesson-series/preview',
      body: _body(
        studentIds: studentIds,
        teacherId: teacherId,
        subjectId: subjectId,
        startDate: startDate,
        endDate: endDate,
        weekdays: weekdays,
        startTime: startTime,
        durationMinutes: durationMinutes,
        excludedDates: excludedDates,
      ),
    ) as Json;
    return SeriesPreview(
      dates: [
        for (final date in data['dates'] as List<dynamic>)
          DateTime.parse(date as String),
      ],
      conflicts: _conflicts(data['conflicts']),
    );
  }

  /// Қиылыс болса, [SeriesConflictException] лақтырылады және ештеңе жасалмайды.
  Future<int> create({
    required List<String> studentIds,
    required String teacherId,
    required String subjectId,
    required DateTime startDate,
    required DateTime endDate,
    required Set<int> weekdays,
    required String startTime,
    required int durationMinutes,
    String? topic,
    String? lessonFormat,
    String? comment,
    Set<DateTime> excludedDates = const {},
  }) async {
    try {
      final data = await _client.post(
        '/lesson-series',
        body: _body(
          studentIds: studentIds,
          teacherId: teacherId,
          subjectId: subjectId,
          startDate: startDate,
          endDate: endDate,
          weekdays: weekdays,
          startTime: startTime,
          durationMinutes: durationMinutes,
          topic: topic,
          lessonFormat: lessonFormat,
          comment: comment,
          excludedDates: excludedDates,
        ),
      ) as Json;
      DataEvents.changed();
      return (data['lessonsCreated'] as num).toInt();
    } on ApiException catch (error) {
      throw _translate(error);
    }
  }

  /// Сүзгі мен сұрыптауды сервер орындайды.
  Future<List<LessonSeries>> list({
    String? studentId,
    String? teacherId,
    String? subjectId,
    String? sort,
  }) async => [
    for (final json in await _client.getAllPages(
      '/lesson-series',
      query: {
        'studentId': ?studentId,
        'teacherId': ?teacherId,
        'subjectId': ?subjectId,
        'sort': ?sort,
      },
    ))
      LessonSeries(
        id: json['id'] as String,
        studentId: json['studentId'] as String,
        studentName: json['studentName'] as String,
        teacherId: json['teacherId'] as String,
        teacherName: json['teacherName'] as String,
        subject: json['subject'] as String,
        subjectId: json['subjectId'] as String?,
        startDate: DateTime.parse(json['startDate'] as String),
        endDate: DateTime.parse(json['endDate'] as String),
        weekdays: (json['weekdays'] as List<dynamic>).cast<int>(),
        startTime: json['startTime'] as String,
        durationMinutes: (json['durationMinutes'] as num).toInt(),
        totalLessons: (json['totalLessons'] as num).toInt(),
        upcomingLessons: (json['upcomingLessons'] as num).toInt(),
        topic: json['topic'] as String? ?? '',
      ),
  ];

  /// Болашақ жоспарланған сабақтарды [from] күнінен бастап қайта жасайды.
  Future<void> update(
    String id, {
    required DateTime from,
    DateTime? endDate,
    Set<int>? weekdays,
    String? startTime,
    int? durationMinutes,
  }) async {
    try {
      await _client.patch(
        '/lesson-series/$id',
        body: {
          'from': apiDate(from),
          if (endDate != null) 'endDate': apiDate(endDate),
          if (weekdays != null) 'weekdays': weekdays.toList()..sort(),
          'startTime': ?startTime,
          'durationMinutes': ?durationMinutes,
        },
      );
      DataEvents.changed();
    } on ApiException catch (error) {
      throw _translate(error);
    }
  }

  Future<void> deleteFuture(String id, DateTime from) async {
    await _client.delete('/lesson-series/$id?from=${apiDate(from)}');
    DataEvents.changed();
  }

  static Object _translate(ApiException error) =>
      error.code == 'SERIES_CONFLICTS'
      ? SeriesConflictException(
          _conflicts(error.details['conflicts']),
          error.message,
        )
      : error;
}
