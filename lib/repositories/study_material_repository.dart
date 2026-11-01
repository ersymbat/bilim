import 'dart:async';

import '../core/network/api_client.dart';
import '../models/study_material.dart';
import '../services/data_events.dart';
import 'api_helpers.dart';

class StudyMaterialRepository {
  StudyMaterialRepository({ApiClient? client})
    : _client = client ?? ApiClient.instance;

  final ApiClient _client;

  /// Қай материалдың көрінетінін сервер рөлге қарай шешеді.
  Future<List<StudyMaterial>> _list() async => [
    for (final json in await _client.getAllPages('/materials'))
      StudyMaterial(
        id: json['id'] as String,
        subject: json['subject'] as String,
        title: json['title'] as String,
        description: json['description'] as String,
        materialType: json['materialType'] as String,
        createdAt: momentOrNull(json['createdAt'])!,
        teacherId: json['teacherId'] as String?,
      ),
  ];

  Future<List<StudyMaterial>> getAll({String? subject}) async {
    final items = await _list();
    return subject == null
        ? items
        : items.where((item) => item.subject == subject).toList();
  }

  Future<List<StudyMaterial>> getForTeacher(String teacherId) => _list();

  Future<List<StudyMaterial>> getForStudent(String studentId) => _list();

  Future<void> save(StudyMaterial material) async {
    final body = {
      'subjectId': await subjectIdByName(_client, material.subject),
      'title': material.title,
      'description': material.description,
      'materialType': material.materialType,
    };
    if (material.id.isNotEmpty) {
      await _client.patch('/materials/${material.id}', body: body);
    } else {
      await _client.post('/materials', body: body);
    }
    DataEvents.changed();
  }

  Future<int> delete(String id) async {
    await _client.delete('/materials/$id');
    DataEvents.changed();
    return 1;
  }
}
