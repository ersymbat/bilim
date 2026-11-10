class StudyMaterial {
  const StudyMaterial({
    required this.id,
    required this.subject,
    required this.title,
    required this.description,
    required this.materialType,
    required this.createdAt,
    this.teacherId,
    this.teacherName,
    this.classId,
    this.className,
    this.wholeSchool = false,
    this.legacy = false,
    this.updatedAt,
  });

  final String id;
  final String subject;
  final String title;
  final String description;
  final String materialType;
  final DateTime createdAt;
  final String? teacherId;
  final String? teacherName;
  final String? classId;
  final String? className;

  /// Әкімшінің бүкіл мектепке арналған материалы.
  final bool wholeSchool;

  /// Сынып енгізілгенге дейінгі мұғалім материалы.
  final bool legacy;
  final DateTime? updatedAt;

  String get audience => wholeSchool
      ? 'Бүкіл мектеп'
      : legacy
      ? 'Сынып таңдалмаған'
      : className ?? 'Сынып жоқ';
}
