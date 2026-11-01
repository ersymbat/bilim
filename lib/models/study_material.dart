class StudyMaterial {
  const StudyMaterial({
    required this.id,
    required this.subject,
    required this.title,
    required this.description,
    required this.materialType,
    required this.createdAt,
    this.teacherId,
  });

  final String id;
  final String subject;
  final String title;
  final String description;
  final String materialType;
  final DateTime createdAt;
  final String? teacherId;
}
