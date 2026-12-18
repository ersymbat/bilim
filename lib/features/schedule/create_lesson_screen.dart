import 'package:flutter/material.dart';

import '../../core/constants/app_sizes.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/utils/error_text.dart';
import '../../core/utils/validators.dart';
import '../../models/lesson.dart';
import '../../models/school_structure.dart';
import '../../models/student.dart';
import '../../models/teacher.dart';
import '../../repositories/schedule_repository.dart';
import '../../repositories/school_repository.dart';
import '../../repositories/student_repository.dart';
import '../../repositories/teacher_repository.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/state_views.dart';
import '../../shared/widgets/subject_icon.dart';
import 'lesson_series_form.dart';

class CreateLessonScreen extends StatefulWidget {
  const CreateLessonScreen({
    this.lesson,
    this.startAsPeriod = false,
    super.key,
  });

  /// Берілсе, бар сабақ өңделеді.
  final Lesson? lesson;

  /// Жаңа сабақ «апта күндері бойынша» режимінде ашылады.
  final bool startAsPeriod;

  @override
  State<CreateLessonScreen> createState() => _CreateLessonScreenState();
}

class _CreateLessonScreenState extends State<CreateLessonScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _topic = TextEditingController(text: widget.lesson?.topic);
  late final _start = TextEditingController(
    text: widget.lesson?.startTime ?? '16:00',
  );
  late final _end = TextEditingController(
    text: widget.lesson?.endTime ?? '17:00',
  );
  late final _format = TextEditingController(
    text: widget.lesson?.lessonFormat ?? 'Жеке сабақ',
  );
  late final _comment = TextEditingController(text: widget.lesson?.comment);
  late Future<(List<Student>, List<Teacher>, List<Subject>)> _data =
      _loadData();
  late String? _studentId = widget.lesson?.studentId;
  late String? _teacherId = widget.lesson?.teacherId;
  late String? _subject = widget.lesson?.subject;
  late DateTime _date = widget.lesson?.date ?? DateTime.now();
  bool _saving = false;

  /// Жаңа сабақ: бір рет немесе кезеңге апта күндері бойынша.
  late bool _period = widget.startAsPeriod && widget.lesson == null;

  Future<(List<Student>, List<Teacher>, List<Subject>)> _loadData() async => (
    await StudentRepository().getAll(),
    await TeacherRepository().getAll(),
    await SchoolRepository().getSubjects(),
  );

  @override
  void dispose() {
    for (final controller in [_topic, _start, _end, _format, _comment]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ScheduleRepository().createLesson(
        Lesson(
          id: widget.lesson?.id ?? '',
          date: _date,
          startTime: _start.text.trim(),
          endTime: _end.text.trim(),
          subject: _subject!,
          iconType: iconTypeForSubject(_subject!),
          teacherId: _teacherId,
          topic: _topic.text.trim(),
          lessonFormat: _format.text.trim(),
          comment: _comment.text.trim().isEmpty ? null : _comment.text.trim(),
        ),
        studentId: _studentId!,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        showMessage(
          context,
          error is ArgumentError
              ? 'Уақыт аралығы дұрыс емес: басталуы аяқталуынан ерте болуы керек.'
              : errorText(error),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _header() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AppHeader(
        title: widget.lesson == null ? 'Жаңа сабақ қосу' : 'Сабақты өзгерту',
      ),
      if (widget.lesson == null) ...[
        const SizedBox(height: 12),
        SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(
              value: false,
              icon: Icon(Icons.event_outlined),
              label: Text('Бір реттік'),
            ),
            ButtonSegment(
              value: true,
              icon: Icon(Icons.event_repeat_outlined),
              label: Text('Қайталанатын'),
            ),
          ],
          selected: {_period},
          onSelectionChanged: (value) => setState(() => _period = value.first),
        ),
        const SizedBox(height: 8),
        Text(
          _period
              ? 'Таңдалған апта күндеріне сабақтар кезеңнің соңына дейін '
                    'автоматты қойылады. Барлығы «Сабақ кестесінде» көрінеді.'
              : 'Бір күнге бір сабақ қосылады.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    ],
  );

  Widget _dropdown(
    String label,
    String? value,
    List<(String, String)> items,
    ValueChanged<String?> onChanged,
    String error,
  ) => DropdownButtonFormField<String>(
    initialValue: items.any((item) => item.$1 == value) ? value : null,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: [
      for (final (id, name) in items)
        DropdownMenuItem(
          value: id,
          child: Text(name, overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: onChanged,
    validator: (selected) => selected == null ? error : null,
  );

  List<Subject> _ownSubjects(List<Teacher> teachers, List<Subject> subjects) {
    final teacher = teachers.where((item) => item.id == _teacherId).firstOrNull;
    return teacher == null ? const [] : teacher.ownSubjects(subjects);
  }

  /// Пән тізімі таңдалған мұғалімнің пәндерімен шектеледі.
  Widget _subjectPicker(List<Teacher> teachers, List<Subject> subjects) {
    if (_teacherId == null) {
      return const InputDecorator(
        decoration: InputDecoration(labelText: 'Пән'),
        child: Text('Алдымен мұғалімді таңдаңыз'),
      );
    }
    final own = _ownSubjects(teachers, subjects);
    if (own.isEmpty) {
      return InputDecorator(
        decoration: const InputDecoration(labelText: 'Пән'),
        child: Text(
          'Бұл мұғалімге пән тағайындалмаған. «Мұғалімдер» бөлімінде пән қосыңыз.',
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      );
    }
    // Мұғалім ауысқанда өріс жаңадан құрылады: ескі мән тізімде қалмайды.
    return KeyedSubtree(
      key: ValueKey('subject-$_teacherId'),
      child: _dropdown(
        'Пән',
        _subject,
        [for (final item in own) (item.name, item.name)],
        (value) => setState(() => _subject = value),
        'Пәнді таңдаңыз',
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: FutureBuilder<(List<Student>, List<Teacher>, List<Subject>)>(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ErrorView(
              error: snapshot.error,
              onRetry: () => setState(() {
                _data = _loadData();
              }),
            );
          }
          if (!snapshot.hasData) return const LoadingView();
          final (students, teachers, subjects) = snapshot.data!;
          if (students.isEmpty || teachers.isEmpty || subjects.isEmpty) {
            return const EmptyView(
              icon: Icons.event_busy_outlined,
              message: 'Сабақ қосу үшін деректер жетіспейді',
              hint: 'Алдымен оқушы, мұғалім және пән қосыңыз.',
            );
          }
          if (_period) {
            return LessonSeriesForm(
              students: students,
              teachers: teachers,
              subjects: subjects,
              header: _header(),
            );
          }
          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(AppSizes.screenPadding),
              children: [
                _header(),
                const SizedBox(height: 18),
                _dropdown(
                  'Оқушы',
                  _studentId,
                  [for (final item in students) (item.id, item.fullName)],
                  (value) => setState(() => _studentId = value),
                  'Оқушыны таңдаңыз',
                ),
                const SizedBox(height: 12),
                _dropdown(
                  'Мұғалім',
                  _teacherId,
                  [for (final item in teachers) (item.id, item.fullName)],
                  (value) => setState(() {
                    _teacherId = value;
                    // Мұғалім өз пәнінен ғана сабақ береді.
                    final own = _ownSubjects(teachers, subjects);
                    if (!own.any((item) => item.name == _subject)) {
                      _subject = own.length == 1 ? own.first.name : null;
                    }
                  }),
                  'Мұғалімді таңдаңыз',
                ),
                const SizedBox(height: 12),
                _subjectPicker(teachers, subjects),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _topic,
                  decoration: const InputDecoration(
                    labelText: 'Сабақ тақырыбы',
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Сабақ күні'),
                  subtitle: Text(DateFormatter.date(_date)),
                  trailing: const Icon(Icons.calendar_month_outlined),
                  onTap: () async {
                    final now = DateTime.now();
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _date,
                      // Өткен сабақты есеп үшін тіркеуге болады.
                      firstDate: DateTime(now.year - 5),
                      lastDate: now.add(const Duration(days: 3650)),
                    );
                    if (picked != null) setState(() => _date = picked);
                  },
                ),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _start,
                        keyboardType: TextInputType.datetime,
                        decoration: const InputDecoration(
                          labelText: 'Басталуы',
                          hintText: '16:00',
                        ),
                        validator: Validators.time,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _end,
                        keyboardType: TextInputType.datetime,
                        decoration: const InputDecoration(
                          labelText: 'Аяқталуы',
                          hintText: '17:00',
                        ),
                        validator: Validators.time,
                      ),
                    ),
                  ],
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
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: const Icon(Icons.save_outlined),
                  label: Text(_saving ? 'Сақталуда...' : 'Сабақты сақтау'),
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
}
