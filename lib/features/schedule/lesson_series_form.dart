import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/utils/error_text.dart';
import '../../core/utils/validators.dart';
import '../../models/lesson_series.dart';
import '../../models/school_structure.dart';
import '../../models/student.dart';
import '../../models/teacher.dart';
import '../../repositories/lesson_series_repository.dart';
import '../../shared/widgets/state_views.dart';

/// Кезеңге кесте: таңдалған апта күндеріне сабақтар автоматты түрде жасалады.
/// Бірнеше оқушы — топтық сабақ: әр оқушыға өз сабағы, мұғалімге бір уақыт.
class LessonSeriesForm extends StatefulWidget {
  const LessonSeriesForm({
    required this.students,
    required this.teachers,
    required this.subjects,
    required this.header,
    super.key,
  });

  final List<Student> students;
  final List<Teacher> teachers;
  final List<Subject> subjects;

  /// Тақырып пен режим ауыстырғышы.
  final Widget header;

  @override
  State<LessonSeriesForm> createState() => _LessonSeriesFormState();
}

class _LessonSeriesFormState extends State<LessonSeriesForm> {
  static const _durations = [30, 40, 45, 60, 90, 120];

  final _repository = LessonSeriesRepository();
  final _formKey = GlobalKey<FormState>();
  final _start = TextEditingController(text: '15:00');
  final _topic = TextEditingController();
  final _format = TextEditingController(text: 'Жеке сабақ');
  final _comment = TextEditingController();
  final Set<String> _studentIds = {};
  final Set<int> _weekdays = {};
  final Set<DateTime> _excluded = {};
  String? _teacherId;
  String? _subjectId;

  List<Subject> get _ownSubjects {
    final teacher = widget.teachers
        .where((item) => item.id == _teacherId)
        .firstOrNull;
    return teacher == null ? const [] : teacher.ownSubjects(widget.subjects);
  }

  int _duration = 45;
  late DateTime _from = _today();
  late DateTime _to = _from.add(const Duration(days: 60));
  SeriesPreview? _preview;
  List<SeriesConflict> _conflicts = const [];
  bool _busy = false;

  static DateTime _today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  @override
  void dispose() {
    for (final controller in [_start, _topic, _format, _comment]) {
      controller.dispose();
    }
    super.dispose();
  }

  bool _validate() {
    if (!_formKey.currentState!.validate()) return false;
    if (_studentIds.isEmpty) {
      showMessage(context, 'Кемінде бір оқушыны таңдаңыз.');
      return false;
    }
    if (_weekdays.isEmpty) {
      showMessage(context, 'Апта күндерін таңдаңыз.');
      return false;
    }
    if (_to.isBefore(_from)) {
      showMessage(context, 'Аяқталу күні басталу күнінен кейін болуы керек.');
      return false;
    }
    return true;
  }

  /// Өзгерген параметрлер бұрынғы алдын ала қарауды жарамсыз етеді.
  void _changed(VoidCallback change) => setState(() {
    change();
    _preview = null;
    _conflicts = const [];
  });

  Future<void> _showPreview() async {
    if (!_validate()) return;
    setState(() => _busy = true);
    try {
      final preview = await _repository.preview(
        studentIds: _studentIds.toList(),
        teacherId: _teacherId!,
        subjectId: _subjectId!,
        startDate: _from,
        endDate: _to,
        weekdays: _weekdays,
        startTime: _start.text.trim(),
        durationMinutes: _duration,
        excludedDates: _excluded,
      );
      if (mounted) {
        setState(() {
          _preview = preview;
          _conflicts = preview.conflicts;
        });
      }
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _create() async {
    if (!_validate()) return;
    setState(() => _busy = true);
    try {
      final count = await _repository.create(
        studentIds: _studentIds.toList(),
        teacherId: _teacherId!,
        subjectId: _subjectId!,
        startDate: _from,
        endDate: _to,
        weekdays: _weekdays,
        startTime: _start.text.trim(),
        durationMinutes: _duration,
        topic: _topic.text.trim().isEmpty ? null : _topic.text.trim(),
        lessonFormat: _format.text.trim().isEmpty ? null : _format.text.trim(),
        comment: _comment.text.trim().isEmpty ? null : _comment.text.trim(),
        excludedDates: _excluded,
      );
      if (!mounted) return;
      showMessage(context, '$count сабақ кестеге қосылды.');
      Navigator.pop(context, true);
    } on SeriesConflictException catch (error) {
      if (mounted) {
        setState(() => _conflicts = error.conflicts);
        showMessage(context, error.message);
      }
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Қиылысатын күндерді өткізіп жіберу: қалғаны кестеге жасалады.
  void _excludeConflicts() => _changed(() {
    _excluded.addAll(_conflicts.map((item) => item.date));
  });

  Future<void> _pickDate(bool start) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: start ? _from : _to,
      firstDate: DateTime(_today().year - 5),
      lastDate: _today().add(const Duration(days: 3650)),
    );
    if (picked == null) return;
    _changed(() {
      if (start) {
        _from = picked;
        if (_to.isBefore(_from)) _to = _from;
      } else {
        _to = picked;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(AppSizes.screenPadding),
        children: [
          widget.header,
          const SizedBox(height: 14),
          Text('Оқушылар', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            'Бірнеше оқушы таңдасаңыз, бұл топтық сабақ болады.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final student in widget.students)
                FilterChip(
                  label: Text(student.fullName),
                  selected: _studentIds.contains(student.id),
                  onSelected: (selected) => _changed(() {
                    if (selected) {
                      _studentIds.add(student.id);
                    } else {
                      _studentIds.remove(student.id);
                    }
                  }),
                ),
            ],
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            initialValue: _teacherId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Мұғалім'),
            items: [
              for (final item in widget.teachers)
                DropdownMenuItem(
                  value: item.id,
                  child: Text(item.fullName, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (value) => _changed(() {
              _teacherId = value;
              // Мұғалім өз пәнінен ғана сабақ береді.
              final own = _ownSubjects;
              if (!own.any((item) => item.id == _subjectId)) {
                _subjectId = own.length == 1 ? own.first.id : null;
              }
            }),
            validator: (value) => value == null ? 'Мұғалімді таңдаңыз' : null,
          ),
          const SizedBox(height: 12),
          if (_teacherId == null)
            const InputDecorator(
              decoration: InputDecoration(labelText: 'Пән'),
              child: Text('Алдымен мұғалімді таңдаңыз'),
            )
          else if (_ownSubjects.isEmpty)
            InputDecorator(
              decoration: const InputDecoration(labelText: 'Пән'),
              child: Text(
                'Бұл мұғалімге пән тағайындалмаған. «Мұғалімдер» бөлімінде пән қосыңыз.',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            )
          else
            DropdownButtonFormField<String>(
              key: ValueKey('subject-$_teacherId'),
              initialValue: _subjectId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Пән'),
              items: [
                for (final item in _ownSubjects)
                  DropdownMenuItem(
                    value: item.id,
                    child: Text(item.name, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (value) => _changed(() => _subjectId = value),
              validator: (value) => value == null ? 'Пәнді таңдаңыз' : null,
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Басталуы'),
                  subtitle: Text(DateFormatter.date(_from)),
                  onTap: () => _pickDate(true),
                ),
              ),
              Expanded(
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Аяқталуы'),
                  subtitle: Text(DateFormatter.date(_to)),
                  onTap: () => _pickDate(false),
                ),
              ),
            ],
          ),
          Text('Апта күндері', style: theme.textTheme.titleMedium),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var day = 1; day <= 7; day++)
                FilterChip(
                  label: Text(weekdayShortNames[day - 1]),
                  selected: _weekdays.contains(day),
                  onSelected: (selected) => _changed(() {
                    if (selected) {
                      _weekdays.add(day);
                    } else {
                      _weekdays.remove(day);
                    }
                  }),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _start,
                  keyboardType: TextInputType.datetime,
                  decoration: const InputDecoration(
                    labelText: 'Басталу уақыты',
                    hintText: '15:00',
                  ),
                  validator: Validators.time,
                  onChanged: (_) => _changed(() {}),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButtonFormField<int>(
                  initialValue: _duration,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Ұзақтығы'),
                  items: [
                    for (final minutes in _durations)
                      DropdownMenuItem(
                        value: minutes,
                        child: Text('$minutes мин'),
                      ),
                  ],
                  onChanged: (value) => _changed(() => _duration = value ?? 45),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _topic,
            decoration: const InputDecoration(labelText: 'Тақырып'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _format,
            decoration: const InputDecoration(labelText: 'Сабақ форматы'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _comment,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Түсініктеме'),
          ),
          if (_excluded.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Өткізілетін күндер: ${(_excluded.toList()..sort()).map(DateFormatter.date).join(', ')}',
              style: theme.textTheme.bodySmall,
            ),
          ],
          if (_preview != null) ...[
            const SizedBox(height: 12),
            Text(
              'Әр оқушыға ${_preview!.dates.length} сабақ жасалады.',
              style: theme.textTheme.titleMedium,
            ),
          ],
          if (_conflicts.isNotEmpty) ...[
            const SizedBox(height: 12),
            _ConflictList(conflicts: _conflicts),
            const SizedBox(height: 6),
            OutlinedButton(
              onPressed: _busy ? null : _excludeConflicts,
              child: const Text('Қиылысатын күндерді өткізіп жіберу'),
            ),
          ],
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: _busy ? null : _showPreview,
            icon: const Icon(Icons.preview_outlined),
            label: const Text('Алдын ала қарау'),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: _busy ? null : _create,
            icon: const Icon(Icons.event_repeat_outlined),
            label: Text(_busy ? 'Күте тұрыңыз...' : 'Кестені құру'),
          ),
        ],
      ),
    );
  }
}

class _ConflictList extends StatelessWidget {
  const _ConflictList({required this.conflicts});
  final List<SeriesConflict> conflicts;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.error.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Қиылысатын күндер (${conflicts.length})',
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(color: AppColors.error),
        ),
        const SizedBox(height: 6),
        for (final item in conflicts.take(20))
          Text(
            '${DateFormatter.date(item.date)}: '
            '${item.kind == SeriesConflictKind.teacher ? 'мұғалім бос емес' : '${item.studentName ?? 'оқушы'} бос емес'}',
          ),
        if (conflicts.length > 20) Text('тағы ${conflicts.length - 20}...'),
      ],
    ),
  );
}
