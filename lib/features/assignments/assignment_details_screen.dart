import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/utils/error_text.dart';
import '../../models/app_user.dart';
import '../../models/assignment.dart';
import '../../repositories/assignment_repository.dart';
import '../../services/auth_session.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/assignment_card.dart';
import '../../shared/widgets/state_views.dart';
import '../../shared/widgets/subject_icon.dart';

class AssignmentDetailsScreen extends StatefulWidget {
  const AssignmentDetailsScreen({required this.assignment, super.key});
  final Assignment assignment;
  @override
  State<AssignmentDetailsScreen> createState() =>
      _AssignmentDetailsScreenState();
}

class _AssignmentDetailsScreenState extends State<AssignmentDetailsScreen> {
  final _repository = AssignmentRepository();
  final _answer = TextEditingController();
  final _grade = TextEditingController();
  final _comment = TextEditingController();
  late Future<Assignment?> _data = _load();
  bool _saving = false;

  /// Деректер БД-дан рөлге сәйкес қайта оқылады: бөтен тапсырма ашылмайды.
  Future<Assignment?> _load() async {
    final user = AuthSession.current;
    if (user == null) return null;
    final assignment = await _repository.getByIdFor(
      user,
      widget.assignment.id,
      studentId: widget.assignment.studentId,
    );
    if (assignment != null) {
      _answer.text = assignment.studentAnswer ?? '';
      _grade.text = assignment.grade?.toString() ?? '';
      _comment.text = assignment.teacherComment ?? '';
    }
    return assignment;
  }

  @override
  void dispose() {
    _answer.dispose();
    _grade.dispose();
    _comment.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _saving = true);
    try {
      await action();
      if (mounted) {
        showMessage(context, done);
        setState(() {
          _data = _load();
        });
      }
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _submit() => _run(
    () => _repository.submitAnswer(
      assignmentId: widget.assignment.id,
      studentId: AuthSession.current!.studentId!,
      answer: _answer.text,
    ),
    'Жауап мұғалімге жіберілді.',
  );

  Future<void> _saveGrade() async {
    final grade = int.tryParse(_grade.text.trim());
    if (grade == null || grade < 0 || grade > 100) {
      showMessage(context, 'Бағаны 0-ден 100-ге дейін жазыңыз.');
      return;
    }
    await _run(
      () => _repository.review(
        assignmentId: widget.assignment.id,
        teacherId: AuthSession.current!.teacherId!,
        studentId: widget.assignment.studentId,
        grade: grade,
        comment: _comment.text,
      ),
      'Баға сақталды.',
    );
  }

  Future<void> _returnForRevision() => _run(
    () => _repository.review(
      assignmentId: widget.assignment.id,
      teacherId: AuthSession.current!.teacherId!,
      studentId: widget.assignment.studentId,
      comment: _comment.text,
    ),
    'Тапсырма оқушыға қайтарылды.',
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: FutureBuilder<Assignment?>(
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
          if (snapshot.connectionState != ConnectionState.done) {
            return const LoadingView();
          }
          final assignment = snapshot.data;
          if (assignment == null) {
            return const EmptyView(
              icon: Icons.lock_outline,
              message: 'Тапсырма табылмады немесе сізге қолжетімсіз',
            );
          }
          return _content(context, assignment);
        },
      ),
    ),
  );

  Widget _content(BuildContext context, Assignment assignment) {
    final role = AuthSession.current?.role;
    final status = assignment.statusAt(DateTime.now());
    final canAnswer =
        role == UserRole.student &&
        status != AssignmentStatus.submitted &&
        status != AssignmentStatus.completed;
    final canReview =
        role == UserRole.teacher && assignment.studentAnswer != null;
    return ListView(
      padding: const EdgeInsets.all(AppSizes.screenPadding),
      children: [
        const AppHeader(title: 'Тапсырма'),
        const SizedBox(height: 20),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SubjectIcon(
                type: assignment.iconType,
                subject: assignment.subject,
              ),
              const SizedBox(height: 16),
              Text(
                assignment.title,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                assignment.subject,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 14),
              Text(assignment.description),
              const Divider(height: 28),
              if (role != UserRole.student && assignment.studentName != null)
                Text('Оқушы: ${assignment.studentName}'),
              if (role != UserRole.teacher && assignment.teacherName != null)
                Text('Мұғалім: ${assignment.teacherName}'),
              Text(
                'Орындау мерзімі: ${DateFormatter.date(assignment.dueDate)}',
              ),
              const SizedBox(height: 12),
              Text(
                'Мәртебесі: ${status.label}',
                style: TextStyle(
                  color: assignmentStatusColor(status),
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (assignment.grade != null) ...[
                const SizedBox(height: 12),
                Text(
                  'Бағасы: ${assignment.grade}/100',
                  style: const TextStyle(
                    color: AppColors.success,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
              if (assignment.studentAnswer != null && !canAnswer) ...[
                const Divider(height: 28),
                Text(
                  'Оқушының жауабы',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                Text(assignment.studentAnswer!),
              ],
              if (assignment.teacherComment != null && !canReview) ...[
                const SizedBox(height: 12),
                Text(
                  'Мұғалімнің пікірі',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                Text(assignment.teacherComment!),
              ],
            ],
          ),
        ),
        if (canAnswer) ...[
          const SizedBox(height: 14),
          TextField(
            controller: _answer,
            maxLines: 5,
            decoration: const InputDecoration(
              labelText: 'Жауабыңыз',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: _saving ? null : _submit,
            icon: const Icon(Icons.send_outlined),
            label: const Text('Жауапты жіберу'),
          ),
        ],
        if (role == UserRole.teacher && assignment.studentAnswer == null) ...[
          const SizedBox(height: 14),
          const Text('Оқушы әлі жауап жібермеген.'),
        ],
        if (canReview) ...[
          const SizedBox(height: 14),
          TextField(
            controller: _grade,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Баға (0–100)'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _comment,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Пікір',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: _saving ? null : _saveGrade,
            icon: const Icon(Icons.grading_outlined),
            label: const Text('Бағаны сақтау'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _saving ? null : _returnForRevision,
            icon: const Icon(Icons.replay),
            label: const Text('Пысықтауға қайтару'),
          ),
        ],
      ],
    );
  }
}
