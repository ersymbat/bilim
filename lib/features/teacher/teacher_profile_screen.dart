import 'package:flutter/material.dart';

import '../../app/app_navigation.dart';
import '../../app/routes.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/constants/app_strings.dart';
import '../../models/app_user.dart';
import '../../models/teacher.dart';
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

class _TeacherData {
  const _TeacherData(this.teacher, this.classes, this.studentCount);
  final Teacher? teacher;
  final List<String> classes;
  final int studentCount;
}

class TeacherProfileScreen extends StatefulWidget {
  const TeacherProfileScreen({this.showBack = true, super.key});
  final bool showBack;
  @override
  State<TeacherProfileScreen> createState() => _TeacherProfileScreenState();
}

class _TeacherProfileScreenState extends State<TeacherProfileScreen>
    with ReloadOnDataChange {
  late Future<_TeacherData> _data = _load();

  Future<_TeacherData> _load() async {
    final id = AuthSession.current?.teacherId ?? '';
    final teacher = await TeacherRepository().getById(id);
    final classes = await SchoolRepository().getClassesForTeacher(id);
    final students = await StudentRepository().getForTeacher(id);
    return _TeacherData(
      teacher,
      classes.map((item) => item.name).toList(),
      students.length,
    );
  }

  @override
  void onDataChanged() => setState(() {
    _data = _load();
  });

  @override
  Widget build(BuildContext context) {
    final content = SafeArea(
      child: FutureBuilder<_TeacherData>(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ErrorView(error: snapshot.error, onRetry: onDataChanged);
          }
          if (!snapshot.hasData) return const LoadingView();
          final data = snapshot.data!;
          final teacher = data.teacher;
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
                      radius: 44,
                      icon: Icons.co_present_outlined,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      user?.fullName ?? '',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    if (teacher != null)
                      Text(teacher.position, textAlign: TextAlign.center),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (teacher == null)
                const Text(
                  'Мұғалім жазбасы табылмады. Әкімшіге хабарласыңыз.',
                  textAlign: TextAlign.center,
                )
              else
                AppCard(
                  child: Column(
                    children: [
                      _row('Пәндер', teacher.subject),
                      _row('Сыныптар', data.classes.join(', ')),
                      _row('Оқушылар саны', '${data.studentCount}'),
                      _row('Жұмыс уақыты', teacher.workingHours),
                      _row('Телефон', teacher.contactPhone ?? ''),
                      _row('Электрондық пошта', teacher.email ?? ''),
                    ],
                  ),
                ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () =>
                    Navigator.pushNamed(context, AppRoutes.teacherStudents),
                icon: const Icon(Icons.groups_outlined),
                label: const Text('Менің оқушыларым'),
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

  Widget _row(String label, String value) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(label),
    subtitle: Text(value.trim().isEmpty ? AppStrings.notSpecified : value),
  );
}
