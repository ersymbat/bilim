import 'package:flutter/material.dart';

import 'dart:async';

import '../../app/routes.dart';
import '../../core/constants/app_sizes.dart';
import '../../models/teacher.dart';
import '../../repositories/teacher_repository.dart';
import '../../services/auth_session.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/list_controls.dart';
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
  final _search = TextEditingController();
  Timer? _searchDebounce;

  /// Оқушының мұғалімдері аз: іздеу мен сұрыптау құрылғыда.
  String _sort = Sorts.nameAsc.key;
  String? _subjectId;

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) setState(() {});
    });
  }

  List<Teacher> _visible(List<Teacher> all) {
    final query = _search.text.trim().toLowerCase();
    return sortedByName(
      all.where(
        (item) =>
            (_subjectId == null || item.teaches(_subjectId!)) &&
            (item.fullName.toLowerCase().contains(query) ||
                item.subject.toLowerCase().contains(query)),
      ),
      (item) => item.fullName,
      descending: _sort == Sorts.nameDesc.key,
    );
  }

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
          final all = snapshot.data!;
          final teachers = _visible(all);
          final subjects = sortedByName(
            {
              for (final teacher in all)
                for (final subject in teacher.subjects)
                  subject.id: subject.name,
            }.entries,
            (item) => item.value,
          );
          return Padding(
            padding: const EdgeInsets.all(AppSizes.screenPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AppHeader(title: 'Мұғалімдер'),
                if (all.length > 1) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: _search,
                    onChanged: (_) => _onSearchChanged(),
                    decoration: const InputDecoration(
                      labelText: 'Аты немесе пән бойынша іздеу',
                      prefixIcon: Icon(Icons.search),
                    ),
                  ),
                  ListToolbar(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    filters: [
                      if (subjects.length > 1)
                        FilterMenuChip<String>(
                          label: 'Пән',
                          icon: Icons.menu_book_outlined,
                          value: _subjectId,
                          options: [
                            for (final item in subjects) (item.key, item.value),
                          ],
                          onChanged: (value) =>
                              setState(() => _subjectId = value),
                        ),
                    ],
                    sort: SortMenu(
                      value: _sort,
                      options: const [Sorts.nameAsc, Sorts.nameDesc],
                      onChanged: (value) => setState(() => _sort = value),
                    ),
                  ),
                ] else
                  const SizedBox(height: 12),
                Expanded(
                  child: teachers.isEmpty
                      ? EmptyView(
                          icon: Icons.groups_outlined,
                          message: all.isEmpty
                              ? 'Мұғалімдер әлі тағайындалмаған'
                              : 'Ештеңе табылмады',
                          hint: all.isEmpty
                              ? 'Сынып жетекшісіне хабарласыңыз.'
                              : null,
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
