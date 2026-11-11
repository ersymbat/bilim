/// Апта күндері: 1 — дүйсенбі, 7 — жексенбі.
const weekdayShortNames = ['Дс', 'Сс', 'Ср', 'Бс', 'Жм', 'Сб', 'Жк'];

/// Кезеңге арналған кесте үлгісі. Сабақтар одан бөлек жасалады.
class LessonSeries {
  const LessonSeries({
    required this.id,
    required this.studentId,
    required this.studentName,
    required this.teacherId,
    required this.teacherName,
    required this.subject,
    this.subjectId,
    required this.startDate,
    required this.endDate,
    required this.weekdays,
    required this.startTime,
    required this.durationMinutes,
    required this.totalLessons,
    required this.upcomingLessons,
    this.topic = '',
  });

  final String id;
  final String studentId;
  final String studentName;
  final String teacherId;
  final String teacherName;
  final String subject;
  final String? subjectId;
  final DateTime startDate;
  final DateTime endDate;
  final List<int> weekdays;
  final String startTime;
  final int durationMinutes;
  final int totalLessons;
  final int upcomingLessons;
  final String topic;

  String get weekdaysText =>
      weekdays.map((day) => weekdayShortNames[day - 1]).join(', ');
}

enum SeriesConflictKind { student, teacher }

/// Үлгідегі күн бұрыннан бар сабақпен қиылысады.
class SeriesConflict {
  const SeriesConflict({
    required this.date,
    required this.kind,
    this.studentName,
  });

  final DateTime date;
  final SeriesConflictKind kind;
  final String? studentName;
}

class SeriesPreview {
  const SeriesPreview({required this.dates, required this.conflicts});

  final List<DateTime> dates;
  final List<SeriesConflict> conflicts;
}
