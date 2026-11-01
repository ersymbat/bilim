class SchoolClass {
  const SchoolClass({
    required this.id,
    required this.name,
    this.curatorAccountId,
    this.curatorName = '',
    this.studentCount = 0,
  });

  final String id;
  final String name;
  final String? curatorAccountId;
  final String curatorName;
  final int studentCount;
}

class Subject {
  const Subject({required this.id, required this.name});

  final String id;
  final String name;
}

/// Мұғалімге әкімші берген тағайындаулар.
class TeacherAssignments {
  const TeacherAssignments({
    this.subjectIds = const {},
    this.classIds = const {},
    this.studentIds = const {},
  });

  final Set<String> subjectIds;
  final Set<String> classIds;
  final Set<String> studentIds;
}

/// Оқушы көретін «пән — мұғалім» жазбасы.
class StudentSubject {
  const StudentSubject({
    required this.subject,
    required this.teacherId,
    required this.teacherName,
  });

  final String subject;
  final String teacherId;
  final String teacherName;
}
