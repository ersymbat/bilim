import 'package:flutter/material.dart';

import '../../app/app_navigation.dart';
import '../../app/routes.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/constants/app_strings.dart';
import '../../models/app_user.dart';
import '../../models/school_structure.dart';
import '../../models/student.dart';
import '../../repositories/school_repository.dart';
import '../../repositories/student_repository.dart';
import '../../services/auth_session.dart';
import '../../services/data_events.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/profile_avatar.dart';
import '../../shared/widgets/state_views.dart';
import '../auth/profile_select_screen.dart';

class StudentProfileScreen extends StatefulWidget {
  const StudentProfileScreen({this.showBack = true, super.key});
  final bool showBack;

  @override
  State<StudentProfileScreen> createState() => _StudentProfileScreenState();
}

class _StudentProfileScreenState extends State<StudentProfileScreen>
    with ReloadOnDataChange {
  late Future<(Student?, List<StudentSubject>)> _data = _load();

  /// Тек сессиядағы studentId: басқа оқушының профилі ашылмайды.
  Future<(Student?, List<StudentSubject>)> _load() async {
    final id = AuthSession.current?.studentId;
    if (id == null) return (null, const <StudentSubject>[]);
    return (
      await StudentRepository().getById(id),
      await SchoolRepository().getSubjectsForStudent(id),
    );
  }

  @override
  void onDataChanged() => setState(() {
    _data = _load();
  });

  @override
  Widget build(BuildContext context) {
    final content = SafeArea(
      child: FutureBuilder<(Student?, List<StudentSubject>)>(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ErrorView(error: snapshot.error, onRetry: onDataChanged);
          }
          if (!snapshot.hasData) return const LoadingView();
          final (student, subjects) = snapshot.data!;
          return ListView(
            padding: const EdgeInsets.all(AppSizes.screenPadding),
            children: [
              AppHeader(title: 'Жеке кабинет', showBack: widget.showBack),
              const SizedBox(height: 12),
              ValueListenableBuilder<AppUser?>(
                valueListenable: AuthSession.user,
                builder: (context, user, _) => Column(
                  children: [
                    ProfileAvatar(
                      path: user?.avatarPath,
                      radius: 42,
                      icon: Icons.person_rounded,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      user?.fullName ?? '',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    if (student != null)
                      Text(
                        student.className.isEmpty
                            ? 'Сынып тағайындалмаған'
                            : student.className,
                        textAlign: TextAlign.center,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              if (student == null)
                const Text(
                  'Оқушы туралы ақпарат табылмады. Әкімшіге хабарласыңыз.',
                  textAlign: TextAlign.center,
                )
              else ...[
                AppCard(
                  child: Column(
                    children: [
                      _row('Мектеп', student.school),
                      _row('Сынып', student.className),
                      _row('Сынып жетекшісі', student.curatorName),
                      _row('Мекенжай', student.homeAddress),
                    ],
                  ),
                ),
                const SizedBox(height: AppSizes.sectionGap),
                Text(
                  'Пәндер мен мұғалімдер',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                AppCard(
                  child: subjects.isEmpty
                      ? const Text(
                          'Мұғалімдер әлі тағайындалмаған. Сынып жетекшісіне хабарласыңыз.',
                        )
                      : Column(
                          children: [
                            for (final item in subjects)
                              _row(item.subject, item.teacherName),
                          ],
                        ),
                ),
                const SizedBox(height: AppSizes.sectionGap),
                Text(
                  'Оқу үлгерімі',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                AppCard(
                  child: Column(
                    children: [
                      _row('Денсаулық жағдайы', student.healthStatus),
                      _row('Қатысуы', '${student.attendancePercentage}%'),
                      _row('Жалпы үлгерімі', student.academicPerformance),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () =>
                    Navigator.pushNamed(context, AppRoutes.editProfile),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Профильді өңдеу'),
              ),
              const SwitchProfileButton(),
              TextButton.icon(
                onPressed: () => signOut(context),
                icon: const Icon(Icons.logout),
                label: const Text('Жүйеден шығу'),
              ),
            ],
          );
        },
      ),
    );
    return widget.showBack ? Scaffold(body: content) : content;
  }

  Widget _row(String label, String value) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(label),
    subtitle: Text(value.trim().isEmpty ? AppStrings.notSpecified : value),
  );
}
