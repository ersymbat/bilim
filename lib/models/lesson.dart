/// Отменённый және өтпеген сабақ уақытты алмайды: кестеде көрсетілмейді,
/// бірақ журналда сақталады.
enum LessonStatus {
  planned,
  held,
  cancelled,
  notHeld;

  String get apiValue => switch (this) {
    planned => 'PLANNED',
    held => 'HELD',
    cancelled => 'CANCELLED',
    notHeld => 'NOT_HELD',
  };

  String get label => switch (this) {
    planned => 'Жоспарланған',
    held => 'Өтті',
    cancelled => 'Бас тартылды',
    notHeld => 'Өтпеді',
  };

  bool get occupiesTime => this == planned || this == held;

  static LessonStatus fromApi(String? value) => LessonStatus.values.firstWhere(
    (status) => status.apiValue == value,
    orElse: () => planned,
  );
}

class Lesson {
  const Lesson({
    required this.id,
    required this.date,
    required this.startTime,
    required this.endTime,
    required this.subject,
    required this.iconType,
    this.studentId,
    this.studentName,
    this.teacherId,
    this.teacherName,
    this.topic = '',
    this.lessonFormat = 'Жеке сабақ',
    this.status = LessonStatus.planned,
    this.comment,
    this.classId,
    this.className,
    this.seriesId,
  });

  final String id;
  final DateTime date;
  final String startTime;
  final String endTime;
  final String subject;
  final String iconType;
  final String? studentId;
  final String? studentName;
  final String? teacherId;
  final String? teacherName;
  final String topic;
  final String lessonFormat;
  final LessonStatus status;
  final String? comment;
  final String? classId;
  final String? className;

  /// Кезең кестесінен жасалған сабақ.
  final String? seriesId;

  /// Үйге бару сабағының мәртебесі бару журналынан ғана өзгереді.
  bool get hasHomeVisit => iconType == 'home';
}
