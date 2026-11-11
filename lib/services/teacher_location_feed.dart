import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../models/teacher_location.dart';
import '../repositories/teacher_location_repository.dart';

enum FeedState {
  connecting,

  /// WebSocket ашық: жаңа координаттар бірден келеді.
  live,

  /// Байланыс үзілді, қайта қосылып жатыр.
  reconnecting,

  /// Браузерде WebSocket-ке токен беру мүмкін емес: 15 секунд сайын сұраймыз.
  polling;

  String get label => switch (this) {
    connecting => 'Қосылуда…',
    live => 'Тікелей эфир',
    reconnecting => 'Байланыс жоқ, қайта қосылуда…',
    polling => '15 секунд сайын жаңарады',
  };
}

/// Әкімшіге арналған мұғалімдер орнының ағыны. Алдымен REST арқылы толық
/// тізім алынады, содан кейін өзгерістер WebSocket арқылы келеді: сервер әр
/// секунд сайын сұралмайды.
class TeacherLocationFeed extends ChangeNotifier {
  TeacherLocationFeed({TeacherLocationRepository? repository})
    : _repository = repository ?? TeacherLocationRepository();

  static const _path = '/ws/v1/admin/teacher-locations';
  static const _pollInterval = Duration(seconds: 15);

  /// «Онлайн» күйі уақыт өте ескіреді: жаңа хабар келмесе де қайта сызамыз.
  static const _clockInterval = Duration(seconds: 15);

  final TeacherLocationRepository _repository;
  final Map<String, TeacherLocation> _items = {};

  WebSocket? _socket;
  Timer? _retry;
  Timer? _poll;
  Timer? _clock;
  int _attempt = 0;
  bool _disposed = false;
  FeedState _state = FeedState.connecting;
  Object? _error;
  bool _loaded = false;

  List<TeacherLocation> get teachers {
    final list = _items.values.toList()
      ..sort((a, b) => a.teacherName.compareTo(b.teacherName));
    return list;
  }

  TeacherLocation? byId(String id) => _items[id];
  FeedState get state => _state;
  Object? get error => _error;
  bool get loaded => _loaded;

  Future<void> start() async {
    _clock = Timer.periodic(_clockInterval, (_) => _notify());
    await reload();
    if (kIsWeb) {
      _state = FeedState.polling;
      _poll = Timer.periodic(_pollInterval, (_) => reload());
      _notify();
      return;
    }
    unawaited(_connect());
  }

  Future<void> reload() async {
    try {
      final list = await _repository.all();
      _items
        ..clear()
        ..addEntries(list.map((item) => MapEntry(item.teacherId, item)));
      _error = null;
      _loaded = true;
    } catch (error) {
      _error = error;
    }
    _notify();
  }

  Future<void> _connect() async {
    if (_disposed) return;
    try {
      // REST сұрауы мерзімі өткен токенді жаңартады, сондықтан алдымен тізім.
      await _repository.all().then((list) {
        for (final item in list) {
          _items[item.teacherId] = item;
        }
        _loaded = true;
        _error = null;
      });
      final token = await _repository.client.currentAccessToken();
      if (token == null || _disposed) return;
      final socket = await WebSocket.connect(
        _repository.client.webSocketUri(_path).toString(),
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 15));
      if (_disposed) {
        await socket.close();
        return;
      }
      socket.pingInterval = const Duration(seconds: 25);
      _socket = socket;
      _attempt = 0;
      _state = FeedState.live;
      _notify();
      socket.listen(
        _onMessage,
        onDone: _scheduleReconnect,
        onError: (Object _) => _scheduleReconnect(),
        cancelOnError: true,
      );
    } catch (error) {
      debugPrint('HomeLearn location feed: $error');
      _scheduleReconnect();
    }
  }

  void _onMessage(dynamic data) {
    if (data is! String) return;
    try {
      final location = TeacherLocation.fromApi(
        jsonDecode(data) as Map<String, dynamic>,
      );
      _items[location.teacherId] = location;
      _notify();
    } catch (error) {
      debugPrint('HomeLearn location message: $error');
    }
  }

  void _scheduleReconnect() {
    if (_disposed) return;
    _socket = null;
    _state = FeedState.reconnecting;
    _notify();
    _retry?.cancel();
    final seconds = math.min(30, 1 << math.min(_attempt, 5));
    _attempt++;
    _retry = Timer(Duration(seconds: seconds), _connect);
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _retry?.cancel();
    _poll?.cancel();
    _clock?.cancel();
    unawaited(_socket?.close());
    super.dispose();
  }
}
