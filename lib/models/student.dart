class Student {
  const Student({
    required this.id,
    required this.fullName,
    required this.school,
    required this.className,
    required this.curatorName,
    required this.educationForm,
    required this.healthStatus,
    required this.attendancePercentage,
    required this.academicPerformance,
    this.homeAddress = '',
    this.latitude,
    this.longitude,
    this.classId,
    this.accountPhone,
    this.avatarPath,
  });

  final String id;
  final String fullName;
  final String school;
  final String className;
  final String curatorName;
  final String educationForm;
  final String healthStatus;
  final int attendancePercentage;
  final String academicPerformance;
  final String homeAddress;
  final double? latitude;
  final double? longitude;
  final String? classId;

  /// Кіру нөмірі. Мұғалімге тізімде берілмейді.
  final String? accountPhone;
  final String? avatarPath;

  bool get hasAddress => homeAddress.trim().isNotEmpty;
}
