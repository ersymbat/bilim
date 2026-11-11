import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:home_learn/app/routes.dart';
import 'package:home_learn/core/config/app_config.dart';
import 'package:home_learn/core/network/api_client.dart';
import 'package:home_learn/core/network/api_exception.dart';
import 'package:home_learn/core/network/token_store.dart';
import 'package:home_learn/models/app_user.dart';
import 'package:home_learn/models/assignment.dart';
import 'package:home_learn/models/home_visit.dart';
import 'package:home_learn/models/lesson.dart';
import 'package:home_learn/models/parent_meeting.dart';
import 'package:home_learn/models/school_news.dart';
import 'package:home_learn/models/school_structure.dart';
import 'package:home_learn/models/student.dart';
import 'package:home_learn/models/study_material.dart';
import 'package:home_learn/models/teacher.dart';
import 'package:home_learn/repositories/account_repository.dart';
import 'package:home_learn/repositories/assignment_repository.dart';
import 'package:home_learn/repositories/home_visit_repository.dart';
import 'package:home_learn/repositories/message_repository.dart';
import 'package:home_learn/repositories/news_repository.dart';
import 'package:home_learn/repositories/notification_repository.dart';
import 'package:home_learn/repositories/parent_meeting_repository.dart';
import 'package:home_learn/repositories/report_repository.dart';
import 'package:home_learn/repositories/schedule_repository.dart';
import 'package:home_learn/repositories/school_repository.dart';
import 'package:home_learn/repositories/student_repository.dart';
import 'package:home_learn/repositories/study_material_repository.dart';
import 'package:home_learn/repositories/teacher_repository.dart';
import 'package:home_learn/services/auth_session.dart';
import 'package:home_learn/services/auth_service.dart';
import 'package:home_learn/shared/widgets/role_denied_screen.dart';
import 'package:home_learn/shared/widgets/state_views.dart';

import 'live_support.dart';

class _Memory implements TokenStore {
  AuthTokens? tokens;
  @override
  Future<AuthTokens?> read() async => tokens;
  @override
  Future<void> write(AuthTokens value) async => tokens = value;
  @override
  Future<void> clear() async => tokens = null;
}

/// Все серверные репозитории и все экраны каждой роли с настоящим сервером.
/// Запуск: flutter test test/live --concurrency=1 --dart-define=API_BASE_URL=http://localhost:8080
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final skip = liveSkip;
  const lat = 43.237899;
  const lon = 76.959039;
  final stamp = DateTime.now().millisecondsSinceEpoch;
  final digits = '$stamp'.substring('$stamp'.length - 8);
  final tomorrow = DateTime.now().add(const Duration(days: 40));
  final day = DateTime(tomorrow.year, tomorrow.month, tomorrow.day);

  late ApiClient client;

  setUpAll(() {
    HttpOverrides.global = null;
    FlutterSecureStorage.setMockInitialValues({});
  });

  setUp(() {
    HttpOverrides.global = null;
    client = ApiClient(baseUrl: AppConfig.apiBaseUrl, tokens: _Memory());
    AuthSession.clear();
  });

  Future<AppUser> signIn(String phone, String password, UserRole role) async {
    final result = await AuthService(client: client)
        .login(phone: phone, password: password, role: role);
    expect(result.user, isNotNull, reason: '$phone: ${result.error}');
    return result.user!;
  }

  Future<AppUser> signInAdmin() =>
      signIn('77000000001', 'Admin123!', UserRole.admin);

  test(
    'весь учебный цикл через репозитории приложения',
    () async {
      await signInAdmin();
      final school = SchoolRepository(client: client);
      final subjectName = 'Алгебра $stamp';
      final subjectId = await school.saveSubject(name: subjectName);
      final classId = await school.saveClass(name: '8 сынып $stamp');
      await school.saveClass(id: classId, name: '8 «А» сынып $stamp');
      expect(
        (await school.getClasses()).any((item) => item.id == classId),
        isTrue,
      );

      final teachers = TeacherRepository(client: client);
      final teacherPhone = '770$digits';
      final teacherPassword = await teachers.saveWithAccount(
        teacher: Teacher(
          id: '',
          fullName: 'Айдос $stamp',
          position: 'Мұғалім',
          workingHours: '09:00',
          email: 'aidos@example.com',
        ),
        phone: teacherPhone,
        assignments: TeacherAssignments(
          subjectIds: {subjectId},
          classIds: {classId},
        ),
      );
      expect(teacherPassword, hasLength(10));
      final teacher = (await teachers.getAll()).singleWhere(
        (item) => item.accountPhone == teacherPhone,
      );
      expect(teacher.subject, subjectName);
      expect((await school.getTeacherAssignments(teacher.id)).classIds, {
        classId,
      });

      final students = StudentRepository(client: client);
      final studentPhone = '771$digits';
      Student draft(String id) => Student(
        id: id,
        fullName: 'Әлихан $stamp',
        school: '№25 мектеп',
        className: '',
        curatorName: '',
        educationForm: 'Үйден оқыту',
        healthStatus: 'Қалыпты',
        attendancePercentage: 96,
        academicPerformance: 'Жақсы',
        homeAddress: 'Алматы, Достық 124',
        latitude: lat,
        longitude: lon,
        classId: classId,
      );
      final studentPassword = await students.saveWithAccount(
        student: draft(''),
        phone: studentPhone,
        directTeacherIds: const {},
      );
      expect(studentPassword, hasLength(10));
      final listItem = (await students.getAll()).singleWhere(
        (item) => item.accountPhone == studentPhone,
      );
      final detail = (await students.getById(listItem.id))!;
      expect(detail.homeAddress, 'Алматы, Достық 124');
      expect(detail.latitude, lat);
      expect(detail.school, '№25 мектеп');

      // Повторное сохранение не выдаёт новый пароль и не теряет поля.
      final repeat = await students.saveWithAccount(
        student: draft(detail.id),
        phone: studentPhone,
        directTeacherIds: {teacher.id},
      );
      expect(repeat, isNull);
      expect(await school.getDirectTeacherIds(detail.id), {teacher.id});

      await expectLater(
        students.saveWithAccount(
          student: draft(''),
          phone: studentPhone,
          directTeacherIds: const {},
        ),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'PHONE_TAKEN'),
        ),
      );

      // Администраторы, новости, собрания, материалы.
      final accounts = AccountRepository(client: client);
      final adminPhone = '772$digits';
      expect(
        await accounts.addAdmin(fullName: 'Жаңа Әкімші', phone: adminPhone),
        hasLength(10),
      );
      final extra = (await accounts.getAdmins()).singleWhere(
        (item) => item.phone == adminPhone,
      );
      expect(extra.role, UserRole.admin);
      expect(await accounts.resetPassword(extra.id), hasLength(10));
      await accounts.deleteAdmin(extra.id);

      final news = NewsRepository(client: client);
      await news.save(
        SchoolNews(
          id: '',
          title: 'Жаңалық $stamp',
          body: 'Мәтін',
          publishedAt: DateTime.now(),
        ),
      );
      final posted = (await news.getAll()).firstWhere(
        (item) => item.title == 'Жаңалық $stamp',
      );
      await news.save(
        SchoolNews(
          id: posted.id,
          title: posted.title,
          body: 'Жаңа мәтін',
          publishedAt: posted.publishedAt,
        ),
      );
      expect(
        (await news.getAll()).firstWhere((item) => item.id == posted.id).body,
        'Жаңа мәтін',
      );

      final meetings = ParentMeetingRepository(client: client);
      await meetings.save(
        ParentMeeting(
          id: '',
          title: 'Жиналыс $stamp',
          description: 'Жалпы',
          date: day,
          startTime: '18:00',
          location: 'Онлайн',
          createdAt: DateTime.now(),
        ),
      );
      expect(
        (await meetings.getAll()).any((item) => item.title == 'Жиналыс $stamp'),
        isTrue,
      );

      final materials = StudyMaterialRepository(client: client);
      await materials.save(
        StudyMaterial(
          id: '',
          subject: subjectName,
          title: 'Жалпы $stamp',
          description: 'Ереже',
          materialType: 'Конспект',
          createdAt: DateTime.now(),
        ),
      );

      // Расписание и выезды.
      final schedule = ScheduleRepository(client: client);
      await schedule.createLesson(
        Lesson(
          id: '',
          date: day,
          startTime: '09:00',
          endTime: '09:45',
          subject: subjectName,
          iconType: 'math',
          teacherId: teacher.id,
          topic: 'Теңдеулер',
        ),
        studentId: detail.id,
      );
      final visits = HomeVisitRepository(client: client);
      // Первый выезд с координатами (проверка GPS), остальные только по адресу.
      Future<String> plan(
        String start,
        String end,
        String address, {
        bool withCoordinates = false,
      }) => visits.create(
        student: detail,
        teacher: teacher,
        date: day,
        startTime: start,
        endTime: end,
        address: address,
        latitude: withCoordinates ? lat : null,
        longitude: withCoordinates ? lon : null,
        subject: subjectName,
      );
      final journeyId = await plan(
        '16:00',
        '17:00',
        'Достық 124',
        withCoordinates: true,
      );
      final cancelledId = await plan('18:00', '19:00', 'Абай 1');
      final notHeldId = await plan('20:00', '21:00', 'Абай 2');

      var lessons = await schedule.getLessons(day);
      final mine = lessons
          .where((item) => item.studentId == detail.id)
          .toList();
      expect(mine, hasLength(4));
      expect(mine.where((item) => item.iconType == 'home'), hasLength(3));
      final edited = mine.first;
      await schedule.createLesson(
        Lesson(
          id: edited.id,
          date: edited.date,
          startTime: edited.startTime,
          endTime: edited.endTime,
          subject: subjectName,
          iconType: edited.iconType,
          teacherId: teacher.id,
          topic: 'Жаңа тақырып',
        ),
        studentId: detail.id,
      );
      await visits.cancel(cancelledId, 'Ауа райы');

      expect(
        (await visits.getVisits(studentId: detail.id)).map((item) => item.id),
        containsAll([journeyId, cancelledId, notHeldId]),
      );
      expect(
        (await visits.getVisits(
          teacherId: teacher.id,
          status: HomeVisitStatus.cancelled,
        )).single.id,
        cancelledId,
      );

      // Учитель.
      await signIn(teacherPhone, teacherPassword!, UserRole.teacher);
      final teacherUser = AuthSession.current!;
      expect(teacherUser.teacherId, teacher.id);
      final assigned = await students.getForTeacher(teacher.id);
      expect(assigned.map((item) => item.id), [detail.id]);
      expect(
        (await students.getByIdForTeacher(
          studentId: detail.id,
          teacherId: teacher.id,
        ))?.homeAddress,
        'Алматы, Достық 124',
      );
      expect(
        (await school.getSubjectsForTeacher(teacher.id)).map((e) => e.id),
        [subjectId],
      );
      expect((await school.getClassesForTeacher(teacher.id)).map((e) => e.id), [
        classId,
      ]);
      expect((await teachers.getById(teacher.id))?.fullName, teacher.fullName);

      final assignments = AssignmentRepository(client: client);
      await assignments.createForStudents(
        template: Assignment(
          id: '',
          subject: subjectName,
          title: 'Теңдеу $stamp',
          description: '№ 45',
          dueDate: day,
          status: AssignmentStatus.newTask,
          iconType: 'math',
        ),
        studentIds: [detail.id],
      );
      final issued = (await assignments.getVisibleTo(teacherUser)).single;
      expect(issued.studentId, detail.id);

      await materials.save(
        StudyMaterial(
          id: '',
          subject: subjectName,
          title: 'Мұғалім $stamp',
          description: 'Ереже',
          materialType: 'Конспект',
          createdAt: DateTime.now(),
          classId: classId,
        ),
      );
      expect((await materials.getForTeacher(teacher.id)).map((e) => e.title), [
        'Мұғалім $stamp',
      ]);

      // Выезд: сервер сам считает расстояние.
      await visits.startJourney(journeyId);
      await expectLater(
        visits.markArrived(
          journeyId,
          verification: 'gps',
          latitude: lat + 0.01,
          longitude: lon,
        ),
        throwsA(
          isA<ApiException>().having(
            (e) => e.code,
            'code',
            'TOO_FAR_FROM_ADDRESS',
          ),
        ),
      );
      await visits.markArrived(
        journeyId,
        verification: 'gps',
        distanceM: 1,
        latitude: lat,
        longitude: lon,
      );
      await visits.updateComment(journeyId, 'Жақсы');
      await visits.complete(journeyId, comment: 'Өтті');
      final done = (await visits.getVisits(status: HomeVisitStatus.completed))
          .single;
      expect(done.arrivalVerification, 'gps');
      expect(done.comment, 'Өтті');
      await visits.markNotHeld(notHeldId, 'Ауырып қалды');
      expect((await visits.getByLessonId(done.lessonId!))?.id, journeyId);

      lessons = await schedule.getLessonsForTeacher(day, teacher.id);
      expect(
        lessons,
        hasLength(2),
        reason: 'отменённые выезды не в расписании',
      );
      expect(lessons.any((item) => item.topic == 'Жаңа тақырып'), isTrue);

      final messages = MessageRepository(client: client);
      await messages.send(
        text: 'Сәлем',
        teacherId: teacher.id,
        studentId: detail.id,
        fromStudent: false,
      );

      // Ученик.
      await signIn(studentPhone, studentPassword!, UserRole.student);
      final studentUser = AuthSession.current!;
      expect((await students.getById(detail.id))?.school, '№25 мектеп');
      expect((await teachers.getForStudent(detail.id)).map((e) => e.id), [
        teacher.id,
      ]);
      expect((await teachers.getById(teacher.id))?.fullName, teacher.fullName);
      expect(
        (await school.getSubjectsForStudent(detail.id)).single.subject,
        subjectName,
      );
      expect(
        (await materials.getForStudent(detail.id)).map((e) => e.title),
        containsAll(['Мұғалім $stamp', 'Жалпы $stamp']),
      );
      expect(
        (await schedule.getLessons(day, studentId: detail.id)),
        hasLength(2),
      );
      expect(await meetings.getAll(), isNotEmpty);
      expect(
        (await visits.getVisits(studentId: detail.id)).length,
        3,
        reason: 'свой журнал, параметр studentId не отправляется',
      );

      final received = (await messages.getForStudent(detail.id)).single;
      expect(received.isOutgoing, isFalse);
      expect(received.teacherName, teacher.fullName);
      await messages.send(
        text: 'Рахмет',
        teacherId: teacher.id,
        studentId: detail.id,
        fromStudent: true,
      );
      expect(
        (await messages.getForStudent(detail.id)).first.isOutgoing,
        isTrue,
      );

      final inbox = NotificationRepository(client: client);
      await inbox.load();
      expect(inbox.unreadCount, greaterThan(0));
      final unread = inbox.items.firstWhere((item) => !item.isRead);
      final before = inbox.unreadCount;
      await inbox.markRead(unread.id);
      expect(inbox.unreadCount, before - 1);
      expect(inbox.items.map((e) => e.type), contains('meeting'));

      final task = (await assignments.getVisibleTo(studentUser)).single;
      expect(task.status, AssignmentStatus.newTask);
      expect(
        (await assignments.getByIdFor(studentUser, task.id))?.title,
        'Теңдеу $stamp',
      );
      await assignments.submitAnswer(
        assignmentId: task.id,
        studentId: detail.id,
        answer: 'x = 5',
      );
      await expectLater(
        assignments.submitAnswer(
          assignmentId: task.id,
          studentId: detail.id,
          answer: 'x = 6',
        ),
        throwsA(
          isA<ApiException>().having(
            (e) => e.code,
            'code',
            'ALREADY_SUBMITTED',
          ),
        ),
      );

      // Профиль и настоящая загрузка PNG, смена пароля без выхода.
      final picture = File(
        '${Directory.systemTemp.createTempSync('avatar').path}/a.png',
      )..writeAsBytesSync(base64Decode(_onePixelPng));
      final accountsRepo = AccountRepository(client: client);
      final updated = await accountsRepo.saveProfile(
        user: studentUser,
        fullName: 'Әлихан Жаңа $stamp',
        pickedPhotoPath: picture.path,
      );
      expect(updated.fullName, 'Әлихан Жаңа $stamp');
      expect(updated.avatarPath, startsWith('/api/v1/files/'));
      expect(await client.getBytes(updated.avatarPath!), isNotEmpty);
      await accountsRepo.changePassword(
        currentPassword: studentPassword,
        newPassword: 'NewPass123!',
      );
      expect((await client.get('/me') as Map)['id'], detail.id);
      await expectLater(
        accountsRepo.changePassword(
          currentPassword: 'неправильный',
          newPassword: 'NewPass456!',
        ),
        throwsA(
          isA<ApiException>().having(
            (e) => e.code,
            'code',
            'WRONG_CURRENT_PASSWORD',
          ),
        ),
      );

      // Учитель проверяет, ученик видит оценку.
      await signIn(teacherPhone, teacherPassword, UserRole.teacher);
      await assignments.review(
        assignmentId: issued.id,
        teacherId: teacher.id,
        studentId: detail.id,
        comment: 'Толықтыр',
      );
      expect(
        (await assignments.getForTeacher(
          teacher.id,
          studentId: detail.id,
        )).single.status,
        AssignmentStatus.inProgress,
      );
      final reports = ReportRepository(client: client);
      expect(
        (await reports.getStudentPerformance()).single.studentId,
        detail.id,
      );
      await signIn(studentPhone, 'NewPass123!', UserRole.student);
      await assignments.submitAnswer(
        assignmentId: issued.id,
        studentId: detail.id,
        answer: 'x = 7',
      );
      await signIn(teacherPhone, teacherPassword, UserRole.teacher);
      await assignments.review(
        assignmentId: issued.id,
        teacherId: teacher.id,
        studentId: detail.id,
        grade: 95,
        comment: 'Жарайсың',
      );
      await signIn(studentPhone, 'NewPass123!', UserRole.student);
      expect(
        (await assignments.getForStudent(detail.id)).single.status,
        AssignmentStatus.completed,
      );
      expect(await reports.getCompletionPercentage(detail.id), 100);
      expect(
        (await reports.getPerformanceSummary(detail.id))[subjectName]?.average,
        95,
      );

      // Чужие данные и уборка.
      await signInAdmin();
      await teachers.getAll();
      expect(await students.getForClass(classId), hasLength(1));
      await expectLater(
        teachers.delete(teacher.id),
        completes,
        reason: 'активных выездов не осталось',
      );
      await students.delete(detail.id);
      await news.delete(posted.id);
      await school.deleteClass(classId);
      await school.deleteSubject(subjectId);
      expect(await students.getById(detail.id), isNull);
    },
    skip: skip,
    timeout: const Timeout(Duration(minutes: 3)),
  );

  group('экраны открываются с настоящим сервером', () {
    final routes = <UserRole, List<(String, Object?)>>{
      UserRole.admin: [
        (AppRoutes.shell, 0),
        (AppRoutes.shell, 1),
        (AppRoutes.shell, 2),
        (AppRoutes.shell, 3),
        (AppRoutes.adminDirectory, 0),
        (AppRoutes.adminDirectory, 4),
        (AppRoutes.news, null),
        (AppRoutes.lessonJournal, null),
        (AppRoutes.parentMeetings, null),
        (AppRoutes.materials, null),
        (AppRoutes.tasks, null),
        (AppRoutes.reports, null),
        (AppRoutes.homeVisits, null),
        (AppRoutes.teacherMap, null),
        (AppRoutes.createLesson, null),
        (AppRoutes.lessonSeries, null),
        (AppRoutes.fullSchedule, null),
        (AppRoutes.editProfile, null),
      ],
      UserRole.teacher: [
        (AppRoutes.shell, 0),
        (AppRoutes.shell, 1),
        (AppRoutes.shell, 3),
        (AppRoutes.teacherStudents, null),
        (AppRoutes.teacherProfile, null),
        (AppRoutes.createAssignment, null),
        (AppRoutes.tasks, null),
        (AppRoutes.reports, null),
        (AppRoutes.materials, null),
        (AppRoutes.news, null),
        (AppRoutes.lessonJournal, null),
        (AppRoutes.parentMeetings, null),
        (AppRoutes.homeVisits, null),
        (AppRoutes.messageHistory, null),
        (AppRoutes.messageCompose, null),
        (AppRoutes.teacherMap, null),
      ],
      UserRole.student: [
        (AppRoutes.shell, 0),
        (AppRoutes.shell, 1),
        (AppRoutes.shell, 3),
        (AppRoutes.student, null),
        (AppRoutes.subjects, null),
        (AppRoutes.teacherDirectory, null),
        (AppRoutes.tasks, null),
        (AppRoutes.reports, null),
        (AppRoutes.materials, null),
        (AppRoutes.news, null),
        (AppRoutes.lessonJournal, null),
        (AppRoutes.parentMeetings, null),
        (AppRoutes.homeVisits, null),
        (AppRoutes.messageHistory, null),
        (AppRoutes.messageCompose, null),
      ],
    };

    // Готовит учителя и ученика с назначением и подаёт данные всем экранам.
    Future<Map<UserRole, (String, String)>> prepareAccounts() async {
      final setup = ApiClient(baseUrl: AppConfig.apiBaseUrl, tokens: _Memory());
      await AuthService(client: setup).login(
        phone: '77000000001',
        password: 'Admin123!',
        role: UserRole.admin,
      );
      final school = SchoolRepository(client: setup);
      final subjectId = await school.saveSubject(name: 'Экран $stamp');
      final classId = await school.saveClass(name: 'Экран $stamp');
      final teacherPhone = '773$digits';
      final studentPhone = '774$digits';
      final teacherPassword = await TeacherRepository(client: setup)
          .saveWithAccount(
            teacher: const Teacher(
              id: '',
              fullName: 'Экран Мұғалім',
              position: 'Мұғалім',
              workingHours: '09:00',
            ),
            phone: teacherPhone,
            assignments: TeacherAssignments(
              subjectIds: {subjectId},
              classIds: {classId},
            ),
          );
      final studentPassword = await StudentRepository(client: setup)
          .saveWithAccount(
            student: Student(
              id: '',
              fullName: 'Экран Оқушы',
              school: '№25',
              className: '',
              curatorName: '',
              educationForm: 'Үйден оқыту',
              healthStatus: 'Қалыпты',
              attendancePercentage: 90,
              academicPerformance: 'Жақсы',
              classId: classId,
            ),
            phone: studentPhone,
            directTeacherIds: const {},
          );
      return {
        UserRole.admin: ('77000000001', 'Admin123!'),
        UserRole.teacher: (teacherPhone, teacherPassword!),
        UserRole.student: (studentPhone, studentPassword!),
      };
    }

    late Map<UserRole, (String, String)> accounts;
    setUpAll(() async {
      if (skip == null) accounts = await prepareAccounts();
    });

    for (final role in UserRole.values) {
      testWidgets(
        '$role: ни одной ошибки на экранах',
        (tester) async {
          HttpOverrides.global = null;
          final (phone, password) = accounts[role]!;
          await tester.runAsync(() async {
            final result = await AuthService().login(
              phone: phone,
              password: password,
              role: role,
            );
            expect(result.user, isNotNull);
          });
          for (final (route, arguments) in routes[role]!) {
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pumpWidget(
              MaterialApp(
                key: ValueKey('$route-$arguments'),
                locale: const Locale('kk'),
                supportedLocales: const [Locale('kk')],
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                onGenerateInitialRoutes: (_) => [
                  AppRoutes.onGenerateRoute(
                    RouteSettings(name: route, arguments: arguments),
                  ),
                ],
                onGenerateRoute: AppRoutes.onGenerateRoute,
              ),
            );
            for (var i = 0; i < 12; i++) {
              await tester.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 150)),
              );
              await tester.pump();
            }
            final where = '$role $route';
            expect(find.byType(RoleDeniedScreen), findsNothing, reason: where);
            final errors = tester.widgetList<ErrorView>(find.byType(ErrorView));
            expect(
              errors.map((item) => '${item.error}'),
              isEmpty,
              reason: where,
            );
            expect(tester.takeException(), isNull, reason: where);
          }
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(minutes: 2));
        },
        skip: skip != null,
        timeout: const Timeout(Duration(minutes: 3)),
      );
    }
  });
}

const _onePixelPng =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M/wHwAEBgIApD5fRAAAAABJRU5ErkJggg==';
