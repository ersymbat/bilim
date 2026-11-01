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
}
