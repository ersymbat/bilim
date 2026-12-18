import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/network/api_client.dart';
import '../core/network/api_exception.dart';
import '../models/notification_item.dart';
import '../services/offline_cache.dart';
import 'api_helpers.dart';

class NotificationRepository extends ChangeNotifier {
  NotificationRepository({ApiClient? client, OfflineCache? cache})
    : _client = client ?? ApiClient.instance,
      _cache = cache {
    final cached = cache?.readJson(_cacheKey);
    if (cached is List) {
      _serverItems = [
        for (final item in cached.whereType<Map>())
          NotificationItem.fromJson(Map<String, dynamic>.from(item)),
      ];
    }
  }

  /// Белгіше үшін жаңа хабарландырулардың бірінші беті жеткілікті.
  static const _pageSize = '100';

  final ApiClient _client;
  final OfflineCache? _cache;
  static const _cacheKey = 'homelearn.notifications';
  List<NotificationItem> _serverItems = const [];
  Object? _loadError;

  List<NotificationItem> get items => List.unmodifiable(_serverItems);

  int get unreadCount => _serverItems.where((item) => !item.isRead).length;

  Object? get loadError => _loadError;

  /// Сәтсіздік негізгі экранды жаппайды: хабарландырулар бөлімінде ғана
  /// қате мен «Қайталау» көрсетіледі.
  Future<void> load() async {
    try {
      final page = await _client.get(
        '/notifications',
        query: {'size': _pageSize},
      ) as Json;
      _serverItems = [
        for (final json in (page['items'] as List<dynamic>).cast<Json>())
          _fromApi(json),
      ];
      await _cache?.writeJson(
        _cacheKey,
        _serverItems.map((item) => item.toJson()).toList(growable: false),
      );
      _loadError = null;
    } on ApiException catch (error) {
      _loadError = error;
    } on NetworkException catch (error) {
      _loadError = error;
    }
    notifyListeners();
  }

  /// Экрандағы сүзгі үшін: белгішенің тізімін өзгертпейді.
  Future<List<NotificationItem>> fetch({
    bool unread = false,
    String? sort,
  }) async => [
    for (final json in await _client.getAllPages(
      '/notifications',
      query: {if (unread) 'unread': 'true', 'sort': ?sort},
    ))
      _fromApi(json),
  ];

  static NotificationItem _fromApi(Json json) => NotificationItem(
    id: json['id'] as String,
    title: json['title'] as String,
    body: json['body'] as String,
    timestamp: momentOrNull(json['createdAt'])!,
    type: json['type'] as String,
    isRead: json['read'] as bool,
    relatedId: json['relatedId'] as String?,
  );

  Future<void> markRead(String id) async {
    await _client.post('/notifications/$id/read');
    await load();
  }
}
