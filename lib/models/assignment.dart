enum AssignmentStatus {
  newTask,
  inProgress,
  submitted,
  completed,
  overdue,
  pending;

  String get label => switch (this) {
    newTask || pending => 'Жаңа',
    inProgress => 'Орындалып жатыр',
    submitted => 'Тексерілуде',
    completed => 'Орындалды',
    overdue => 'Мерзімі өтті',
  };
}

class Assignment {
  const Assignment({
    required this.id,
    required this.subject,
    required this.title,
    required this.description,
    required this.dueDate,
    required this.status,
    required this.iconType,
    this.subjectId,
    this.studentId,
    this.studentName,
    this.teacherId,
    this.teacherName,
    this.issuedAt,
    this.grade,
    this.teacherComment,
    this.studentAnswer,
  });

  final String id;
  final String subject;
  final String title;
  final String description;
  final DateTime dueDate;
  final AssignmentStatus status;
  final String iconType;

  /// Пән сүзгісі үшін.
  final String? subjectId;
  final String? studentId;
  final String? studentName;
  final String? teacherId;
  final String? teacherName;
  final DateTime? issuedAt;
  final int? grade;
  final String? teacherComment;
  final String? studentAnswer;

  /// Мерзімі өтіп, әлі тапсырылмаған жұмыс әрдайым «Мерзімі өтті» болып
  /// көрсетіледі (сервердегі мәртебе өзгермейді).
  AssignmentStatus statusAt(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final open =
        status == AssignmentStatus.newTask ||
        status == AssignmentStatus.pending ||
        status == AssignmentStatus.inProgress;
    return open && dueDate.isBefore(today) ? AssignmentStatus.overdue : status;
  }
}
