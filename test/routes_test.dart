import 'package:flutter_test/flutter_test.dart';

import 'package:home_learn/app/routes.dart';
import 'package:home_learn/models/app_user.dart';

void main() {
  test('маршрут рұқсаттары рөлге сәйкес', () {
    bool allowed(String route, UserRole? role) =>
        AppRoutes.isAllowed(route, role);
    expect(allowed(AppRoutes.login, null), isTrue);
    expect(allowed(AppRoutes.reconnect, null), isTrue);
    expect(allowed(AppRoutes.shell, null), isFalse);
    expect(allowed(AppRoutes.adminDirectory, UserRole.student), isFalse);
    expect(allowed(AppRoutes.adminDirectory, UserRole.teacher), isFalse);
    expect(allowed(AppRoutes.adminDirectory, UserRole.admin), isTrue);
    expect(allowed(AppRoutes.studentDetails, UserRole.student), isFalse);
    expect(allowed(AppRoutes.studentDetails, UserRole.teacher), isTrue);
    expect(allowed(AppRoutes.createAssignment, UserRole.student), isFalse);
    expect(allowed(AppRoutes.createLesson, UserRole.teacher), isFalse);
    expect(allowed(AppRoutes.tasks, UserRole.student), isTrue);
    expect(allowed(AppRoutes.lessonSeries, UserRole.admin), isTrue);
    expect(allowed(AppRoutes.lessonSeries, UserRole.teacher), isFalse);
    expect(allowed(AppRoutes.lessonJournal, UserRole.student), isTrue);
  });
}
