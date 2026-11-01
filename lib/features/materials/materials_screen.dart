import 'package:flutter/material.dart';

import '../../core/constants/app_sizes.dart';
import '../../core/utils/error_text.dart';
import '../../models/app_user.dart';
import '../../models/school_structure.dart';
import '../../models/study_material.dart';
import '../../repositories/school_repository.dart';
import '../../repositories/study_material_repository.dart';
import '../../services/auth_session.dart';
import '../../services/data_events.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/state_views.dart';

class MaterialsScreen extends StatefulWidget {
  const MaterialsScreen({super.key});
  @override
  State<MaterialsScreen> createState() => _MaterialsScreenState();
}

class _MaterialsScreenState extends State<MaterialsScreen>
    with ReloadOnDataChange {
  final _repository = StudyMaterialRepository();
  late Future<List<StudyMaterial>> _materials = _load();

  bool get _canManage => AuthSession.current?.role != UserRole.student;

  Future<List<StudyMaterial>> _load() async {
    final user = AuthSession.current;
    return switch (user?.role) {
      UserRole.admin => _repository.getAll(),
      UserRole.teacher => _repository.getForTeacher(user!.teacherId ?? ''),
      UserRole.student => _repository.getForStudent(user!.studentId ?? ''),
      null => const <StudyMaterial>[],
    };
  }

  @override
  void onDataChanged() => setState(() {
    _materials = _load();
  });

  Future<void> _edit([StudyMaterial? initial]) async {
    final user = AuthSession.current;
    final subjects = user?.role == UserRole.teacher
        ? await SchoolRepository().getSubjectsForTeacher(user!.teacherId ?? '')
        : await SchoolRepository().getSubjects();
    if (!mounted) return;
    if (subjects.isEmpty) {
      showMessage(context, 'Алдымен әкімші пән тағайындауы керек.');
      return;
    }
    final result = await showDialog<StudyMaterial>(
      context: context,
      builder: (_) => _MaterialDialog(
        subjects: subjects,
        initial: initial,
        teacherId: initial?.teacherId ?? user?.teacherId,
      ),
    );
    if (result == null) return;
    try {
      await _repository.save(result);
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    }
  }

  Future<void> _delete(StudyMaterial item) async {
    final confirmed = await confirmAction(
      context,
      message: '«${item.title}» материалы жойылсын ба?',
    );
    if (!confirmed) return;
    try {
      await _repository.delete(item.id);
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    floatingActionButton: _canManage
        ? FloatingActionButton.extended(
            onPressed: _edit,
            icon: const Icon(Icons.add),
            label: const Text('Материал қосу'),
          )
        : null,
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSizes.screenPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AppHeader(title: 'Оқу материалдары'),
            const SizedBox(height: 12),
            Expanded(
              child: FutureBuilder<List<StudyMaterial>>(
                future: _materials,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return ErrorView(
                      error: snapshot.error,
                      onRetry: onDataChanged,
                    );
                  }
                  if (!snapshot.hasData) return const LoadingView();
                  final items = snapshot.data!;
                  if (items.isEmpty) {
                    return const EmptyView(
                      icon: Icons.library_books_outlined,
                      message: 'Оқу материалдары әзірге жоқ',
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.only(bottom: 80),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) => _card(items[index]),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _card(StudyMaterial item) => AppCard(
    onTap: _canManage ? () => _edit(item) : null,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(item.title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 3),
              Text(
                '${item.subject} · ${item.materialType}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 6),
              Text(item.description),
            ],
          ),
        ),
        if (_canManage)
          IconButton(
            tooltip: 'Жою',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _delete(item),
          ),
      ],
    ),
  );
}

class _MaterialDialog extends StatefulWidget {
  const _MaterialDialog({required this.subjects, this.initial, this.teacherId});
  final List<Subject> subjects;
  final StudyMaterial? initial;
  final String? teacherId;
  @override
  State<_MaterialDialog> createState() => _MaterialDialogState();
}

class _MaterialDialogState extends State<_MaterialDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.initial?.title);
  late final _description = TextEditingController(
    text: widget.initial?.description,
  );
  late final _type = TextEditingController(
    text: widget.initial?.materialType ?? 'Конспект',
  );
  late String? _subject = widget.subjects
      .where((item) => item.name == widget.initial?.subject)
      .firstOrNull
      ?.name;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _type.dispose();
    super.dispose();
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Өрісті толтырыңыз' : null;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.initial == null ? 'Материал қосу' : 'Материалды өзгерту',
    ),
    content: Form(
      key: _formKey,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _subject,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Пән'),
              items: [
                for (final item in widget.subjects)
                  DropdownMenuItem(value: item.name, child: Text(item.name)),
              ],
              onChanged: (value) => setState(() => _subject = value),
              validator: (value) => value == null ? 'Пәнді таңдаңыз' : null,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _title,
              validator: _required,
              decoration: const InputDecoration(labelText: 'Атауы'),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _type,
              validator: _required,
              decoration: const InputDecoration(labelText: 'Түрі'),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _description,
              validator: _required,
              minLines: 2,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'Мазмұны немесе сілтеме',
                alignLabelWithHint: true,
              ),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Бас тарту'),
      ),
      FilledButton(
        onPressed: () {
          if (!_formKey.currentState!.validate()) return;
          Navigator.pop(
            context,
            StudyMaterial(
              id: widget.initial?.id ?? '',
              subject: _subject!,
              title: _title.text.trim(),
              description: _description.text.trim(),
              materialType: _type.text.trim(),
              createdAt: widget.initial?.createdAt ?? DateTime.now(),
              teacherId: widget.teacherId,
            ),
          );
        },
        child: const Text('Сақтау'),
      ),
    ],
  );
}
