import 'package:flutter/material.dart';

import '../../app/routes.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/utils/error_text.dart';
import '../../core/utils/validators.dart';
import '../../models/lesson_series.dart';
import '../../repositories/lesson_series_repository.dart';
import '../../services/data_events.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/list_controls.dart';
import '../../shared/widgets/state_views.dart';
import '../../shared/widgets/subject_icon.dart';

/// Кезең кестелері: үлгіні өзгерту болашақ жоспарланған сабақтарға ғана әсер етеді.
class LessonSeriesScreen extends StatefulWidget {
  const LessonSeriesScreen({this.focusSeriesId, super.key});

  /// Берілсе, сол кестенің өзгерту терезесі бірден ашылады.
  final String? focusSeriesId;

  @override
  State<LessonSeriesScreen> createState() => _LessonSeriesScreenState();
}

class _LessonSeriesScreenState extends State<LessonSeriesScreen>
    with ReloadOnDataChange {
  final _repository = LessonSeriesRepository();
  String _sort = 'end_desc';
  String? _studentId;
  String? _teacherId;
  String? _subjectId;

  /// Сүзгі нұсқалары сүзгісіз тізімнен жиналады.
  List<(String, String)> _students = const [];
  List<(String, String)> _teachers = const [];
  List<(String, String)> _subjects = const [];
  late Future<List<LessonSeries>> _series = _load();
  late String? _focusId = widget.focusSeriesId;

  @override
  void initState() {
    super.initState();
    _openFocused();
  }

  /// Сабақ кестесінен келгенде: тиісті кезең кестесін өзгерту терезесін ашады.
  Future<void> _openFocused() async {
    final id = _focusId;
    if (id == null) return;
    _focusId = null;
    try {
      final item = (await _series).where((s) => s.id == id).firstOrNull;
      if (item != null && mounted) await _edit(item);
    } catch (_) {
      // Қате тізім экранында көрсетіледі.
    }
  }

  bool get _unfiltered =>
      _studentId == null && _teacherId == null && _subjectId == null;

  Future<List<LessonSeries>> _load() async {
    final items = await _repository.list(
      studentId: _studentId,
      teacherId: _teacherId,
      subjectId: _subjectId,
      sort: _sort,
    );
    if (_unfiltered) {
      List<(String, String)> options(Iterable<(String?, String)> pairs) {
        final seen = <String, String>{
          for (final (id, name) in pairs) ?id: name,
        };
        return sortedByName(
          seen.entries,
          (item) => item.value,
        ).map((item) => (item.key, item.value)).toList();
      }

      _students = options(items.map((i) => (i.studentId, i.studentName)));
      _teachers = options(items.map((i) => (i.teacherId, i.teacherName)));
      _subjects = options(items.map((i) => (i.subjectId, i.subject)));
    }
    return items;
  }

  void _reload(void Function() change) => setState(() {
    change();
    _series = _load();
  });

  @override
  void onDataChanged() => setState(() {
    _series = _load();
  });

  static DateTime _today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  Future<void> _edit(LessonSeries item) async {
    final result = await showModalBottomSheet<_SeriesChange>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _EditSheet(series: item),
    );
    if (result == null) return;
    try {
      await _repository.update(
        item.id,
        from: result.from,
        endDate: result.endDate,
        weekdays: result.weekdays,
        startTime: result.startTime,
        durationMinutes: result.duration,
      );
      if (mounted) showMessage(context, 'Болашақ сабақтар жаңартылды.');
    } on SeriesConflictException catch (error) {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Өзгеріс сақталмады'),
          content: Text(
            '${error.message}\n\n'
            '${error.conflicts.take(10).map((item) => DateFormatter.date(item.date)).join(', ')}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Түсінікті'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    }
  }

  Future<void> _deleteFuture(LessonSeries item) async {
    final today = _today();
    final confirmed = await confirmAction(
      context,
      message:
          '«${item.studentName} · ${item.subject}» кестесінің бүгіннен бастап '
          'барлық жоспарланған сабақтары жойылсын ба? Өткен сабақтар журналда қалады.',
    );
    if (!confirmed) return;
    try {
      await _repository.deleteFuture(item.id, today);
      if (mounted) showMessage(context, 'Болашақ сабақтар жойылды.');
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () =>
          Navigator.pushNamed(context, AppRoutes.createLesson, arguments: true),
      icon: const Icon(Icons.add),
      label: const Text('Кесте құру'),
    ),
    body: SafeArea(
      child: FutureBuilder<List<LessonSeries>>(
        future: _series,
        builder: (context, snapshot) {
          final Widget body;
          if (snapshot.hasError) {
            body = ErrorView(error: snapshot.error, onRetry: onDataChanged);
          } else if (!snapshot.hasData) {
            body = const LoadingView();
          } else if (snapshot.data!.isEmpty) {
            body = _unfiltered
                ? const EmptyView(
                    icon: Icons.event_repeat_outlined,
                    message: 'Кезең кестелері әзірге жоқ',
                    hint: '«Кесте құру» батырмасымен апта күндеріне сабақ қосыңыз.',
                  )
                : const EmptyView(
                    icon: Icons.search_off,
                    message: 'Сүзгіге сай кесте жоқ',
                  );
          } else {
            final items = snapshot.data!;
            body = ListView.separated(
              padding: const EdgeInsets.only(bottom: 90),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) => _card(items[index]),
            );
          }
          return Padding(
            padding: const EdgeInsets.all(AppSizes.screenPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AppHeader(title: 'Кезең кестелері'),
                const SizedBox(height: 8),
                _infoBanner(),
                const SizedBox(height: 8),
                ListToolbar(
                  padding: const EdgeInsets.only(bottom: 8),
                  filters: [
                    FilterMenuChip<String>(
                      label: 'Оқушы',
                      icon: Icons.person_outline,
                      value: _studentId,
                      options: _students,
                      onChanged: (value) => _reload(() => _studentId = value),
                    ),
                    FilterMenuChip<String>(
                      label: 'Мұғалім',
                      icon: Icons.co_present_outlined,
                      value: _teacherId,
                      options: _teachers,
                      onChanged: (value) => _reload(() => _teacherId = value),
                    ),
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
                    options: const [
                      SortOption('end_desc', 'Аяқталуы бойынша: кейінгісі'),
                      SortOption('start_desc', 'Басталуы бойынша: жаңасы'),
                      SortOption('start_asc', 'Басталуы бойынша: ескісі'),
                      SortOption('student', 'Оқушы бойынша'),
                    ],
                    onChanged: (value) => _reload(() => _sort = value),
                  ),
                ),
                Expanded(child: body),
              ],
            ),
          );
        },
      ),
    ),
  );

  Widget _infoBanner() => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.banner,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.info_outline, size: 20, color: AppColors.darkGreen),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            'Кезең кестесі сабақтарды апта күндері бойынша автоматты қояды. '
            'Олар бөлек толтырылмайды — барлығы «Сабақ кестесінде» көрінеді.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    ),
  );

  Widget _card(LessonSeries item) {
    final theme = Theme.of(context);
    final finished = item.upcomingLessons == 0;
    final style = subjectStyle(item.subject);
    final done = item.totalLessons - item.upcomingLessons;
    final progress = item.totalLessons == 0 ? 0.0 : done / item.totalLessons;
    return AppCard(
      onTap: () => _edit(item),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SubjectIcon(type: 'school', subject: item.subject),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.subject, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      '${item.studentName} · ${item.teacherName}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Әрекеттер',
                onSelected: (value) =>
                    value == 'edit' ? _edit(item) : _deleteFuture(item),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Өзгерту')),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text('Болашақ сабақтарды жою'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var day = 1; day <= 7; day++)
                if (item.weekdays.contains(day))
                  _dayChip(weekdayShortNames[day - 1], style.color),
              _dayChip(
                '${item.startTime} · ${item.durationMinutes} мин',
                AppColors.secondaryText,
                icon: Icons.schedule,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${DateFormatter.date(item.startDate)} – ${DateFormatter.date(item.endDate)}',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 5,
              color: style.color,
              backgroundColor: style.color.withValues(alpha: 0.12),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            finished
                ? 'Барлығы ${item.totalLessons} сабақ, алдағысы жоқ'
                : 'Барлығы ${item.totalLessons}, алдағы ${item.upcomingLessons}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: finished ? AppColors.secondaryText : AppColors.success,
            ),
          ),
        ],
      ),
    );
  }

  Widget _dayChip(String text, Color color, {IconData? icon}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
        ],
        Text(
          text,
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}

typedef _SeriesChange = ({
  DateTime from,
  DateTime endDate,
  Set<int> weekdays,
  String startTime,
  int duration,
});

class _EditSheet extends StatefulWidget {
  const _EditSheet({required this.series});
  final LessonSeries series;
  @override
  State<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<_EditSheet> {
  static const _durations = [30, 40, 45, 60, 90, 120];

  final _formKey = GlobalKey<FormState>();
  late final _start = TextEditingController(text: widget.series.startTime);
  late final Set<int> _weekdays = {...widget.series.weekdays};
  late int _duration = widget.series.durationMinutes;
  late DateTime _from = _LessonSeriesScreenState._today();
  late DateTime _end = widget.series.endDate;

  @override
  void dispose() {
    _start.dispose();
    super.dispose();
  }

  Future<DateTime?> _pick(DateTime initial) => showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: DateTime(initial.year - 5),
    lastDate: DateTime(initial.year + 5),
  );

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      AppSizes.screenPadding,
      18,
      AppSizes.screenPadding,
      MediaQuery.viewInsetsOf(context).bottom + 18,
    ),
    child: Form(
      key: _formKey,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Кестені өзгерту',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 6),
            Text(
              'Өзгеріс таңдалған күннен бастап жоспарланған сабақтарға ғана қолданылады. '
              'Өткен, белгіленген және бөлек өзгертілген сабақтар сақталады.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Қай күннен бастап'),
              subtitle: Text(DateFormatter.date(_from)),
              onTap: () async {
                final picked = await _pick(_from);
                if (picked != null) setState(() => _from = picked);
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Кесте аяқталатын күн'),
              subtitle: Text(DateFormatter.date(_end)),
              onTap: () async {
                final picked = await _pick(_end);
                if (picked != null) setState(() => _end = picked);
              },
            ),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (var day = 1; day <= 7; day++)
                  FilterChip(
                    label: Text(weekdayShortNames[day - 1]),
                    selected: _weekdays.contains(day),
                    onSelected: (selected) => setState(() {
                      if (selected) {
                        _weekdays.add(day);
                      } else {
                        _weekdays.remove(day);
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _start,
                    decoration: const InputDecoration(
                      labelText: 'Басталу уақыты',
                    ),
                    validator: Validators.time,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<int>(
                    initialValue: _durations.contains(_duration)
                        ? _duration
                        : null,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Ұзақтығы'),
                    items: [
                      for (final minutes in {..._durations, _duration})
                        DropdownMenuItem(
                          value: minutes,
                          child: Text('$minutes мин'),
                        ),
                    ],
                    onChanged: (value) =>
                        setState(() => _duration = value ?? _duration),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: () {
                if (!_formKey.currentState!.validate()) return;
                if (_weekdays.isEmpty) {
                  showMessage(context, 'Апта күндерін таңдаңыз.');
                  return;
                }
                Navigator.pop<_SeriesChange>(context, (
                  from: _from,
                  endDate: _end,
                  weekdays: _weekdays,
                  startTime: _start.text.trim(),
                  duration: _duration,
                ));
              },
              child: const Text('Сақтау'),
            ),
          ],
        ),
      ),
    ),
  );
}
