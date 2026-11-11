import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/utils/error_text.dart';
import '../../models/app_user.dart';
import '../../models/lesson.dart';
import '../../repositories/schedule_repository.dart';
import '../../repositories/school_repository.dart';
import '../../repositories/student_repository.dart';
import '../../repositories/teacher_classes.dart';
import '../../repositories/teacher_repository.dart';
import '../../services/auth_session.dart';
import '../../services/data_events.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/state_views.dart';

/// Кезең: алдағы сабақтар жақыннан, өткендері соңғыдан бастап.
enum _Period { upcoming, past, all }

/// Сүзгілердегі таңдау тізімдері: (идентификатор, атауы).
class _Choices {
  const _Choices({
    this.students = const [],
    this.classes = const [],
    this.teachers = const [],
    this.subjects = const [],
  });

  final List<(String, String)> students;
  final List<(String, String)> classes;
  final List<(String, String)> teachers;
  final List<(String, String)> subjects;
}

/// Сабақтар журналы: сүзу мен сұрыптау серверде, рөл бойынша шектеумен.
class LessonJournalScreen extends StatefulWidget {
  const LessonJournalScreen({super.key});

  @override
  State<LessonJournalScreen> createState() => _LessonJournalScreenState();
}

class _LessonJournalScreenState extends State<LessonJournalScreen>
    with ReloadOnDataChange {
  final _repository = ScheduleRepository();
  late final Future<_Choices> _choices = _loadChoices();
  _Period _period = _Period.upcoming;
  LessonStatus? _status;
  String? _studentId;
  String? _classId;
  String? _teacherId;
  String? _subjectId;
  bool _newestFirst = false;

  final List<Lesson> _items = [];
  int _page = 0;
  int _totalPages = 0;
  bool _loading = false;
  Object? _error;

  UserRole? get _role => AuthSession.current?.role;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void onDataChanged() => _reload();

  Future<_Choices> _loadChoices() async {
    final user = AuthSession.current;
    switch (user?.role) {
      case UserRole.admin:
        final school = SchoolRepository();
        return _Choices(
          students: [
            for (final item in await StudentRepository().getAll())
              (item.id, item.fullName),
          ],
          classes: [
            for (final item in await school.getClasses()) (item.id, item.name),
          ],
          teachers: [
            for (final item in await TeacherRepository().getAll())
              (item.id, item.fullName),
          ],
          subjects: [
            for (final item in await school.getSubjects()) (item.id, item.name),
          ],
        );
      case UserRole.teacher:
        final id = user!.teacherId ?? user.id;
        return _Choices(
          students: [
            for (final item in await StudentRepository().getForTeacher(id))
              (item.id, item.fullName),
          ],
          classes: [
            for (final item in await classesOfTeacher(id)) (item.id, item.name),
          ],
          subjects: [
            for (final item in await SchoolRepository().getSubjectsForTeacher(
              id,
            ))
              (item.id, item.name),
          ],
        );
      case UserRole.student:
      case null:
        return const _Choices();
    }
  }

  void _reload() {
    setState(() {
      _items.clear();
      _page = 0;
      _totalPages = 0;
      _error = null;
    });
    _loadPage();
  }

  Future<void> _loadPage() async {
    if (_loading) return;
    setState(() => _loading = true);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    try {
      final result = await _repository.journal(
        from: _period == _Period.upcoming ? today : null,
        to: _period == _Period.past
            ? today.subtract(const Duration(days: 1))
            : null,
        studentId: _studentId,
        classId: _classId,
        teacherId: _teacherId,
        subjectId: _subjectId,
        status: _status,
        newestFirst: _newestFirst,
        page: _page,
      );
      if (!mounted) return;
      setState(() {
        _items.addAll(result.items);
        _totalPages = result.totalPages;
        _page++;
      });
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _setPeriod(_Period period) {
    _period = period;
    // Өткен сабақтарды соңғысынан бастаған ыңғайлы.
    _newestFirst = period != _Period.upcoming;
    _reload();
  }

  bool _canChange(Lesson lesson) {
    if (lesson.hasHomeVisit) return false;
    final user = AuthSession.current;
    return user?.role == UserRole.admin ||
        (user?.role == UserRole.teacher && lesson.teacherId == user?.id);
  }

  Future<void> _changeStatus(Lesson lesson) async {
    final result = await showModalBottomSheet<(LessonStatus, String)>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _StatusSheet(lesson: lesson),
    );
    if (result == null) return;
    try {
      await _repository.changeStatus(lesson.id, result.$1, comment: result.$2);
      if (mounted) showMessage(context, 'Мәртебе сақталды.');
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              AppSizes.screenPadding,
              AppSizes.screenPadding,
              AppSizes.screenPadding,
              8,
            ),
            sliver: SliverList.list(
              children: [
                const AppHeader(title: 'Сабақтар журналы'),
                const SizedBox(height: 12),
                SegmentedButton<_Period>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: _Period.upcoming,
                      label: Text('Алдағы'),
                    ),
                    ButtonSegment(value: _Period.past, label: Text('Өткен')),
                    ButtonSegment(value: _Period.all, label: Text('Барлығы')),
                  ],
                  selected: {_period},
                  onSelectionChanged: (value) => _setPeriod(value.first),
                ),
                const SizedBox(height: 10),
                _filters(),
              ],
            ),
          ),
          ..._list(),
        ],
      ),
    ),
  );

  Widget _filters() => FutureBuilder<_Choices>(
    future: _choices,
    builder: (context, snapshot) {
      final choices = snapshot.data ?? const _Choices();
      final fields = <Widget>[
        _dropdown(
          'Мәртебе',
          _status?.apiValue,
          [
            for (final status in LessonStatus.values)
              (status.apiValue, status.label),
          ],
          (value) =>
              _status = value == null ? null : LessonStatus.fromApi(value),
        ),
        if (choices.students.isNotEmpty)
          _dropdown(
            'Оқушы',
            _studentId,
            choices.students,
            (v) => _studentId = v,
          ),
        if (choices.classes.isNotEmpty)
          _dropdown('Сынып', _classId, choices.classes, (v) => _classId = v),
        if (_role == UserRole.admin && choices.teachers.isNotEmpty)
          _dropdown(
            'Мұғалім',
            _teacherId,
            choices.teachers,
            (v) => _teacherId = v,
          ),
        if (choices.subjects.isNotEmpty)
          _dropdown('Пән', _subjectId, choices.subjects, (v) => _subjectId = v),
      ];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final field in fields) SizedBox(width: 200, child: field),
            ],
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () {
                _newestFirst = !_newestFirst;
                _reload();
              },
              icon: Icon(
                _newestFirst ? Icons.arrow_downward : Icons.arrow_upward,
              ),
              label: Text(
                _newestFirst ? 'Соңғысынан бастап' : 'Ертеректен бастап',
              ),
            ),
          ),
        ],
      );
    },
  );

  Widget _dropdown(
    String label,
    String? value,
    List<(String, String)> items,
    void Function(String?) apply,
  ) => DropdownButtonFormField<String?>(
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: label, isDense: true),
    items: [
      const DropdownMenuItem<String?>(child: Text('Барлығы')),
      for (final (id, name) in items)
        DropdownMenuItem<String?>(
          value: id,
          child: Text(name, overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: (selected) {
      apply(selected);
      _reload();
    },
  );

  List<Widget> _list() {
    if (_error != null && _items.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: ErrorView(error: _error, onRetry: _reload),
        ),
      ];
    }
    if (_items.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: _loading
              ? const LoadingView()
              : const EmptyView(
                  icon: Icons.event_note_outlined,
                  message: 'Таңдалған сүзгі бойынша сабақ жоқ',
                ),
        ),
      ];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: AppSizes.screenPadding),
        sliver: SliverList.separated(
          itemCount: _items.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) => _card(_items[index]),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.all(AppSizes.screenPadding),
        sliver: SliverToBoxAdapter(
          child: _page < _totalPages
              ? OutlinedButton(
                  onPressed: _loading ? null : _loadPage,
                  child: Text(_loading ? 'Жүктелуде...' : 'Тағы жүктеу'),
                )
              : const SizedBox.shrink(),
        ),
      ),
    ];
  }

  Widget _card(Lesson lesson) {
    final theme = Theme.of(context);
    final people = [
      if (_role != UserRole.student && lesson.studentName != null)
        lesson.studentName!,
      if (_role != UserRole.teacher && lesson.teacherName != null)
        lesson.teacherName!,
      if (lesson.className != null && _role != UserRole.student)
        lesson.className!,
    ];
    return AppCard(
      onTap: _canChange(lesson) ? () => _changeStatus(lesson) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (lesson.hasHomeVisit)
                const Padding(
                  padding: EdgeInsets.only(right: 6),
                  child: Icon(Icons.home_outlined, size: 18),
                ),
              if (lesson.seriesId != null)
                const Padding(
                  padding: EdgeInsets.only(right: 6),
                  child: Tooltip(
                    message: 'Кезең кестесінен',
                    child: Icon(Icons.event_repeat_outlined, size: 18),
                  ),
                ),
              Expanded(
                child: Text(lesson.subject, style: theme.textTheme.titleMedium),
              ),
              LessonStatusChip(status: lesson.status),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${DateFormatter.date(lesson.date)}, ${lesson.startTime}–${lesson.endTime}',
          ),
          if (people.isNotEmpty)
            Text(people.join(' · '), style: theme.textTheme.bodySmall),
          if (lesson.topic.isNotEmpty)
            Text('Тақырып: ${lesson.topic}', style: theme.textTheme.bodySmall),
          if (lesson.comment != null)
            Text(lesson.comment!, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

class LessonStatusChip extends StatelessWidget {
  const LessonStatusChip({required this.status, super.key});
  final LessonStatus status;

  static Color colorOf(LessonStatus status) => switch (status) {
    LessonStatus.planned => AppColors.info,
    LessonStatus.held => AppColors.success,
    LessonStatus.cancelled => AppColors.secondaryText,
    LessonStatus.notHeld => AppColors.warning,
  };

  @override
  Widget build(BuildContext context) {
    final color = colorOf(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _StatusSheet extends StatefulWidget {
  const _StatusSheet({required this.lesson});
  final Lesson lesson;
  @override
  State<_StatusSheet> createState() => _StatusSheetState();
}

class _StatusSheetState extends State<_StatusSheet> {
  late LessonStatus _status = widget.lesson.status;
  late final _comment = TextEditingController(text: widget.lesson.comment);

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      AppSizes.screenPadding,
      18,
      AppSizes.screenPadding,
      MediaQuery.viewInsetsOf(context).bottom + 18,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Сабақ мәртебесі', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 6),
        Text(
          '${widget.lesson.subject} · ${DateFormatter.date(widget.lesson.date)}, ${widget.lesson.startTime}',
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final status in LessonStatus.values)
              ChoiceChip(
                label: Text(status.label),
                selected: _status == status,
                onSelected: (_) => setState(() => _status = status),
              ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _comment,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Түсініктеме',
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 14),
        FilledButton(
          onPressed: () =>
              Navigator.pop(context, (_status, _comment.text.trim())),
          child: const Text('Сақтау'),
        ),
      ],
    ),
  );
}
