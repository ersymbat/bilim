import 'package:latlong2/latlong.dart';

/// Мұғалімнің геолокация күйі. Сервер есептейді, бірақ қолданба ескірген
/// «Онлайн» күйін өзі де тексереді: желі үзілсе, жаңа күй келмеуі мүмкін.
enum TrackingStatus {
  online,
  noConnection,
  disabled;

  /// Сервердегі шекпен бірдей: соңғы координат осыдан ескі болса, «Байланыс жоқ».
  static const onlineWindow = Duration(minutes: 2);

  String get label => switch (this) {
    online => 'Онлайн',
    noConnection => 'Байланыс жоқ',
    disabled => 'Геолокация өшірулі',
  };

  static TrackingStatus fromApi(String? value) => switch (value) {
    'ONLINE' => online,
    'NO_CONNECTION' => noConnection,
    _ => disabled,
  };
}

class TeacherLocation {
  const TeacherLocation({
    required this.teacherId,
    required this.teacherName,
    required this.trackingEnabled,
    required this.serverStatus,
    this.avatarPath,
    this.latitude,
    this.longitude,
    this.accuracyMeters,
    this.deviceRecordedAt,
    this.receivedAt,
    this.lastActivityAt,
    this.startedAt,
    this.endedAt,
  });

  final String teacherId;
  final String teacherName;
  final String? avatarPath;
  final bool trackingEnabled;
  final TrackingStatus serverStatus;
  final double? latitude;
  final double? longitude;
  final double? accuracyMeters;
  final DateTime? deviceRecordedAt;
  final DateTime? receivedAt;
  final DateTime? lastActivityAt;
  final DateTime? startedAt;
  final DateTime? endedAt;

  LatLng? get point => latitude == null || longitude == null
      ? null
      : LatLng(latitude!, longitude!);

  /// Соңғы жаңарту уақыты: құрылғыдағы уақыт емес, сервер алған уақыт.
  DateTime? get lastUpdate => receivedAt ?? lastActivityAt;

  /// «Онлайн» тек координат шынымен жаңа болса. Ескі нүкте ешқашан
  /// қазіргі орын ретінде көрсетілмейді.
  TrackingStatus statusAt(DateTime now) {
    if (!trackingEnabled) return TrackingStatus.disabled;
    final device = deviceRecordedAt;
    final received = receivedAt;
    if (serverStatus == TrackingStatus.online &&
        device != null &&
        received != null &&
        now.difference(device) <= TrackingStatus.onlineWindow &&
        now.difference(received) <= TrackingStatus.onlineWindow) {
      return TrackingStatus.online;
    }
    return TrackingStatus.noConnection;
  }

  factory TeacherLocation.fromApi(Map<String, dynamic> json) => TeacherLocation(
    teacherId: json['teacherId'] as String,
    teacherName: json['teacherName'] as String? ?? '',
    avatarPath: json['avatarUrl'] as String?,
    trackingEnabled: json['trackingEnabled'] as bool? ?? false,
    serverStatus: TrackingStatus.fromApi(json['status'] as String?),
    latitude: (json['latitude'] as num?)?.toDouble(),
    longitude: (json['longitude'] as num?)?.toDouble(),
    accuracyMeters: (json['accuracyMeters'] as num?)?.toDouble(),
    deviceRecordedAt: _moment(json['deviceRecordedAt']),
    receivedAt: _moment(json['receivedAt']),
    lastActivityAt: _moment(json['lastActivityAt']),
    startedAt: _moment(json['startedAt']),
    endedAt: _moment(json['endedAt']),
  );
}

class LocationHistoryPoint {
  const LocationHistoryPoint({
    required this.point,
    required this.recordedAt,
    required this.accuracyMeters,
  });

  final LatLng point;
  final DateTime recordedAt;
  final double accuracyMeters;
}

class LocationHistorySession {
  const LocationHistorySession({
    required this.startedAt,
    required this.endedAt,
    required this.points,
  });

  final DateTime startedAt;
  final DateTime? endedAt;
  final List<LocationHistoryPoint> points;
}

class LocationHistory {
  const LocationHistory({
    required this.teacherId,
    required this.teacherName,
    required this.date,
    required this.sessions,
  });

  final String teacherId;
  final String teacherName;
  final DateTime date;
  final List<LocationHistorySession> sessions;

  List<LocationHistoryPoint> get allPoints => [
    for (final session in sessions) ...session.points,
  ];

  factory LocationHistory.fromApi(Map<String, dynamic> json) => LocationHistory(
    teacherId: json['teacherId'] as String,
    teacherName: json['teacherName'] as String? ?? '',
    date: DateTime.parse(json['date'] as String),
    sessions: [
      for (final session in json['sessions'] as List<dynamic>)
        LocationHistorySession(
          startedAt: _moment((session as Map<String, dynamic>)['startedAt'])!,
          endedAt: _moment(session['endedAt']),
          points: [
            for (final point in session['points'] as List<dynamic>)
              LocationHistoryPoint(
                point: LatLng(
                  ((point as Map<String, dynamic>)['latitude'] as num)
                      .toDouble(),
                  (point['longitude'] as num).toDouble(),
                ),
                recordedAt: _moment(point['deviceRecordedAt'])!,
                accuracyMeters: (point['accuracyMeters'] as num).toDouble(),
              ),
          ],
        ),
    ],
  );
}

DateTime? _moment(Object? value) =>
    value == null ? null : DateTime.parse(value as String).toLocal();
