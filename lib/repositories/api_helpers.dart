import '../core/network/api_client.dart';
import '../core/network/api_exception.dart';
import '../models/app_user.dart';
import '../models/assignment.dart';
import '../models/home_visit.dart';
import '../models/lesson.dart';
import '../models/school_news.dart';
import '../models/study_material.dart';
import '../models/school_structure.dart';
import '../models/student.dart';
import '../models/teacher.dart';
import '../services/auth_session.dart';

/// Серверден келген JSON және қолданба модельдері арасындағы жалғыз аудармашы.
typedef Json = Map<String, dynamic>;

String apiDate(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-'
    '${value.month.toString().padLeft(2, '0')}-'
    '${value.day.toString().padLeft(2, '0')}';

DateTime? momentOrNull(Object? value) =>
    value == null ? null : DateTime.parse(value as String).toLocal();

Student studentFromApi(Json json) => Student(
  id: json['id'] as String,
  fullName: json['fullName'] as String,
  school: json['school'] as String? ?? '',
  className: json['className'] as String? ?? '',
  curatorName: json['curatorName'] as String? ?? '',
  educationForm: json['educationForm'] as String? ?? '',
  healthStatus: json['healthStatus'] as String? ?? '',
  attendancePercentage: (json['attendancePercentage'] as num?)?.toInt() ?? 0,
  academicPerformance: json['academicPerformance'] as String? ?? '',
  homeAddress: json['homeAddress'] as String? ?? '',
  latitude: (json['latitude'] as num?)?.toDouble(),
  longitude: (json['longitude'] as num?)?.toDouble(),
  classId: json['classId'] as String?,
  accountPhone: json['phone'] as String?,
  avatarPath: json['avatarUrl'] as String?,
);

Teacher teacherFromApi(Json json) {
  final subjects = json['subjects'] as List<dynamic>? ?? const [];
  final phone = json['phone'] as String?;
  return Teacher(
    id: json['id'] as String,
    fullName: json['fullName'] as String,
    position: json['position'] as String? ?? '',
    workingHours: json['workingHours'] as String? ?? '',
    consultationHours: json['consultationHours'] as String? ?? '',
    subject: subjects.map((item) => (item as Json)['name']).join(', '),
    subjects: [for (final item in subjects) subjectFromApi(item as Json)],
    phone: phone,
    email: json['email'] as String?,
    accountPhone: phone,
    avatarPath: json['avatarUrl'] as String?,
  );
}

SchoolClass classFromApi(Json json) => SchoolClass(
  id: json['id'] as String,
  name: json['name'] as String,
  curatorAccountId: json['curatorUserId'] as String?,
  curatorName: json['curatorName'] as String? ?? '',
  studentCount: (json['studentCount'] as num?)?.toInt() ?? 0,
);

Subject subjectFromApi(Json json) =>
    Subject(id: json['id'] as String, name: json['name'] as String);

Lesson lessonFromApi(Json json) => Lesson(
  id: json['id'] as String,
  date: DateTime.parse(json['date'] as String),
  startTime: json['startTime'] as String,
  endTime: json['endTime'] as String,
  subject: json['subject'] as String,
  iconType: json['iconType'] as String,
  studentId: json['studentId'] as String?,
  studentName: json['studentName'] as String?,
  teacherId: json['teacherId'] as String?,
  teacherName: json['teacherName'] as String?,
  topic: json['topic'] as String? ?? '',
  lessonFormat: json['lessonFormat'] as String? ?? '',
  status: LessonStatus.fromApi(json['status'] as String?),
  comment: json['comment'] as String?,
  classId: json['classId'] as String?,
  className: json['className'] as String?,
  seriesId: json['seriesId'] as String?,
);

StudyMaterial materialFromApi(Json json) => StudyMaterial(
  id: json['id'] as String,
  subject: json['subject'] as String,
  title: json['title'] as String,
  description: json['description'] as String,
  materialType: json['materialType'] as String,
  createdAt: momentOrNull(json['createdAt'])!,
  updatedAt: momentOrNull(json['updatedAt']),
  teacherId: json['teacherId'] as String?,
  teacherName: json['teacherName'] as String?,
  classId: json['classId'] as String?,
  className: json['className'] as String?,
  wholeSchool: json['wholeSchool'] as bool? ?? false,
  legacy: json['legacy'] as bool? ?? false,
);

SchoolNews newsFromApi(Json json) => SchoolNews(
  id: json['id'] as String,
  title: json['title'] as String,
  body: json['body'] as String,
  status: NewsStatus.fromApi(json['status'] as String?),
  authorName: json['authorName'] as String?,
  createdAt: momentOrNull(json['createdAt']),
  updatedAt: momentOrNull(json['updatedAt']),
  publishedAt: momentOrNull(json['publishedAt']),
  attachments: [
    for (final item
        in (json['attachments'] as List<dynamic>? ?? const []).cast<Json>())
      NewsAttachment(
        id: item['id'] as String,
        fileName: item['fileName'] as String,
        url: item['url'] as String,
      ),
  ],
);

Assignment assignmentFromApi(Json json) => Assignment(
  id: json['assignmentId'] as String,
  subject: json['subject'] as String,
  subjectId: json['subjectId'] as String?,
  title: json['title'] as String,
  description: json['description'] as String? ?? '',
  dueDate: DateTime.parse(json['dueDate'] as String),
  status: switch (json['status'] as String) {
    'SUBMITTED' => AssignmentStatus.submitted,
    'GRADED' => AssignmentStatus.completed,
    'RETURNED' => AssignmentStatus.inProgress,
    _ => AssignmentStatus.newTask,
  },
  iconType: json['iconType'] as String,
  studentId: json['studentId'] as String?,
  studentName: json['studentName'] as String?,
  teacherId: json['teacherId'] as String?,
  teacherName: json['teacherName'] as String?,
  issuedAt: momentOrNull(json['issuedAt']),
  grade: (json['grade'] as num?)?.toInt(),
  teacherComment: json['teacherComment'] as String?,
  studentAnswer: json['studentAnswer'] as String?,
);

HomeVisitStatus visitStatusFromApi(String value) => switch (value) {
  'PLANNED' => HomeVisitStatus.planned,
  'ON_THE_WAY' => HomeVisitStatus.onTheWay,
  'ARRIVED' => HomeVisitStatus.arrived,
  'COMPLETED' => HomeVisitStatus.completed,
  'NOT_HELD' => HomeVisitStatus.notHeld,
  'CANCELLED' => HomeVisitStatus.cancelled,
  _ => throw FormatException('Белгісіз бару мәртебесі: $value'),
};

String visitStatusToApi(HomeVisitStatus value) => switch (value) {
  HomeVisitStatus.planned => 'PLANNED',
  HomeVisitStatus.onTheWay => 'ON_THE_WAY',
  HomeVisitStatus.arrived => 'ARRIVED',
  HomeVisitStatus.completed => 'COMPLETED',
  HomeVisitStatus.notHeld => 'NOT_HELD',
  HomeVisitStatus.cancelled => 'CANCELLED',
};

HomeVisit visitFromApi(Json json) {
  final departed = momentOrNull(json['departedAt']);
  final arrived = momentOrNull(json['arrivedAt']);
  final left = momentOrNull(json['leftAt']);
  return HomeVisit(
    id: json['id'] as String,
    lessonId: json['lessonId'] as String?,
    studentId: json['studentId'] as String,
    studentName: json['studentName'] as String,
    teacherId: json['teacherId'] as String,
    teacherName: json['teacherName'] as String,
    scheduledDate: DateTime.parse(json['date'] as String),
    scheduledStartTime: json['startTime'] as String,
    scheduledEndTime: json['endTime'] as String,
    address: json['address'] as String,
    latitude: (json['latitude'] as num?)?.toDouble(),
    longitude: (json['longitude'] as num?)?.toDouble(),
    status: visitStatusFromApi(json['status'] as String),
    departedAt: departed,
    arrivedAt: arrived,
    leftAt: left,
    comment: json['comment'] as String?,
    outcomeReason: json['outcomeReason'] as String?,
    arrivalVerification: (json['arrivalVerification'] as String?)
        ?.toLowerCase(),
    arrivalDistanceM: (json['arrivalDistanceM'] as num?)?.toDouble(),
    updatedAt: left ?? arrived ?? departed ?? DateTime.now(),
  );
}

/// Формалар пәнді атауымен таңдайды, ал сервер идентификаторын сұрайды.
/// Мұғалімге тек өз пәндері ашық.
Future<String> subjectIdByName(ApiClient client, String name) async {
  final subjects = await subjectsForCurrentUser(client);
  final wanted = name.trim().toLowerCase();
  for (final subject in subjects) {
    if (subject.name.toLowerCase() == wanted) return subject.id;
  }
  throw StateError('«$name» пәні табылмады. Алдымен пәнді қосыңыз.');
}

Future<List<Subject>> subjectsForCurrentUser(ApiClient client) async {
  if (AuthSession.current?.role == UserRole.teacher) {
    final me = await client.get('/me') as Json;
    return (me['subjects'] as List<dynamic>)
        .cast<Json>()
        .map(subjectFromApi)
        .toList();
  }
  return (await client.get('/admin/subjects') as List<dynamic>)
      .cast<Json>()
      .map(subjectFromApi)
      .toList();
}

/// 404 бұл жерде қате емес: нысан жоқ немесе бұл пайдаланушыға жабық.
Future<T?> orNullIfMissing<T>(Future<T> Function() request) async {
  try {
    return await request();
  } on ApiException catch (error) {
    if (error.statusCode == 404) return null;
    rethrow;
  }
}
