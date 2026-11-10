import '../models/school_structure.dart';
import 'school_repository.dart';
import 'student_repository.dart';

/// Мұғалімнің сыныбы: оған толық тағайындалған немесе сол сыныпта оның оқушысы бар.
/// Сервер материалдағы сыныпты дәл осы ережемен тексереді.
Future<List<SchoolClass>> classesOfTeacher(String teacherId) async {
  final byId = {
    for (final item in await SchoolRepository().getClassesForTeacher(teacherId))
      item.id: item,
  };
  for (final student in await StudentRepository().getForTeacher(teacherId)) {
    final id = student.classId;
    if (id != null && student.className.isNotEmpty) {
      byId.putIfAbsent(id, () => SchoolClass(id: id, name: student.className));
    }
  }
  return byId.values.toList()..sort((a, b) => a.name.compareTo(b.name));
}
