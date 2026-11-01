import 'dart:async';

import '../core/network/api_client.dart';
import '../services/data_events.dart';
import 'api_helpers.dart';

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.body,
    required this.createdAt,
    required this.isOutgoing,
    required this.conversationId,
    required this.teacherName,
    this.studentName,
    this.teacherId,
    this.studentId,
  });

  final String id;
  final String body;
  final DateTime createdAt;
  final bool isOutgoing;
  final String conversationId;
  final String teacherName;
  final String? studentName;
  final String? teacherId;
  final String? studentId;
}

class MessageRepository {
  MessageRepository({ApiClient? client})
    : _client = client ?? ApiClient.instance;

  final ApiClient _client;

  /// Экран `isOutgoing` мәнін «оқушы жіберген» деп оқиды.
  Future<List<ChatMessage>> _list({required bool asStudent}) async => [
    for (final json in await _client.getAllPages('/messages'))
      ChatMessage(
        id: json['id'] as String,
        body: json['body'] as String,
        createdAt: momentOrNull(json['createdAt'])!,
        isOutgoing: (json['mine'] as bool) == asStudent,
        conversationId: 'chat-${json['studentId']}-${json['teacherId']}',
        teacherName: json['teacherName'] as String,
        studentName: json['studentName'] as String?,
        teacherId: json['teacherId'] as String?,
        studentId: json['studentId'] as String?,
      ),
  ];

  Future<List<ChatMessage>> getForStudent(String studentId) =>
      _list(asStudent: true);

  Future<List<ChatMessage>> getForTeacher(String teacherId) =>
      _list(asStudent: false);

  /// Жіберуші токеннен анықталады: сұрауда тек алушы мен мәтін бар.
  Future<void> send({
    required String text,
    required String teacherId,
    required String studentId,
    required bool fromStudent,
  }) async {
    await _client.post(
      '/messages',
      body: {
        'recipientId': fromStudent ? teacherId : studentId,
        'body': text.trim(),
      },
    );
    DataEvents.changed();
  }
}
