import 'package:flutter/material.dart';

import '../../app/app_navigation.dart';
import '../../app/routes.dart';
import '../../core/constants/app_sizes.dart';
import '../../models/app_user.dart';
import '../../repositories/school_repository.dart';
import '../../repositories/student_repository.dart';
import '../../repositories/teacher_repository.dart';
import '../../services/auth_session.dart';
import '../../services/data_events.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/profile_avatar.dart';
import '../../shared/widgets/state_views.dart';
import '../auth/profile_select_screen.dart';

class AdminProfileScreen extends StatefulWidget {
  const AdminProfileScreen({this.showBack = true, super.key});
  final bool showBack;
  @override
  State<AdminProfileScreen> createState() => _AdminProfileScreenState();
}

class _AdminProfileScreenState extends State<AdminProfileScreen>
    with ReloadOnDataChange {
  late Future<({int students, int teachers, int classes})> _data = _load();

  Future<({int students, int teachers, int classes})> _load() async {
    final students = await StudentRepository().getAll();
    final teachers = await TeacherRepository().getAll();
    final classes = await SchoolRepository().getClasses();
    return (
      students: students.length,
      teachers: teachers.length,
      classes: classes.length,
    );
  }

  @override
  void onDataChanged() => setState(() {
    _data = _load();
  });

  @override
  Widget build(BuildContext context) {
    final content = SafeArea(
      child: FutureBuilder(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ErrorView(error: snapshot.error, onRetry: onDataChanged);
          }
          if (!snapshot.hasData) return const LoadingView();
          final data = snapshot.data!;
          return ListView(
            padding: const EdgeInsets.all(AppSizes.screenPadding),
            children: [
              AppHeader(title: 'Жеке кабинет', showBack: widget.showBack),
              const SizedBox(height: 16),
              ValueListenableBuilder<AppUser?>(
                valueListenable: AuthSession.user,
                builder: (context, user, _) => Column(
                  children: [
                    ProfileAvatar(
                      path: user?.avatarPath,
                      radius: 42,
                      icon: Icons.admin_panel_settings_outlined,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      user?.fullName ?? '',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Text(
                      'Әкімші · сынып жетекшісі\n${user?.phone ?? ''}',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              AppCard(
                child: Row(
                  children: [
                    _stat(context, 'Оқушылар', data.students),
                    _stat(context, 'Мұғалімдер', data.teachers),
                    _stat(context, 'Сыныптар', data.classes),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () =>
                    Navigator.pushNamed(context, AppRoutes.adminDirectory),
                icon: const Icon(Icons.manage_accounts_outlined),
                label: const Text('Оқушылар мен мұғалімдерді басқару'),
              ),
              const SizedBox(height: 8),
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

  Widget _stat(BuildContext context, String label, int value) => Expanded(
    child: Column(
      children: [
        Text('$value', style: Theme.of(context).textTheme.titleLarge),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    ),
  );
}
