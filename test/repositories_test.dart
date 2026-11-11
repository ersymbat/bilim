import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:home_learn/core/network/api_client.dart';
import 'package:home_learn/core/network/token_store.dart';
import 'package:home_learn/models/app_user.dart';
import 'package:home_learn/models/assignment.dart';
import 'package:home_learn/models/home_visit.dart';
import 'package:home_learn/models/lesson_series.dart';
import 'package:home_learn/models/school_structure.dart';
import 'package:home_learn/models/school_news.dart';
import 'package:home_learn/models/student.dart';
import 'package:home_learn/models/teacher.dart';
import 'package:home_learn/repositories/api_helpers.dart';
import 'package:home_learn/repositories/assignment_repository.dart';
import 'package:home_learn/repositories/home_visit_repository.dart';
import 'package:home_learn/repositories/lesson_series_repository.dart';
import 'package:home_learn/repositories/message_repository.dart';
import 'package:home_learn/repositories/news_repository.dart';
import 'package:home_learn/repositories/parent_meeting_repository.dart';
import 'package:home_learn/repositories/student_repository.dart';
import 'package:home_learn/repositories/teacher_repository.dart';
import 'package:home_learn/services/auth_session.dart';

class _Tokens implements TokenStore {
  AuthTokens? tokens = const AuthTokens(accessToken: 'a', refreshToken: 'r');
  @override
  Future<AuthTokens?> read() async => tokens;
  @override
  Future<void> write(AuthTokens value) async => tokens = value;
  @override
  Future<void> clear() async => tokens = null;
}

/// Сұрауларды жазып алады да, берілген жауапты қайтарады.
(ApiClient, List<http.Request>) _client([Object? answer = const {}]) {
  final seen = <http.Request>[];
  final client = ApiClient(
    baseUrl: 'http://server',
    tokens: _Tokens(),
    client: MockClient((request) async {
      seen.add(request);
      return http.Response.bytes(utf8.encode(jsonEncode(answer)), 200);
    }),
  );
  return (client, seen);
}

const _admin = AppUser(
  id: 'a1',
  fullName: 'Әкімші',
  phone: '7',
  role: UserRole.admin,
);

void main() {
  tearDown(AuthSession.clear);

  test('бос идентификатор жасайды, бары өзгертеді', () async {
    final (client, seen) = _client({
      'id': 'n1',
      'title': 'Т',
      'body': 'М',
      'status': 'PUBLISHED',
      'attachments': <Object>[],
    });
    final news = NewsRepository(client: client);
    SchoolNews item(String id) =>
        SchoolNews(id: id, title: 'Т', body: 'М', publishedAt: DateTime(2026));

    await news.save(item(''));
    await news.save(item('n1'));

    expect(seen.map((r) => '${r.method} ${r.url.path}'), [
      'POST /api/v1/news',
      'PATCH /api/v1/news/n1',
    ]);
  });

  test('жұмыс екі идентификатормен сұралады', () async {
    final (client, seen) = _client(_work);
    final assignments = AssignmentRepository(client: client);

    final work = await assignments.getByIdFor(_admin, 'as1', studentId: 's1');

    expect(seen.single.url.path, '/api/v1/assignments/as1/students/s1');
    expect(work?.status, AssignmentStatus.inProgress);
    expect(work?.grade, 95);
  });

  test('жұмыс мәртебелері серверден дұрыс аударылады', () {
    AssignmentStatus status(String value) =>
        assignmentFromApi({..._work, 'status': value}).status;
    expect(status('NEW'), AssignmentStatus.newTask);
    expect(status('RETURNED'), AssignmentStatus.inProgress);
    expect(status('SUBMITTED'), AssignmentStatus.submitted);
    expect(status('GRADED'), AssignmentStatus.completed);
  });

  test('қайтару сұрауында баға болмайды', () async {
    final (client, seen) = _client();

    await AssignmentRepository(client: client).review(
      assignmentId: 'as1',
      teacherId: 't1',
      studentId: 's1',
      comment: 'Толықтыр',
    );

    expect(seen.single.url.path, '/api/v1/assignments/as1/students/s1/review');
    expect(jsonDecode(seen.single.body), {
      'action': 'RETURN',
      'comment': 'Толықтыр',
    });
  });

  test('GPS белгісі қашықтықты емес, координатты жібереді', () async {
    final (client, seen) = _client();

    await HomeVisitRepository(client: client).markArrived(
      'v1',
      verification: 'gps',
      distanceM: 1,
      latitude: 43.2,
      longitude: 76.9,
    );

    expect(jsonDecode(seen.single.body), {
      'verification': 'GPS',
      'latitude': 43.2,
      'longitude': 76.9,
    });
  });

  test('координатасыз бару тек мекенжаймен жіберіледі', () async {
    http.Request? created;
    final client = ApiClient(
      baseUrl: 'http://server',
      tokens: _Tokens(),
      client: MockClient((request) async {
        if (request.method == 'GET') {
          return http.Response.bytes(
            utf8.encode(
              jsonEncode([
                {'id': 'sub1', 'name': 'Алгебра'},
              ]),
            ),
            200,
          );
        }
        created = request;
        return http.Response(jsonEncode({'id': 'v1'}), 201);
      }),
    );
    AuthSession.setUser(_admin);
    const student = Student(
      id: 's1',
      fullName: 'Әлихан',
      school: '',
      className: '',
      curatorName: '',
      educationForm: '',
      healthStatus: '',
      attendancePercentage: 0,
      academicPerformance: '',
    );
    const teacher = Teacher(
      id: 't1',
      fullName: 'Айдос',
      position: '',
      workingHours: '',
    );

    await HomeVisitRepository(client: client).create(
      student: student,
      teacher: teacher,
      date: DateTime(2031, 6, 10),
      startTime: '16:00',
      endTime: '17:00',
      address: ' Алматы, Абай 10 ',
      subject: 'Алгебра',
    );

    final body = jsonDecode(created!.body) as Map<String, dynamic>;
    expect(body['address'], 'Алматы, Абай 10');
    expect(body['subjectId'], 'sub1');
    expect(body.containsKey('latitude'), isFalse);
    expect(body.containsKey('longitude'), isFalse);
  });

  test('оқушы мен мұғалімге бөтен сүзгі жіберілмейді', () async {
    final page = {'items': <Object>[], 'totalPages': 0};
    for (final (role, expected) in [
      (UserRole.teacher, false),
      (UserRole.admin, true),
    ]) {
      final (client, seen) = _client(page);
      AuthSession.setUser(
        AppUser(id: 'u', fullName: 'А', phone: '7', role: role),
      );

      await HomeVisitRepository(client: client)
          .getVisits(teacherId: 't1', status: HomeVisitStatus.onTheWay);

      final query = seen.single.url.queryParameters;
      expect(query.containsKey('teacherId'), expected);
      expect(query['status'], 'ON_THE_WAY');
    }
  });

  test('сүзгі мен сұрыптау серверге параметр болып кетеді', () async {
    final page = {'items': <Object>[], 'totalPages': 0};
    AuthSession.setUser(_admin);
    final (client, seen) = _client(page);

    await TeacherRepository(client: client)
        .getAll(subjectId: 'math', sort: 'name_desc');
    await StudentRepository(client: client)
        .getAll(classId: 'c1', sort: 'class');
    await AssignmentRepository(client: client)
        .getVisibleTo(_admin, subjectId: 'math', sort: 'due_desc');
    await ParentMeetingRepository(client: client)
        .getAll(when: 'past', sort: 'date_asc');
    await LessonSeriesRepository(client: client)
        .list(subjectId: 'math', sort: 'student');

    final queries = [for (final item in seen) item.url.queryParameters];
    expect(queries[0], containsPair('subjectId', 'math'));
    expect(queries[0], containsPair('sort', 'name_desc'));
    expect(queries[1], containsPair('classId', 'c1'));
    expect(queries[1], containsPair('sort', 'class'));
    expect(queries[2], containsPair('subjectId', 'math'));
    expect(queries[2], containsPair('sort', 'due_desc'));
    expect(queries[3], containsPair('when', 'past'));
    expect(queries[4], containsPair('sort', 'student'));

    // Әдепкі мән жіберілмейді: тәртіпті сервер өзі таңдайды.
    seen.clear();
    await ParentMeetingRepository(client: client).getAll();
    expect(seen.single.url.queryParameters.containsKey('sort'), isFalse);
  });

  test('мұғалім тек өз пәндерін ұсынады', () {
    const math = Subject(id: 'm', name: 'Математика');
    const physics = Subject(id: 'p', name: 'Физика');
    final teacher = teacherFromApi({
      'id': 't',
      'fullName': 'Айдос',
      'subjects': [
        {'id': 'm', 'name': 'Математика'},
      ],
    });
    expect(teacher.teaches('m'), isTrue);
    expect(teacher.teaches('p'), isFalse);
    expect(teacher.ownSubjects([math, physics]).map((s) => s.id), ['m']);
  });

  test('хабарлама тек алушыны жібереді, жіберушіні токен анықтайды', () async {
    final (client, seen) = _client();

    await MessageRepository(client: client).send(
      text: ' Сәлем ',
      teacherId: 't1',
      studentId: 's1',
      fromStudent: true,
    );

    expect(jsonDecode(seen.single.body), {
      'recipientId': 't1',
      'body': 'Сәлем',
    });
  });

  test('кесте қиылысы түсінікті қатеге айналады', () async {
    final client = ApiClient(
      baseUrl: 'http://server',
      tokens: _Tokens(),
      client: MockClient(
        (_) async => http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'code': 'SERIES_CONFLICTS',
              'message': 'Қиылыс',
              'conflicts': [
                {
                  'date': '2031-03-05',
                  'studentName': 'Әлихан',
                  'kind': 'STUDENT',
                },
                {'date': '2031-03-07', 'kind': 'TEACHER'},
              ],
            }),
          ),
          409,
        ),
      ),
    );

    await expectLater(
      LessonSeriesRepository(client: client).create(
        studentIds: ['s1'],
        teacherId: 't1',
        subjectId: 'sub1',
        startDate: DateTime(2031, 3, 3),
        endDate: DateTime(2031, 3, 31),
        weekdays: {3, 5},
        startTime: '15:00',
        durationMinutes: 45,
      ),
      throwsA(
        isA<SeriesConflictException>()
            .having((e) => e.conflicts.length, 'count', 2)
            .having(
              (e) => e.conflicts.last.kind,
              'kind',
              SeriesConflictKind.teacher,
            )
            .having(
              (e) => e.conflicts.first.date,
              'date',
              DateTime(2031, 3, 5),
            ),
      ),
    );
  });

  test('барлық беттер жиналады', () async {
    final pages = <String>[];
    final client = ApiClient(
      baseUrl: 'http://server',
      tokens: _Tokens(),
      client: MockClient((request) async {
        final page = request.url.queryParameters['page']!;
        pages.add(page);
        return http.Response(
          jsonEncode({
            'items': [
              {'n': page},
            ],
            'totalPages': 3,
          }),
          200,
        );
      }),
    );

    expect(await client.getAllPages('/x'), hasLength(3));
    expect(pages, ['0', '1', '2']);
  });
}

const _work = <String, dynamic>{
  'assignmentId': 'as1',
  'studentId': 's1',
  'studentName': 'Әлихан',
  'teacherId': 't1',
  'teacherName': 'Айдос',
  'subject': 'Алгебра',
  'iconType': 'math',
  'title': 'Теңдеу',
  'description': '№ 45',
  'dueDate': '2026-11-05',
  'issuedAt': '2026-10-29T05:00:00Z',
  'status': 'RETURNED',
  'grade': 95,
};
