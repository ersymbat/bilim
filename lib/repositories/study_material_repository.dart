import 'dart:async';

import '../core/network/api_client.dart';
import '../models/study_material.dart';
import '../services/data_events.dart';
import 'api_helpers.dart';

class StudyMaterialRepository {
  StudyMaterialRepository({ApiClient? client})
    : _client = client ?? ApiClient.instance;

  final ApiClient _client;

  /// Қай материалдың көрінетінін сервер рөлге қарай шешеді. Сүзгілер оны тек тарылтады.
  Future<List<StudyMaterial>> list({
    String? classId,
    String? subjectId,
    String? teacherId,
    String? sort,
  }) async => [
    for (final json in await _client.getAllPages(
      '/materials',
      query: {
        'classId': ?classId,
        'subjectId': ?subjectId,
        'teacherId': ?teacherId,
        'sort': ?sort,
      },
    ))
      materialFromApi(json),
  ];

  Future<List<StudyMaterial>> getAll({String? subject}) async {
    final items = await list();
    return subject == null
        ? items
        : items.where((item) => item.subject == subject).toList();
  }

  Future<List<StudyMaterial>> getForTeacher(String teacherId) => list();

  Future<List<StudyMaterial>> getForStudent(String studentId) => list();

  /// Мұғалімге сынып міндетті. Әкімші сыныпты бермесе, материал бүкіл мектепке.
  Future<void> save(StudyMaterial material) async {
    final body = <String, Object>{
      'subjectId': await subjectIdByName(_client, material.subject),
      'classId': ?material.classId,
      'title': material.title,
      'description': material.description,
      'materialType': material.materialType,
    };
    if (material.id.isNotEmpty) {
      if (material.classId == null && material.wholeSchool) {
        body['wholeSchool'] = true;
      }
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
