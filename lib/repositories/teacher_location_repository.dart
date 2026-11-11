import '../core/network/api_client.dart';
import '../models/teacher_location.dart';
import 'api_helpers.dart';

/// Мұғалімнің геолокациясы. Құқықты сервер тексереді: мұғалім тек өз күйін
/// өзгертеді, ал барлық мұғалімнің орнын тек әкімші көреді.
class TeacherLocationRepository {
  TeacherLocationRepository({ApiClient? client})
    : _client = client ?? ApiClient.instance;

  final ApiClient _client;

  ApiClient get client => _client;

  // --- Мұғалім ---

  Future<TeacherLocation> ownStatus() async => TeacherLocation.fromApi(
    await _client.get('/teacher/location-tracking') as Json,
  );

  /// Жұмыс күнін бастау: сервер келісім уақытын жазады.
  Future<TeacherLocation> start() async => TeacherLocation.fromApi(
    await _client.post('/teacher/location-tracking/start') as Json,
  );

  Future<TeacherLocation> stop() async => TeacherLocation.fromApi(
    await _client.post('/teacher/location-tracking/stop') as Json,
  );

  Future<TeacherLocation> send({
    required double latitude,
    required double longitude,
    required double accuracyMeters,
    required DateTime recordedAt,
  }) async => TeacherLocation.fromApi(
    await _client.post(
      '/teacher/location-tracking/locations',
      body: {
        'latitude': latitude,
        'longitude': longitude,
        'accuracyMeters': accuracyMeters,
        'deviceRecordedAt': recordedAt.toUtc().toIso8601String(),
      },
    ) as Json,
  );

  // --- Әкімші ---

  Future<List<TeacherLocation>> all() async => [
    for (final json in await _client.get('/admin/teacher-locations') as List)
      TeacherLocation.fromApi(json as Json),
  ];

  Future<LocationHistory> history(String teacherId, DateTime date) async =>
      LocationHistory.fromApi(
        await _client.get(
          '/admin/teacher-locations/$teacherId/history',
          query: {'date': apiDate(date)},
        ) as Json,
      );
}
