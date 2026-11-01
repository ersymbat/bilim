const homeVisitArrivalRadiusMeters = 200.0;

enum HomeVisitStatus {
  planned,
  onTheWay,
  arrived,
  completed,
  notHeld,
  cancelled;

  String get label => switch (this) {
    planned => 'Жоспарланған',
    onTheWay => 'Жолда',
    arrived => 'Келді',
    completed => 'Сабақ өтті',
    notHeld => 'Өтпеді',
    cancelled => 'Бас тартылды',
  };
}

class HomeVisit {
  const HomeVisit({
    required this.id,
    required this.studentId,
    required this.studentName,
    required this.teacherId,
    required this.teacherName,
    required this.scheduledDate,
    required this.scheduledStartTime,
    required this.scheduledEndTime,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.status,
    required this.updatedAt,
    this.lessonId,
    this.departedAt,
    this.arrivedAt,
    this.leftAt,
    this.comment,
    this.outcomeReason,
    this.arrivalVerification,
    this.arrivalDistanceM,
  });

  final String id;
  final String? lessonId;
  final String studentId;
  final String studentName;
  final String teacherId;
  final String teacherName;
  final DateTime scheduledDate;
  final String scheduledStartTime;
  final String scheduledEndTime;
  final String address;
  final double latitude;
  final double longitude;
  final HomeVisitStatus status;
  final DateTime? departedAt;
  final DateTime? arrivedAt;
  final DateTime? leftAt;
  final String? comment;
  final String? outcomeReason;
  final String? arrivalVerification;
  final double? arrivalDistanceM;
  final DateTime updatedAt;
}
