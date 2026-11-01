import 'package:flutter/material.dart';

import '../../app/routes.dart';
import '../../core/constants/app_sizes.dart';
import '../../models/app_user.dart';
import '../../models/assignment.dart';
import '../../repositories/assignment_repository.dart';
import '../../repositories/report_repository.dart';
import '../../services/auth_session.dart';
import '../../services/data_events.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/profile_avatar.dart';
import '../../shared/widgets/state_views.dart';

/// Бағалар: оқушы — тек өзінікін, мұғалім — өз оқушыларын,
/// әкімші — барлығын көреді.
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});
  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> with ReloadOnDataChange {
  final _repository = ReportRepository();
  late Future<Widget> _content = _load();

  @override
  void onDataChanged() => setState(() {
    _content = _load();
  });

  Future<Widget> _load() async {
    final user = AuthSession.current;
    return switch (user?.role) {
      UserRole.student => _studentView(user!.studentId ?? ''),
      UserRole.teacher => _groupView(
        await _repository.getStudentPerformance(teacherId: user!.teacherId),
      ),
      UserRole.admin => _groupView(await _repository.getStudentPerformance()),
      null => const SizedBox.shrink(),
    };
  }

  Future<Widget> _studentView(String studentId) async {
    final completion = await _repository.getCompletionPercentage(studentId);
    final subjects = await _repository.getPerformanceSummary(studentId);
    final assignments = await AssignmentRepository().getForStudent(studentId);
    final graded = assignments
        .where((item) => item.grade != null || item.teacherComment != null)
        .toList();
    if (assignments.isEmpty) {
      return const EmptyView(
        icon: Icons.bar_chart_rounded,
        message: 'Бағалар әзірге жоқ',
        hint: 'Мұғалім тапсырманы бағалағанда, нәтиже осында шығады.',
      );
    }
    return Builder(
      builder: (context) => ListView(
        children: [
          AppCard(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Тапсырмалардың орындалуы'),
              trailing: Text(
                '${completion.toStringAsFixed(0)}%',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
          ),
          const SizedBox(height: 16),
          for (final entry in subjects.entries)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(entry.key),
              subtitle: Text(
                '${entry.value.graded} бағаланған / ${entry.value.total} тапсырма',
              ),
              trailing: Text(
                entry.value.average == null
                    ? '—'
                    : entry.value.average!.toStringAsFixed(1),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          if (graded.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              'Мұғалім пікірлері',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            for (final item in graded) _gradeCard(item),
          ],
        ],
      ),
    );
  }

  Widget _gradeCard(Assignment item) => Card(
    child: ListTile(
      title: Text(item.title),
      subtitle: Text([item.subject, ?item.teacherComment].join('\n')),
      trailing: item.grade == null ? null : Text('${item.grade}/100'),
      onTap: () => Navigator.pushNamed(
        context,
        AppRoutes.assignmentDetails,
        arguments: item,
      ),
    ),
  );

  Widget _groupView(List<StudentPerformance> students) {
    if (students.isEmpty) {
      return const EmptyView(
        icon: Icons.bar_chart_rounded,
        message: 'Көрсететін оқушы жоқ',
      );
    }
    return Builder(
      builder: (context) => ListView(
        children: [
          for (final item in students)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: ProfileAvatar(
                path: item.avatarPath,
                radius: 22,
                icon: Icons.person_outline,
              ),
              title: Text(item.studentName),
              subtitle: Text(
                '${item.graded} бағаланған / ${item.total} тапсырма'
                '${item.waiting > 0 ? ' · ${item.waiting} тексеруде' : ''}',
              ),
              trailing: Text(
                item.average == null ? '—' : item.average!.toStringAsFixed(1),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              onTap: () => Navigator.pushNamed(
                context,
                AppRoutes.studentDetails,
                arguments: item.studentId,
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSizes.screenPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AppHeader(title: 'Бағалар'),
            const SizedBox(height: 12),
            Expanded(
              child: FutureBuilder<Widget>(
                future: _content,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return ErrorView(
                      error: snapshot.error,
                      onRetry: onDataChanged,
                    );
                  }
                  if (!snapshot.hasData) return const LoadingView();
                  return snapshot.data!;
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
