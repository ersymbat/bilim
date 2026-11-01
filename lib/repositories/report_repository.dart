import 'dart:async';

import '../core/network/api_client.dart';
import 'api_helpers.dart';

class StudentPerformance {
  const StudentPerformance({
    required this.studentId,
    required this.studentName,
    required this.graded,
    required this.total,
    required this.waiting,
    this.average,
    this.avatarPath,
  });

  final String studentId;
  final String studentName;
  final String? avatarPath;
  final double? average;
  final int graded;
  final int total;
  final int waiting;
}

class ReportRepository {
  ReportRepository({ApiClient? client})
    : _client = client ?? ApiClient.instance;

  final ApiClient _client;

  Future<Map<String, ({double? average, int graded, int total})>>
  getPerformanceSummary(String studentId) async {
    final data = await _client.get('/grades/me') as Json;
    return {
      for (final item in (data['subjects'] as List<dynamic>).cast<Json>())
        item['subject'] as String: (
          average: (item['average'] as num?)?.toDouble(),
          graded: (item['graded'] as num).toInt(),
          total: (item['total'] as num).toInt(),
        ),
    };
  }

  Future<double> getCompletionPercentage(String studentId) async {
    final data = await _client.get('/grades/me') as Json;
    return (data['completionPercent'] as num).toDouble();
  }

  Future<List<StudentPerformance>> getStudentPerformance({
    String? teacherId,
  }) async => [
    for (final json in await _client.getAllPages('/grades/students'))
      StudentPerformance(
        studentId: json['studentId'] as String,
        studentName: json['studentName'] as String,
        avatarPath: json['avatarUrl'] as String?,
        average: (json['average'] as num?)?.toDouble(),
        graded: (json['graded'] as num).toInt(),
        total: (json['total'] as num).toInt(),
        waiting: (json['waitingReview'] as num).toInt(),
      ),
  ];
}
