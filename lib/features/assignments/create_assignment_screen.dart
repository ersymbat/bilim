import 'package:flutter/material.dart';

import '../../core/constants/app_sizes.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/utils/error_text.dart';
import '../../models/assignment.dart';
import '../../models/school_structure.dart';
import '../../models/student.dart';
import '../../repositories/assignment_repository.dart';
import '../../repositories/school_repository.dart';
import '../../repositories/student_repository.dart';
import '../../services/auth_session.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/state_views.dart';
import '../../shared/widgets/subject_icon.dart';

class CreateAssignmentScreen extends StatefulWidget {
  const CreateAssignmentScreen({super.key});
  @override
  State<CreateAssignmentScreen> createState() => _CreateAssignmentScreenState();
}

class _CreateAssignmentScreenState extends State<CreateAssignmentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _repository = AssignmentRepository();
  late Future<(List<Student>, List<Subject>)> _data = _load();
  final Set<String> _studentIds = {};
  String? _subject;
  DateTime _dueDate = DateTime.now().add(const Duration(days: 7));
  bool _saving = false;

  Future<(List<Student>, List<Subject>)> _load() async {
    final id = AuthSession.current?.teacherId;
    if (id == null) return (const <Student>[], const <Subject>[]);
    return (
      await StudentRepository().getForTeacher(id),
      await SchoolRepository().getSubjectsForTeacher(id),
    );
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_studentIds.isEmpty) {
      showMessage(context, 'Кемінде бір оқушыны таңдаңыз.');
      return;
    }
    final teacherId = AuthSession.current?.teacherId;
    final subject = _subject;
    if (teacherId == null || subject == null) return;
    setState(() => _saving = true);
    try {
      await _repository.createForStudents(
        template: Assignment(
          id: '',
          subject: subject,
          title: _title.text.trim(),
          description: _description.text.trim(),
          dueDate: DateTime(_dueDate.year, _dueDate.month, _dueDate.day),
          status: AssignmentStatus.newTask,
          iconType: iconTypeForSubject(subject),
          teacherId: teacherId,
        ),
        studentIds: _studentIds,
      );
      if (mounted) {
        showMessage(context, 'Тапсырма ${_studentIds.length} оқушыға берілді.');
        Navigator.pop(context, true);
      }
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: FutureBuilder<(List<Student>, List<Subject>)>(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ErrorView(
              error: snapshot.error,
              onRetry: () => setState(() {
                _data = _load();
              }),
            );
          }
          if (!snapshot.hasData) return const LoadingView();
          final (students, subjects) = snapshot.data!;
          if (students.isEmpty || subjects.isEmpty) {
            return EmptyView(
              icon: Icons.assignment_late_outlined,
              message: students.isEmpty
                  ? 'Сізге әлі оқушы тағайындалмаған'
                  : 'Сізге әлі пән тағайындалмаған',
              hint: 'Тапсырма беру үшін әкімшіге хабарласыңыз.',
            );
          }
          _subject ??= subjects.length == 1 ? subjects.first.name : null;
          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(AppSizes.screenPadding),
              children: [
                const AppHeader(title: 'Жаңа тапсырма'),
                const SizedBox(height: 20),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: _subject,
                  decoration: const InputDecoration(labelText: 'Пән'),
                  items: [
                    for (final item in subjects)
                      DropdownMenuItem(
                        value: item.name,
                        child: Text(item.name),
                      ),
                  ],
                  onChanged: (value) => setState(() => _subject = value),
                  validator: (value) => value == null ? 'Пәнді таңдаңыз' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _title,
                  decoration: const InputDecoration(
                    labelText: 'Тапсырма атауы',
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Өрісті толтырыңыз'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _description,
                  minLines: 3,
                  maxLines: 6,
                  decoration: const InputDecoration(
                    labelText: 'Сипаттама',
                    alignLabelWithHint: true,
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Сипаттама жазыңыз'
                      : null,
                ),
                const SizedBox(height: 8),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Орындау мерзімі'),
                  subtitle: Text(DateFormatter.date(_dueDate)),
                  trailing: const Icon(Icons.calendar_today_outlined),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _dueDate,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 3650)),
                    );
                    if (picked != null) setState(() => _dueDate = picked);
                  },
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Оқушылар (${_studentIds.length}/${students.length})',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(() {
                        if (_studentIds.length == students.length) {
                          _studentIds.clear();
                        } else {
                          _studentIds.addAll(students.map((item) => item.id));
                        }
                      }),
                      child: Text(
                        _studentIds.length == students.length
                            ? 'Таңдауды алу'
                            : 'Барлығын таңдау',
                      ),
                    ),
                  ],
                ),
                for (final student in students)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _studentIds.contains(student.id),
                    title: Text(student.fullName),
                    subtitle: Text(student.className),
                    onChanged: (value) => setState(() {
                      if (value == true) {
                        _studentIds.add(student.id);
                      } else {
                        _studentIds.remove(student.id);
                      }
                    }),
                  ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: const Icon(Icons.send_outlined),
                  label: Text(_saving ? 'Сақталуда...' : 'Тапсырманы беру'),
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
}
