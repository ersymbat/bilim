import 'dart:async';

import '../core/network/api_client.dart';
import '../models/school_news.dart';
import '../services/data_events.dart';
import 'api_helpers.dart';

class NewsRepository {
  NewsRepository({ApiClient? client}) : _client = client ?? ApiClient.instance;

  final ApiClient _client;

  /// Оқушы мен мұғалімге сервер тек жарияланғанын береді, мәртебе сүзгісі әкімшіге.
  Future<List<SchoolNews>> getAll({NewsStatus? status, String? sort}) async => [
    for (final item in await _client.getAllPages(
      '/news',
      query: {'status': ?status?.apiValue, 'sort': ?sort},
    ))
      newsFromApi(item),
  ];

  /// Соңғы жарияланғандар, басты бет үшін.
  Future<List<SchoolNews>> latest({int count = 3}) async {
    final page = await _client.get('/news', query: {'size': '$count'}) as Json;
    return [
      for (final item in (page['items'] as List<dynamic>).cast<Json>())
        if (NewsStatus.fromApi(item['status'] as String?) ==
            NewsStatus.published)
          newsFromApi(item),
    ];
  }

  Future<SchoolNews> create({
    required String title,
    required String body,
    required bool publish,
  }) async {
    final data = await _client.post(
      '/news',
      body: {
        'title': title,
        'body': body,
        'status': publish ? 'PUBLISHED' : 'DRAFT',
      },
    ) as Json;
    DataEvents.changed();
    return newsFromApi(data);
  }

  Future<void> update(
    String id, {
    required String title,
    required String body,
  }) async {
    await _client.patch('/news/$id', body: {'title': title, 'body': body});
    DataEvents.changed();
  }

  /// Бұрынғы экрандар үшін: бос идентификатор жасайды, бары өзгертеді.
  Future<void> save(SchoolNews item) => item.id.isEmpty
      ? create(title: item.title, body: item.body, publish: true)
      : update(item.id, title: item.title, body: item.body);

  Future<void> publish(String id) async {
    await _client.post('/news/$id/publish');
    DataEvents.changed();
  }

  Future<void> unpublish(String id) async {
    await _client.post('/news/$id/unpublish');
    DataEvents.changed();
  }

  Future<void> addPhoto(String id, String filePath) async {
    await _client.postFile(
      '/news/$id/attachments',
      field: 'file',
      filePath: filePath,
    );
    DataEvents.changed();
  }

  Future<void> removePhoto(String id, String attachmentId) async {
    await _client.delete('/news/$id/attachments/$attachmentId');
    DataEvents.changed();
  }

  Future<int> delete(String id) async {
    await _client.delete('/news/$id');
    DataEvents.changed();
    return 1;
  }
}
