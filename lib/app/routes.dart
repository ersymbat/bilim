import 'package:flutter/material.dart';

import '../features/admin/admin_directory_screen.dart';
import '../features/admin/admin_profile_screen.dart';
import '../features/assignments/assignment_details_screen.dart';
import '../features/assignments/create_assignment_screen.dart';
import '../features/assignments/tasks_screen.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/profile_select_screen.dart';
import '../features/auth/reconnect_screen.dart';
import '../features/location/teacher_locations_map_screen.dart';
import '../features/location/teacher_route_history_screen.dart';
import '../features/location/teacher_tracking_screen.dart';
import '../features/materials/materials_screen.dart';
import '../features/meetings/parent_meetings_screen.dart';
import '../features/news/news_screen.dart';
import '../features/profile/edit_profile_screen.dart';
import '../features/reports/reports_screen.dart';
import '../features/schedule/create_lesson_screen.dart';
import '../features/schedule/home_visit_screen.dart';
import '../features/schedule/lesson_journal_screen.dart';
import '../features/schedule/lesson_series_screen.dart';
import '../features/schedule/schedule_screen.dart';
import '../features/student/student_details_screen.dart';
import '../features/student/student_profile_screen.dart';
import '../features/student/subjects_screen.dart';
import '../features/teacher/message_history_screen.dart';
import '../features/teacher/teacher_contact_screen.dart';
import '../features/teacher/teacher_directory_screen.dart';
import '../features/teacher/teacher_map_screen.dart';
import '../features/teacher/teacher_profile_screen.dart';
import '../features/teacher/teacher_students_screen.dart';
import '../features/welcome/welcome_screen.dart';
import '../models/app_user.dart';
import '../models/assignment.dart';
import '../models/lesson.dart';
import '../services/auth_session.dart';
import '../shared/widgets/role_denied_screen.dart';
import 'app_navigation.dart';

abstract final class AppRoutes {
  static const welcome = '/';
  static const login = '/login';
  static const reconnect = '/reconnect';
  static const selectProfile = '/select-profile';
  static const shell = '/home';
  static const student = '/student';
  static const studentDetails = '/student-details';
  static const subjects = '/subjects';
  static const parentMeetings = '/parent-meetings';
  static const editProfile = '/edit-profile';
  static const schedule = '/schedule';
  static const homeVisits = '/home-visits';
  static const fullSchedule = '/schedule/full';
  static const createLesson = '/create-lesson';
  static const tasks = '/tasks';
  static const assignmentDetails = '/assignment-details';
  static const createAssignment = '/create-assignment';
  static const materials = '/materials';
  static const teacher = '/teacher';
  static const teacherMap = '/teacher-map';
  static const teacherStudents = '/teacher-students';
  static const teacherDirectory = '/teacher-directory';
  static const teacherProfile = '/teacher-profile';
  static const adminDirectory = '/admin-directory';
  static const adminProfile = '/admin-profile';
  static const messageHistory = '/message-history';
  static const messageCompose = '/message-compose';
  static const notifications = '/notifications';
  static const reports = '/reports';
  static const news = '/news';
  static const lessonJournal = '/lesson-journal';
  static const lessonSeries = '/lesson-series';
  static const teacherTracking = '/teacher-tracking';
  static const teacherLocations = '/teacher-locations';
  static const teacherRouteHistory = '/teacher-route-history';

  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    final role = AuthSession.current?.role;
    return MaterialPageRoute<void>(
      // Экран рұқсат тексерілгеннен кейін ғана құрылады.
      builder: (_) => isAllowed(settings.name, role)
          ? _page(settings)
          : const RoleDeniedScreen(),
      settings: settings,
    );
  }

  static Widget _page(RouteSettings settings) => switch (settings.name) {
    login => const LoginScreen(),
    reconnect => ReconnectScreen(error: settings.arguments),
    selectProfile => ProfileSelectScreen(
      args: settings.arguments! as ProfileSelectArgs,
    ),
    shell => MainShell(initialIndex: settings.arguments as int? ?? 0),
    student => const StudentProfileScreen(),
    studentDetails => StudentDetailsScreen(
      studentId: settings.arguments! as String,
    ),
    subjects => const SubjectsScreen(),
    parentMeetings => const ParentMeetingsScreen(),
    editProfile => const EditProfileScreen(),
    schedule => const ScheduleScreen(),
    homeVisits => const HomeVisitScreen(),
    tasks => const TasksScreen(),
    assignmentDetails => AssignmentDetailsScreen(
      assignment: settings.arguments! as Assignment,
    ),
    createAssignment => const CreateAssignmentScreen(),
    materials => const MaterialsScreen(),
    teacher => TeacherContactScreen(teacherId: settings.arguments! as String),
    teacherMap => const TeacherMapScreen(),
    teacherStudents => const TeacherStudentsScreen(),
    teacherDirectory => const TeacherDirectoryScreen(),
    teacherProfile => const TeacherProfileScreen(),
    adminDirectory => AdminDirectoryScreen(
      initialTab: settings.arguments as int? ?? 0,
    ),
    adminProfile => const AdminProfileScreen(),
    messageHistory => const MessageHistoryScreen(),
    messageCompose => MessageComposeScreen(
      target: settings.arguments as MessageTarget?,
    ),
    reports => const ReportsScreen(),
    news => const NewsScreen(),
    lessonJournal => const LessonJournalScreen(),
    lessonSeries => LessonSeriesScreen(
      focusSeriesId: settings.arguments as String?,
    ),
    teacherTracking => const TeacherTrackingScreen(),
    teacherLocations => const TeacherLocationsMapScreen(),
    teacherRouteHistory => TeacherRouteHistoryScreen(
      args: settings.arguments as TeacherRouteArgs?,
    ),
    notifications => const MainShell(initialIndex: 2),
    fullSchedule => const ScheduleScreen(fullWeek: true),
    createLesson => CreateLessonScreen(
      lesson: settings.arguments is Lesson
          ? settings.arguments as Lesson
          : null,
      startAsPeriod: settings.arguments == true,
    ),
    _ => const WelcomeScreen(),
  };

  static bool isAllowed(String? route, UserRole? role) {
    if (route == welcome ||
        route == login ||
        route == reconnect ||
        route == selectProfile) {
      return true;
    }
    if (role == null) return false;
    const student = UserRole.student;
    const teacher = UserRole.teacher;
    const admin = UserRole.admin;
    return switch (route) {
      AppRoutes.student || subjects || teacherDirectory => role == student,
      AppRoutes.teacher => role == student,
      messageHistory || messageCompose => role == student || role == teacher,
      teacherProfile ||
      teacherStudents ||
      createAssignment ||
      teacherTracking => role == teacher,
      studentDetails || teacherMap => role == teacher || role == admin,
      adminDirectory ||
      adminProfile ||
      createLesson ||
      lessonSeries ||
      teacherLocations ||
      teacherRouteHistory => role == admin,
      _ => true,
    };
  }
}
