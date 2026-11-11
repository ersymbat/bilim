import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../core/network/api_exception.dart';
import '../models/teacher_location.dart';
import '../repositories/teacher_location_repository.dart';

/// Геолокацияны неге жіберу мүмкін емес: экранда түсінікті хабар мен батырма.
enum TrackerIssue {
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,
  offline,
  sendFailed;

  String get message => switch (this) {
    serviceDisabled =>
      'Телефонда геолокация өшірулі. Оны баптаулардан қосыңыз.',
    permissionDenied =>
      'Қолданбаға геолокацияға рұқсат берілмеген. Жұмыс күнін бастағанда '
          'рұқсат беріңіз.',
    permissionDeniedForever =>
      'Геолокацияға рұқсат біржола өшірілген. Қолданба баптауларынан '
          '«Орын» рұқсатын қосыңыз.',
    offline =>
      'Интернет жоқ. Координаттар телефонда сақталып, байланыс қалпына '
          'келгенде жіберіледі.',
    sendFailed => 'Координаттарды жіберу мүмкін болмады. Қайталап көреміз.',
  };
}

/// Мұғалімнің жұмыс күнінде координаттарды серверге жібереді.
///
/// Батарея мен трафикті үнемдеу: жүргенде 15 м сайын, бірақ 10 секундтан жиі
/// емес; бір орында тұрғанда минутына бір рет жаңа нүкте алынады. Бірдей
/// координаттар әр секунд сайын жіберілмейді. Желі жоқ кезде нүктелер кезекте
/// сақталып, байланыс қалпына келгенде ретімен жіберіледі.
///
/// Android-та жіберу тұрақты хабарламасы бар foreground service арқылы жүреді:
/// қолданба жабық болса да жұмыс істейді, бірақ жүйе оны толық жауып тастаса
/// (мысалы, қолданбаны тізімнен сипап жапса), жіберу тоқтайды. iOS-та жүйе
/// фондағы жұмысты қатаң шектейді, сондықтан үздіксіз жіберуге кепілдік жоқ.
class TeacherLocationTracker extends ChangeNotifier {
  TeacherLocationTracker({TeacherLocationRepository? repository})
    : _repository = repository ?? TeacherLocationRepository();

  static final TeacherLocationTracker instance = TeacherLocationTracker();

  static const _minDistanceMeters = 15.0;
  static const _minSendInterval = Duration(seconds: 10);
  static const _stationaryInterval = Duration(seconds: 60);
  static const _maxQueued = 500;
  static const _maxAccuracyMeters = 150.0;

  final TeacherLocationRepository _repository;

  TeacherLocation? _serverState;
  StreamSubscription<Position>? _positions;
  StreamSubscription<ServiceStatus>? _serviceStatus;
  Timer? _timer;
  final List<Position> _queue = [];
  Position? _lastQueued;
  DateTime? _lastSentAt;
  DateTime? _lastFixAt;
  bool _flushing = false;
  bool _busy = false;
  TrackerIssue? _issue;

  /// Серверде жұмыс күні ашық па.
  TeacherLocation? get serverState => _serverState;
  bool get workdayOpen => _serverState?.trackingEnabled ?? false;

  /// Осы құрылғы қазір координат жіберіп тұр ма.
  bool get isStreaming => _positions != null;
  bool get busy => _busy;
  DateTime? get lastSentAt => _lastSentAt;
  int get queued => _queue.length;
  TrackerIssue? get issue => _issue;

  Future<void> refresh() async {
    _serverState = await _repository.ownStatus();
    notifyListeners();
  }

  /// Рұқсат, сервердегі жұмыс күні және координаттар ағыны.
  /// Рұқсат болмаса, сервердегі жұмыс күні ашылмайды.
  Future<void> startWorkday() => _guard(() async {
    if (!await _ensurePermission(request: true)) return;
    _serverState = await _repository.start();
    await _startStream();
  });

  /// Қолданба қайта ашылғанда: жұмыс күні серверде ашық, бірақ бұл құрылғы
  /// жібермей тұрса. Рұқсат сұралмайды, тек бар болса ғана жалғасады.
  Future<void> resumeIfOpen() async {
    if (isStreaming || _busy) return;
    try {
      await refresh();
      if (!workdayOpen) return;
      if (!await _ensurePermission(request: false)) return;
      await _startStream();
    } catch (error) {
      debugPrint('HomeLearn location resume: $error');
    }
  }

  Future<void> stopWorkday() => _guard(() async {
    await _stopStream();
    // Аяқтау алдында соңғы нүктелерді жіберіп көреміз: маршрут толық болсын.
    await _flush();
    _queue.clear();
    _serverState = await _repository.stop();
    _issue = null;
  });

  /// Шығу немесе профиль ауыстыру: басқа профильдің атынан жіберуге болмайды.
  Future<void> shutdownForSessionChange() async {
    if (!isStreaming && !workdayOpen) return;
    try {
      await stopWorkday();
    } catch (error) {
      debugPrint('HomeLearn location stop on sign-out: $error');
    }
    await _stopStream();
    _queue.clear();
    _serverState = null;
    _issue = null;
    notifyListeners();
  }

  Future<void> openLocationSettings() => Geolocator.openLocationSettings();

  Future<void> openAppSettings() => Geolocator.openAppSettings();

  Future<void> _guard(Future<void> Function() action) async {
    if (_busy) return;
    _busy = true;
    notifyListeners();
    try {
      await action();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> _ensurePermission({required bool request}) async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      _setIssue(TrackerIssue.serviceDisabled);
      return false;
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied && request) {
      permission = await Geolocator.requestPermission();
    }
    switch (permission) {
      case LocationPermission.denied:
        _setIssue(TrackerIssue.permissionDenied);
        return false;
      case LocationPermission.deniedForever:
        _setIssue(TrackerIssue.permissionDeniedForever);
        return false;
      case LocationPermission.whileInUse:
      case LocationPermission.always:
      case LocationPermission.unableToDetermine:
        _setIssue(null);
        return true;
    }
  }

  Future<void> _startStream() async {
    if (_positions != null) return;
    _positions = Geolocator.getPositionStream(locationSettings: _settings())
        .listen(
          _onPosition,
          onError: (Object error) {
            debugPrint('HomeLearn location stream: $error');
            _setIssue(
              error is LocationServiceDisabledException
                  ? TrackerIssue.serviceDisabled
                  : TrackerIssue.permissionDenied,
            );
          },
        );
    if (!kIsWeb) {
      _serviceStatus = Geolocator.getServiceStatusStream().listen((status) {
        _setIssue(
          status == ServiceStatus.disabled
              ? TrackerIssue.serviceDisabled
              : null,
        );
      }, onError: (_) {});
    }
    _timer = Timer.periodic(_minSendInterval, (_) => _tick());
    notifyListeners();
  }

  Future<void> _stopStream() async {
    _timer?.cancel();
    _timer = null;
    await _positions?.cancel();
    _positions = null;
    await _serviceStatus?.cancel();
    _serviceStatus = null;
    _lastQueued = null;
  }

  static LocationSettings _settings() {
    if (kIsWeb) {
      return const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 15,
      );
    }
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 15,
        intervalDuration: _minSendInterval,
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'HomeLearn: жұмыс күні ашық',
          notificationText:
              'Орныңыз әкімшіге көрінеді. Тоқтату үшін қолданбада '
              '«Жұмыс күнін аяқтау» батырмасын басыңыз.',
          notificationChannelName: 'Жұмыс күнінің геолокациясы',
          enableWakeLock: true,
          setOngoing: true,
        ),
      ),
      TargetPlatform.iOS || TargetPlatform.macOS => AppleSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 15,
        activityType: ActivityType.otherNavigation,
        pauseLocationUpdatesAutomatically: true,
        showBackgroundLocationIndicator: true,
        allowBackgroundLocationUpdates: true,
      ),
      _ => const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 15,
      ),
    };
  }

  void _onPosition(Position position) {
    _lastFixAt = DateTime.now();
    if (_issue == TrackerIssue.serviceDisabled ||
        _issue == TrackerIssue.permissionDenied) {
      _setIssue(null);
    }
    final previous = _lastQueued;
    if (previous != null) {
      // Нашар нүкте маркерді секіртеді: жақында жақсы нүкте болса, өткіземіз.
      final recentGood =
          position.timestamp.difference(previous.timestamp) <
          _stationaryInterval;
      if (position.accuracy > _maxAccuracyMeters && recentGood) return;
      final moved = Geolocator.distanceBetween(
        previous.latitude,
        previous.longitude,
        position.latitude,
        position.longitude,
      );
      if (moved < _minDistanceMeters && recentGood) return;
    }
    _lastQueued = position;
    _queue.add(position);
    if (_queue.length > _maxQueued) _queue.removeAt(0);
    final last = _lastSentAt;
    if (last == null || DateTime.now().difference(last) >= _minSendInterval) {
      unawaited(_flush());
    }
  }

  /// Әр 10 секунд: кезекті жібереді, ал ұзақ қозғалыс болмаса, жаңа нүкте
  /// сұрайды. Ескі нүкте жаңа уақытпен жіберілмейді: бұл жалған орын болар еді.
  Future<void> _tick() async {
    final lastFix = _lastFixAt;
    if (lastFix == null ||
        DateTime.now().difference(lastFix) >= _stationaryInterval) {
      try {
        final position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 20),
          ),
        );
        if (isStreaming) {
          _lastQueued = null;
          _onPosition(position);
        }
      } catch (error) {
        debugPrint('HomeLearn location heartbeat: $error');
      }
    }
    await _flush();
  }

  Future<void> _flush() async {
    if (_flushing || _queue.isEmpty) return;
    _flushing = true;
    try {
      while (_queue.isNotEmpty) {
        final position = _queue.first;
        _serverState = await _repository.send(
          latitude: position.latitude,
          longitude: position.longitude,
          accuracyMeters: position.accuracy.clamp(0, 10000).toDouble(),
          recordedAt: position.timestamp,
        );
        _queue.removeAt(0);
        _lastSentAt = DateTime.now();
      }
      if (_issue == TrackerIssue.offline || _issue == TrackerIssue.sendFailed) {
        _issue = null;
      }
    } on NetworkException {
      _issue = TrackerIssue.offline;
    } on ApiException catch (error) {
      if (error.code == 'LOCATION_TRACKING_NOT_ENABLED' ||
          error.statusCode == 401 ||
          error.statusCode == 403) {
        // Жұмыс күні басқа жерде жабылды немесе сессия аяқталды.
        await _stopStream();
        _queue.clear();
        _serverState = null;
        unawaited(refresh().catchError((_) {}));
      } else if (error.statusCode == 400) {
        // Сервер қабылдамайтын нүкте (мысалы, құрылғы уақыты қате): тастаймыз.
        if (_queue.isNotEmpty) _queue.removeAt(0);
      } else {
        _issue = TrackerIssue.sendFailed;
      }
    } finally {
      _flushing = false;
      notifyListeners();
    }
  }

  void _setIssue(TrackerIssue? value) {
    if (_issue == value) return;
    _issue = value;
    notifyListeners();
  }
}
