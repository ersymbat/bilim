import 'package:flutter/material.dart';

import '../../app/routes.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/utils/error_text.dart';
import '../../models/app_user.dart';
import '../../models/home_visit.dart';
import '../../models/lesson.dart';
import '../../repositories/home_visit_repository.dart';
import '../../repositories/schedule_repository.dart';
import '../../services/auth_session.dart';
import '../../services/data_events.dart';
import '../../services/home_visit_tools.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/state_views.dart';
import '../../shared/widgets/subject_icon.dart';

class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({
    this.showBack = true,
    this.fullWeek = false,
    super.key,
  });
  final bool showBack;
  final bool fullWeek;
  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen>
    with ReloadOnDataChange {
  final _repository = ScheduleRepository();
  final _visits = HomeVisitRepository();
  final _tools = HomeVisitTools();
  late List<DateTime> _week;
  late DateTime _date;
  late Future<List<(DateTime, List<Lesson>)>> _lessons;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _date = DateTime(now.year, now.month, now.day);
    _setWeekFor(_date);
    _lessons = _load();
  }

  void _setWeekFor(DateTime date) {
    final monday = date.subtract(Duration(days: date.weekday - 1));
    _week = List.generate(
      7,
      (index) => DateTime(monday.year, monday.month, monday.day + index),
    );
  }

  Future<List<Lesson>> _loadDay(DateTime date) {
    final user = AuthSession.current;
    return switch (user?.role) {
      UserRole.admin => _repository.getLessons(date),
      UserRole.teacher when user?.teacherId != null =>
        _repository.getLessonsForTeacher(date, user!.teacherId!),
      UserRole.student when user?.studentId != null => _repository.getLessons(
        date,
        studentId: user!.studentId!,
      ),
      _ => Future.value(const <Lesson>[]),
    };
  }

  Future<List<(DateTime, List<Lesson>)>> _load() async {
    final days = widget.fullWeek ? _week : [_date];
    return [for (final day in days) (day, await _loadDay(day))];
  }

  @override
  void onDataChanged() => setState(() {
    _lessons = _load();
  });

  void _shiftWeek(int weeks) => setState(() {
    _date = DateTime(_date.year, _date.month, _date.day + 7 * weeks);
    _setWeekFor(_date);
    _lessons = _load();
  });

  @override
  Widget build(BuildContext context) {
    final isAdmin = AuthSession.current?.role == UserRole.admin;
    final content = SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSizes.screenPadding,
          12,
          AppSizes.screenPadding,
          12,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppHeader(
              title: widget.fullWeek ? 'Апталық кесте' : 'Сабақ кестесі',
              showBack: widget.showBack,
            ),
            if (isAdmin) ...[
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: _addMenu,
                icon: const Icon(Icons.add_circle_outline),
                label: const Text('Сабақ қосу'),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                IconButton(
                  tooltip: 'Алдыңғы апта',
                  onPressed: () => _shiftWeek(-1),
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: Text(
                    '${DateFormatter.date(_week.first)} – ${DateFormatter.date(_week.last)}',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                IconButton(
                  tooltip: 'Келесі апта',
                  onPressed: () => _shiftWeek(1),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            if (!widget.fullWeek) ...[const SizedBox(height: 4), _dayPicker()],
            const SizedBox(height: 14),
            Expanded(
              child: FutureBuilder<List<(DateTime, List<Lesson>)>>(
                future: _lessons,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return ErrorView(
                      error: snapshot.error,
                      onRetry: onDataChanged,
                    );
                  }
                  if (!snapshot.hasData) return const LoadingView();
                  final days = snapshot.data!
                      .where((day) => day.$2.isNotEmpty)
                      .toList();
                  if (days.isEmpty) {
                    return EmptyView(
                      icon: Icons.event_available_outlined,
                      message: widget.fullWeek
                          ? 'Бұл аптаға сабақ жоспарланбаған'
                          : 'Бұл күнге сабақ жоспарланбаған',
                    );
                  }
                  return ListView(
                    children: [
                      for (final (day, lessons) in days) ...[
                        if (widget.fullWeek)
                          Padding(
                            padding: const EdgeInsets.only(top: 8, bottom: 8),
                            child: Text(
                              '${_weekday(day.weekday - 1)}, ${DateFormatter.date(day)}',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                        for (final lesson in lessons)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _LessonCard(
                              lesson: lesson,
                              onTap: () => _showLesson(lesson),
                            ),
                          ),
                      ],
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            if (!widget.fullWeek)
              OutlinedButton(
                onPressed: () =>
                    Navigator.pushNamed(context, AppRoutes.fullSchedule),
                child: const Text('Апталық кестені көру'),
              ),
          ],
        ),
      ),
    );
    return widget.showBack ? Scaffold(body: content) : content;
  }

  Widget _dayPicker() => SizedBox(
    height: 72,
    child: Row(
      children: [
        for (var index = 0; index < _week.length; index++)
          Expanded(child: _dayCell(index)),
      ],
    ),
  );

  Widget _dayCell(int index) {
    final date = _week[index];
    final selected = date == _date;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => setState(() {
          _date = date;
          _lessons = _load();
        }),
        child: Container(
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : AppColors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                _weekday(index),
                style: TextStyle(
                  color: selected ? AppColors.white : AppColors.secondaryText,
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                '${date.day}',
                style: TextStyle(
                  color: selected ? AppColors.white : AppColors.text,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _weekday(int index) =>
      const ['Дс', 'Сс', 'Ср', 'Бс', 'Жм', 'Сб', 'Жк'][index];

  /// Бір сабақ та, қайталанатын кесте де осы жерден қосылады.
  Future<void> _addMenu() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.event_outlined),
              title: const Text('Бір реттік сабақ'),
              subtitle: const Text('Бір күнге бір сабақ'),
              onTap: () => Navigator.pop(sheetContext, 'one'),
            ),
            ListTile(
              leading: const Icon(Icons.event_repeat_outlined),
              title: const Text('Қайталанатын кесте'),
              subtitle: const Text('Апта күндері бойынша бірнеше сабақ бірден'),
              onTap: () => Navigator.pop(sheetContext, 'period'),
            ),
            ListTile(
              leading: const Icon(Icons.list_alt_outlined),
              title: const Text('Кезең кестелерін басқару'),
              subtitle: const Text('Бар кестелерді өзгерту немесе тоқтату'),
              onTap: () => Navigator.pop(sheetContext, 'manage'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case 'one':
        await Navigator.pushNamed(context, AppRoutes.createLesson);
      case 'period':
        await Navigator.pushNamed(
          context,
          AppRoutes.createLesson,
          arguments: true,
        );
      case 'manage':
        await Navigator.pushNamed(context, AppRoutes.lessonSeries);
    }
  }

  Future<void> _deleteLesson(Lesson lesson) async {
    final confirmed = await confirmAction(
      context,
      message: lesson.seriesId == null
          ? '«${lesson.subject}» сабағы кестеден жойылсын ба?'
          : 'Тек осы күнгі «${lesson.subject}» сабағы жойылады. '
                'Кезең кестесінің басқа сабақтары сақталады.',
    );
    if (!confirmed) return;
    try {
      await _repository.delete(lesson.id);
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    }
  }

  Future<void> _showLesson(Lesson lesson) async {
    final HomeVisit? visit;
    try {
      visit = await _visits.getByLessonId(lesson.id);
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
      return;
    }
    if (mounted) await _lessonSheet(lesson, visit);
  }

  Future<void> _lessonSheet(Lesson lesson, HomeVisit? visit) async {
    final role = AuthSession.current?.role;
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSizes.screenPadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SubjectIcon(type: lesson.iconType, subject: lesson.subject),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      lesson.subject,
                      style: Theme.of(sheetContext).textTheme.titleLarge,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (lesson.seriesId != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.event_repeat_outlined,
                        size: 16,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Қайталанатын кестенің сабағы',
                        style: Theme.of(sheetContext).textTheme.bodySmall
                            ?.copyWith(color: AppColors.primary),
                      ),
                    ],
                  ),
                ),
              Text(
                '${DateFormatter.date(lesson.date)}, ${lesson.startTime}–${lesson.endTime}',
              ),
              if (role != UserRole.student && lesson.studentName != null)
                Text('Оқушы: ${lesson.studentName}'),
              if (role != UserRole.teacher && lesson.teacherName != null)
                Text('Мұғалім: ${lesson.teacherName}'),
              if (lesson.topic.isNotEmpty) Text('Тақырып: ${lesson.topic}'),
              Text('Форматы: ${lesson.lessonFormat}'),
              if (visit != null) ...[
                const SizedBox(height: 8),
                Text('Мекенжай: ${visit.address}'),
                if (role != UserRole.student)
                  OutlinedButton.icon(
                    onPressed: () async {
                      final opened = await _tools.open2Gis(visit);
                      if (!opened && sheetContext.mounted) {
                        showMessage(
                          sheetContext,
                          '2GIS ашылмады. Интернет байланысын тексеріңіз.',
                        );
                      }
                    },
                    icon: const Icon(Icons.directions),
                    label: const Text('Маршрут'),
                  ),
              ],
              if (role == UserRole.admin) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          Navigator.pushNamed(
                            context,
                            AppRoutes.createLesson,
                            arguments: lesson,
                          );
                        },
                        icon: const Icon(Icons.edit_outlined),
                        label: Text(
                          lesson.seriesId == null ? 'Өзгерту' : 'Тек осы күн',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          _deleteLesson(lesson);
                        },
                        icon: const Icon(Icons.delete_outline),
                        label: Text(
                          lesson.seriesId == null ? 'Жою' : 'Осыны жою',
                        ),
                      ),
                    ),
                  ],
                ),
                if (lesson.seriesId != null) ...[
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      Navigator.pushNamed(
                        context,
                        AppRoutes.lessonSeries,
                        arguments: lesson.seriesId,
                      );
                    },
                    icon: const Icon(Icons.event_repeat_outlined),
                    label: const Text('Бүкіл кестені өзгерту'),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _LessonCard extends StatelessWidget {
  const _LessonCard({required this.lesson, required this.onTap});
  final Lesson lesson;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final role = AuthSession.current?.role;
    final person = role == UserRole.student
        ? lesson.teacherName
        : lesson.studentName;
    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          SubjectIcon(type: lesson.iconType, subject: lesson.subject),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  lesson.subject,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Text('${lesson.startTime}–${lesson.endTime}'),
                    if (lesson.seriesId != null) ...[
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.event_repeat_outlined,
                        size: 15,
                        color: AppColors.secondaryText,
                      ),
                    ],
                  ],
                ),
                if (person != null)
                  Text(person, style: Theme.of(context).textTheme.bodySmall),
                if (lesson.topic.isNotEmpty)
                  Text(
                    lesson.topic,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
