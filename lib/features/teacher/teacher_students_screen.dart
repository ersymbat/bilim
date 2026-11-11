import 'package:flutter/material.dart';

import '../../app/routes.dart';
import '../../core/constants/app_sizes.dart';
import '../../models/student.dart';
import '../../repositories/student_repository.dart';
import '../../services/auth_session.dart';
import '../../services/data_events.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/list_controls.dart';
import '../../shared/widgets/profile_avatar.dart';
import '../../shared/widgets/state_views.dart';

class TeacherStudentsScreen extends StatefulWidget {
  const TeacherStudentsScreen({super.key});
  @override
  State<TeacherStudentsScreen> createState() => _TeacherStudentsScreenState();
}

class _TeacherStudentsScreenState extends State<TeacherStudentsScreen>
    with ReloadOnDataChange {
  final _search = TextEditingController();
  String _sort = Sorts.nameAsc.key;
  String? _classId;

  /// Сынып сүзгісінің нұсқалары: сүзгісіз тізімнен жиналады.
  List<(String, String)> _classes = const [];
  int _total = 0;
  late Future<List<Student>> _students = _load();

  Future<List<Student>> _load() async {
    final id = AuthSession.current?.teacherId;
    if (id == null) return const <Student>[];
    final students = await StudentRepository().getForTeacher(
      id,
      classId: _classId,
      sort: _sort,
    );
    if (_classId == null) {
      _total = students.length;
      final seen = <String, String>{};
      for (final item in students) {
        if (item.classId != null) seen[item.classId!] = item.className;
      }
      _classes = sortedByName(
        seen.entries,
        (item) => item.value,
      ).map((item) => (item.key, item.value)).toList();
    }
    return students;
  }

  void _reload(void Function() change) => setState(() {
    change();
    _students = _load();
  });

  @override
  void onDataChanged() => setState(() {
    _students = _load();
  });

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: FutureBuilder<List<Student>>(
        future: _students,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ErrorView(error: snapshot.error, onRetry: onDataChanged);
          }
          if (!snapshot.hasData) return const LoadingView();
          final query = _search.text.trim().toLowerCase();
          final students = snapshot.data!
              .where(
                (item) =>
                    item.fullName.toLowerCase().contains(query) ||
                    item.className.toLowerCase().contains(query),
              )
              .toList();
          return Padding(
            padding: const EdgeInsets.all(AppSizes.screenPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppHeader(title: 'Менің оқушыларым ($_total)'),
                const SizedBox(height: 12),
                TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Аты-жөні немесе сынып бойынша іздеу',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
                ListToolbar(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  filters: [
                    if (_classes.isNotEmpty)
                      FilterMenuChip<String>(
                        label: 'Сынып',
                        icon: Icons.class_outlined,
                        value: _classId,
                        options: _classes,
                        onChanged: (value) => _reload(() => _classId = value),
                      ),
                  ],
                  sort: SortMenu(
                    value: _sort,
                    options: Sorts.students,
                    onChanged: (value) => _reload(() => _sort = value),
                  ),
                ),
                Expanded(
                  child: students.isEmpty
                      ? EmptyView(
                          icon: Icons.groups_outlined,
                          message: snapshot.data!.isEmpty
                              ? 'Сізге әлі оқушы тағайындалмаған'
                              : 'Ештеңе табылмады',
                          hint: snapshot.data!.isEmpty
                              ? 'Әкімші сынып немесе оқушы тағайындағанда, олар осында шығады.'
                              : null,
                        )
                      : ListView.separated(
                          itemCount: students.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final student = students[index];
                            return AppCard(
                              onTap: () => Navigator.pushNamed(
                                context,
                                AppRoutes.studentDetails,
                                arguments: student.id,
                              ),
                              child: Row(
                                children: [
                                  ProfileAvatar(
                                    path: student.avatarPath,
                                    radius: 24,
                                    icon: Icons.person,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          student.fullName,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium,
                                        ),
                                        Text(
                                          student.className.isEmpty
                                              ? 'Сыныпсыз'
                                              : student.className,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Icon(Icons.chevron_right),
                                ],
                              ),
                            );
                          },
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
