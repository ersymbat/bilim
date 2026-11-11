import 'dart:async';

import '../core/network/api_client.dart';
import '../models/parent_meeting.dart';
import '../services/data_events.dart';
import 'api_helpers.dart';

class ParentMeetingRepository {
  ParentMeetingRepository({ApiClient? client})
    : _client = client ?? ApiClient.instance;

  final ApiClient _client;

  /// [when]: `upcoming`, `past` немесе null (барлығы). Сүзгі мен тәртіп серверде.
  Future<List<ParentMeeting>> getAll({String? when, String? sort}) async => [
    for (final json in await _client.getAllPages(
      '/meetings',
      query: {'when': ?when, 'sort': ?sort},
    ))
      ParentMeeting(
        id: json['id'] as String,
        title: json['title'] as String,
        description: json['description'] as String? ?? '',
        date: DateTime.parse(json['date'] as String),
        startTime: json['startTime'] as String,
        location: json['location'] as String? ?? '',
        createdAt: momentOrNull(json['createdAt'])!,
      ),
  ];

  /// Хабарландыруды сервер өзі жасайды.
  Future<void> save(ParentMeeting meeting) async {
    await _client.post(
      '/meetings',
      body: {
        'title': meeting.title,
        'description': meeting.description,
        'date': apiDate(meeting.date),
        'startTime': meeting.startTime,
        'location': meeting.location,
      },
    );
    DataEvents.changed();
  }

  Future<int> delete(String id) async {
    await _client.delete('/meetings/$id');
    DataEvents.changed();
    return 1;
  }
}
