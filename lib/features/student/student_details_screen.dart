import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/routes.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/constants/app_strings.dart';
import '../../core/utils/date_formatter.dart';
import '../../models/app_user.dart';
import '../../models/assignment.dart';
import '../../models/student.dart';
import '../../repositories/assignment_repository.dart';
import '../../repositories/student_repository.dart';
import '../../services/auth_session.dart';
import '../../services/data_events.dart';
import '../../services/dgis_route_service.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/profile_avatar.dart';
import '../../shared/widgets/state_views.dart';

/// Мұғалім мен әкімшіге арналған оқушы карточкасы. Мұғалім тек өзіне
/// тағайындалған оқушыны аша алады: мекенжай басқаға көрсетілмейді.
class StudentDetailsScreen extends StatefulWidget {
  const StudentDetailsScreen({required this.studentId, super.key});
  final String studentId;
  @override
  State<StudentDetailsScreen> createState() => _StudentDetailsScreenState();
}

class _StudentDetailsScreenState extends State<StudentDetailsScreen>
    with ReloadOnDataChange {
  late Future<(Student?, List<Assignment>)> _data = _load();

  Future<(Student?, List<Assignment>)> _load() async {
    final user = AuthSession.current;
    final students = StudentRepository();
    final assignments = AssignmentRepository();
    if (user?.role == UserRole.admin) {
      return (
        await students.getById(widget.studentId),
        await assignments.getForStudent(widget.studentId),
      );
    }
    final teacherId = user?.teacherId;
    if (user?.role != UserRole.teacher || teacherId == null) {
      return (null, const <Assignment>[]);
    }
    final student = await students.getByIdForTeacher(
      studentId: widget.studentId,
      teacherId: teacherId,
    );
    if (student == null) return (null, const <Assignment>[]);
    return (
      student,
      await assignments.getForTeacher(teacherId, studentId: student.id),
    );
  }

  @override
  void onDataChanged() => setState(() {
    _data = _load();
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: FutureBuilder<(Student?, List<Assignment>)>(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ErrorView(error: snapshot.error, onRetry: onDataChanged);
          }
          if (!snapshot.hasData) return const LoadingView();
          final (student, assignments) = snapshot.data!;
          if (student == null) {
            return const EmptyView(
              icon: Icons.lock_outline,
              message: 'Оқушы табылмады немесе сізге тағайындалмаған',
            );
          }
          return ListView(
            padding: const EdgeInsets.all(AppSizes.screenPadding),
            children: [
              const AppHeader(title: 'Оқушы профилі'),
              const SizedBox(height: 12),
              Center(
                child: ProfileAvatar(
                  path: student.avatarPath,
                  radius: 44,
                  icon: Icons.person_rounded,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                student.fullName,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Text(
                student.className.isEmpty ? 'Сыныпсыз' : student.className,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              AddressCard(student: student),
              const SizedBox(height: 12),
              AppCard(
                child: Column(
                  children: [
                    _row('Мектеп', student.school),
                    _row('Сынып жетекшісі', student.curatorName),
                    _row('Денсаулық жағдайы', student.healthStatus),
                    _row('Қатысуы', '${student.attendancePercentage}%'),
                    _row('Жалпы үлгерімі', student.academicPerformance),
                    if (student.accountPhone != null)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Телефон'),
                        subtitle: Text(student.accountPhone!),
                        trailing: IconButton(
                          tooltip: 'Қоңырау шалу',
                          icon: const Icon(Icons.call_outlined),
                          onPressed: () => launchUrl(
                            Uri(
                              scheme: 'tel',
                              path: '+${student.accountPhone}',
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSizes.sectionGap),
              Text(
                'Тапсырмалар мен бағалар',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              if (assignments.isEmpty)
                const Text('Бұл оқушыға әзірге тапсырма берілмеген.'),
              for (final item in assignments)
                Card(
                  child: ListTile(
                    title: Text(item.title),
                    subtitle: Text(
                      '${item.subject} · ${DateFormatter.date(item.dueDate)}\n'
                      '${item.statusAt(DateTime.now()).label}'
                      '${item.grade == null ? '' : ' · ${item.grade}/100'}',
                    ),
                    isThreeLine: true,
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.pushNamed(
                      context,
                      AppRoutes.assignmentDetails,
                      arguments: item,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );

  Widget _row(String label, String value) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(label),
    subtitle: Text(value.trim().isEmpty ? AppStrings.notSpecified : value),
  );
}

/// Мекенжай мен «Маршрут» батырмасы.
class AddressCard extends StatelessWidget {
  const AddressCard({required this.student, super.key});
  final Student student;

  Future<void> _openRoute(BuildContext context) async {
    final result = await DgisRouteService().openRoute(
      address: student.homeAddress,
      latitude: student.latitude,
      longitude: student.longitude,
    );
    if (!context.mounted) return;
    final exact = DgisRouteService.validCoordinates(
      student.latitude,
      student.longitude,
    );
    switch (result) {
      case RouteOpenResult.failed:
        showMessage(context, '2GIS ашылмады. Интернет байланысын тексеріңіз.');
      case RouteOpenResult.web:
        showMessage(
          context,
          exact ? '2GIS қолданбасы табылмады, маршрут веб-нұсқада ашылды.' : '2GIS қолданбасы табылмады. Веб-нұсқада мекенжай ашылды, маршрутты сол жерден құрыңыз.',
        );
      case RouteOpenResult.app:
        if (!exact) {
          showMessage(
            context,
            'Координата енгізілмеген: 2GIS мекенжайды іздеді, «Маршрут» батырмасын сол жерден басыңыз.',
          );
        }
    }
  }

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(Icons.home_outlined, color: AppColors.primary),
            const SizedBox(width: 8),
            Text('Мекенжай', style: Theme.of(context).textTheme.titleMedium),
          ],
        ),
        const SizedBox(height: 8),
        if (student.hasAddress) ...[
          SelectableText(student.homeAddress),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: () => _openRoute(context),
            icon: const Icon(Icons.directions),
            label: const Text('Маршрут'),
          ),
        ] else
          const Text(
            'Мекенжай көрсетілмеген. Маршрут құру үшін әкімшіден мекенжайды енгізуді сұраңыз.',
            style: TextStyle(color: AppColors.secondaryText),
          ),
      ],
    ),
  );
}
