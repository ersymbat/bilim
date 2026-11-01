import 'package:flutter/material.dart';

import '../../app/routes.dart';
import '../../core/constants/app_sizes.dart';
import '../../models/teacher.dart';
import '../../repositories/teacher_repository.dart';
import '../../services/auth_session.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/profile_avatar.dart';
import '../../shared/widgets/state_views.dart';

/// Оқушыға тағайындалған мұғалімдер.
class TeacherDirectoryScreen extends StatefulWidget {
  const TeacherDirectoryScreen({super.key});
  @override
  State<TeacherDirectoryScreen> createState() => _TeacherDirectoryScreenState();
}

class _TeacherDirectoryScreenState extends State<TeacherDirectoryScreen> {
  late Future<List<Teacher>> _teachers = _load();

  Future<List<Teacher>> _load() {
    final id = AuthSession.current?.studentId;
    return id == null
        ? Future.value(const <Teacher>[])
        : TeacherRepository().getForStudent(id);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: FutureBuilder<List<Teacher>>(
        future: _teachers,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ErrorView(
              error: snapshot.error,
              onRetry: () => setState(() {
                _teachers = _load();
              }),
            );
          }
          if (!snapshot.hasData) return const LoadingView();
          final teachers = snapshot.data!;
          return Padding(
            padding: const EdgeInsets.all(AppSizes.screenPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AppHeader(title: 'Мұғалімдер'),
                const SizedBox(height: 12),
                Expanded(
                  child: teachers.isEmpty
                      ? const EmptyView(
                          icon: Icons.groups_outlined,
                          message: 'Мұғалімдер әлі тағайындалмаған',
                          hint: 'Сынып жетекшісіне хабарласыңыз.',
                        )
                      : ListView(
                          children: [
                            for (final teacher in teachers)
                              Card(
                                child: ListTile(
                                  leading: ProfileAvatar(
                                    path: teacher.avatarPath,
                                    radius: 24,
                                    icon: Icons.co_present_outlined,
                                  ),
                                  title: Text(teacher.fullName),
                                  subtitle: Text(teacher.subject),
                                  trailing: const Icon(Icons.chevron_right),
                                  onTap: () => Navigator.pushNamed(
                                    context,
                                    AppRoutes.teacher,
                                    arguments: teacher.id,
                                  ),
                                ),
                              ),
                          ],
                        ),
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
}
