import 'dart:async';

import '../core/network/api_client.dart';
import '../models/school_news.dart';
import '../services/data_events.dart';
import 'api_helpers.dart';

class NewsRepository {
  NewsRepository({ApiClient? client}) : _client = client ?? ApiClient.instance;

  final ApiClient _client;

  static SchoolNews _fromApi(Json json) => SchoolNews(
    id: json['id'] as String,
    title: json['title'] as String,
    body: json['body'] as String,
    publishedAt: momentOrNull(json['publishedAt'])!,
  );

  Future<List<SchoolNews>> getAll() async => [
    for (final item in await _client.getAllPages('/news')) _fromApi(item),
  ];

  Future<void> save(SchoolNews item) async {
    final body = {'title': item.title, 'body': item.body};
    if (item.id.isNotEmpty) {
      await _client.patch('/news/${item.id}', body: body);
    } else {
      await _client.post('/news', body: body);
    }
    DataEvents.changed();
  }

  Future<int> delete(String id) async {
    await _client.delete('/news/$id');
    DataEvents.changed();
    return 1;
  }
}
