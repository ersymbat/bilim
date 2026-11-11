import 'package:flutter/material.dart';

import '../../app/routes.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../models/app_user.dart';
import '../../models/assignment.dart';
import '../../repositories/assignment_repository.dart';
import '../../services/auth_session.dart';
import '../../services/data_events.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/assignment_card.dart';
import '../../shared/widgets/list_controls.dart';
import '../../shared/widgets/state_views.dart';

enum AssignmentFilter { today, week, review, all }

List<Assignment> filterAssignments(
  List<Assignment> assignments,
  AssignmentFilter filter,
  DateTime now,
) {
  final today = DateTime(now.year, now.month, now.day);
  return assignments.where((assignment) {
    final due = DateTime(
      assignment.dueDate.year,
      assignment.dueDate.month,
      assignment.dueDate.day,
    );
    return switch (filter) {
      AssignmentFilter.today => due == today,
      AssignmentFilter.week =>
        !due.isBefore(today.subtract(Duration(days: today.weekday - 1))) &&
            !due.isAfter(today.add(Duration(days: 7 - today.weekday))),
      AssignmentFilter.review =>
        assignment.status == AssignmentStatus.submitted,
      AssignmentFilter.all => true,
    };
  }).toList();
}

class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key});
  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> with ReloadOnDataChange {
  final _repository = AssignmentRepository();
  late Future<List<Assignment>> _assignments = _load();
  AssignmentFilter _filter = AssignmentFilter.all;
  String _sort = 'due_asc';
  String? _subjectId;

  /// Пән сүзгісінің нұсқалары сүзгісіз тізімнен жиналады.
  List<(String, String)> _subjects = const [];

  Future<List<Assignment>> _load() async {
    final user = AuthSession.current;
    if (user == null) return const <Assignment>[];
    final items = await _repository.getVisibleTo(
      user,
      subjectId: _subjectId,
      sort: _sort,
    );
    if (_subjectId == null) {
      final seen = <String, String>{
        for (final item in items)
          if (item.subjectId != null) item.subjectId!: item.subject,
      };
      _subjects = sortedByName(
        seen.entries,
        (item) => item.value,
      ).map((item) => (item.key, item.value)).toList();
    }
    return items;
  }

  void _reload(void Function() change) => setState(() {
    change();
    _assignments = _load();
  });

  @override
  void onDataChanged() => setState(() {
    _assignments = _load();
  });

  @override
  Widget build(BuildContext context) {
    final role = AuthSession.current?.role;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSizes.screenPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const AppHeader(title: 'Тапсырмалар'),
              const SizedBox(height: 16),
              if (role == UserRole.teacher) ...[
                FilledButton.icon(
                  onPressed: () =>
                      Navigator.pushNamed(context, AppRoutes.createAssignment),
                  icon: const Icon(Icons.add_task),
                  label: const Text('Тапсырма беру'),
                ),
                const SizedBox(height: 12),
              ],
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SegmentedButton<AssignmentFilter>(
                  showSelectedIcon: false,
                  segments: [
                    const ButtonSegment(
                      value: AssignmentFilter.all,
                      label: Text('Барлығы'),
                    ),
                    const ButtonSegment(
                      value: AssignmentFilter.today,
                      label: Text('Бүгін'),
                    ),
                    const ButtonSegment(
                      value: AssignmentFilter.week,
                      label: Text('Апта'),
                    ),
                    if (role != UserRole.student)
                      const ButtonSegment(
                        value: AssignmentFilter.review,
                        label: Text('Тексеруге'),
                      ),
                  ],
                  selected: {_filter},
                  onSelectionChanged: (value) =>
                      setState(() => _filter = value.first),
                  style: ButtonStyle(
                    backgroundColor: WidgetStateProperty.resolveWith(
                      (states) => states.contains(WidgetState.selected)
                          ? AppColors.primary
                          : AppColors.white,
                    ),
                    foregroundColor: WidgetStateProperty.resolveWith(
                      (states) => states.contains(WidgetState.selected)
                          ? AppColors.white
                          : AppColors.text,
                    ),
                  ),
                ),
              ),
              ListToolbar(
                padding: const EdgeInsets.symmetric(vertical: 8),
                filters: [
                  if (_subjects.length > 1 || _subjectId != null)
                    FilterMenuChip<String>(
                      label: 'Пән',
                      icon: Icons.menu_book_outlined,
                      value: _subjectId,
                      options: _subjects,
                      onChanged: (value) => _reload(() => _subjectId = value),
                    ),
                ],
                sort: SortMenu(
                  value: _sort,
                  options: [
                    const SortOption('due_asc', 'Мерзімі жақындары'),
                    const SortOption('due_desc', 'Мерзімі алыстары'),
                    const SortOption('newest', 'Соңғы берілгендер'),
                    if (role != UserRole.student)
                      const SortOption('student', 'Оқушы бойынша'),
                  ],
                  onChanged: (value) => _reload(() => _sort = value),
                ),
              ),
              Expanded(
                child: FutureBuilder<List<Assignment>>(
                  future: _assignments,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return ErrorView(
                        error: snapshot.error,
                        onRetry: onDataChanged,
                      );
                    }
                    if (!snapshot.hasData) return const LoadingView();
                    final assignments = filterAssignments(
                      snapshot.data!,
                      _filter,
                      DateTime.now(),
                    );
                    if (assignments.isEmpty) {
                      return EmptyView(
                        icon: Icons.assignment_outlined,
                        message: switch (_filter) {
                          AssignmentFilter.today => 'Бүгінге тапсырма жоқ',
                          AssignmentFilter.week => 'Осы аптаға тапсырма жоқ',
                          AssignmentFilter.review =>
                            'Тексеруді күтетін жауап жоқ',
                          AssignmentFilter.all => 'Тапсырмалар әзірге жоқ',
                        },
                      );
                    }
                    return ListView.separated(
                      itemCount: assignments.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, index) => AssignmentCard(
                        assignment: assignments[index],
                        showStudent: role != UserRole.student,
                        onTap: () => Navigator.pushNamed(
                          context,
                          AppRoutes.assignmentDetails,
                          arguments: assignments[index],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
