import 'school_structure.dart';

class Teacher {
  const Teacher({
    required this.id,
    required this.fullName,
    required this.position,
    required this.workingHours,
    this.subject = '',
    this.subjects = const [],
    this.communicationStyle = 'Жылы әрі нақты',
    this.consultationHours = 'Алдын ала келісу бойынша',
    this.phone,
    this.email,
    this.accountPhone,
    this.avatarPath,
  });

  final String id;
  final String fullName;
  final String position;
  final String workingHours;

  /// Тағайындалған пәндердің атаулары.
  final String subject;

  /// Тағайындалған пәндер: сабақ тек осылар бойынша қойылады.
  final List<Subject> subjects;
  final String communicationStyle;
  final String consultationHours;
  final String? phone;
  final String? email;

  /// Кіру нөмірі.
  final String? accountPhone;
  final String? avatarPath;

  String? get contactPhone => phone ?? accountPhone;

  bool teaches(String subjectId) =>
      subjects.any((item) => item.id == subjectId);

  /// Жалпы пәндер тізімінен осы мұғалім жүргізетіндері ғана.
  List<Subject> ownSubjects(List<Subject> all) => [
    for (final item in all)
      if (teaches(item.id)) item,
  ];
}
