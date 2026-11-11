import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/utils/error_text.dart';
import '../../models/app_user.dart';
import '../../models/school_structure.dart';
import '../../models/study_material.dart';
import '../../models/teacher.dart';
import '../../repositories/school_repository.dart';
import '../../repositories/study_material_repository.dart';
import '../../repositories/teacher_classes.dart';
import '../../repositories/teacher_repository.dart';
import '../../services/auth_session.dart';
import '../../services/data_events.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/list_controls.dart';
import '../../shared/widgets/state_views.dart';

/// Сүзгілер үшін таңдау тізімдері. Мұғалімге тек өз сыныптары мен пәндері.
class _Options {
  const _Options({
    this.classes = const [],
    this.subjects = const [],
    this.teachers = const [],
  });

  final List<SchoolClass> classes;
  final List<Subject> subjects;
  final List<Teacher> teachers;
}

class MaterialsScreen extends StatefulWidget {
  const MaterialsScreen({super.key});
  @override
  State<MaterialsScreen> createState() => _MaterialsScreenState();
}

class _MaterialsScreenState extends State<MaterialsScreen>
    with ReloadOnDataChange {
  final _repository = StudyMaterialRepository();
  late Future<_Options> _options = _loadOptions();
  late Future<List<StudyMaterial>> _materials = _load();
  String? _classId;
  String? _subjectId;
  String _sort = 'newest';
  String? _teacherId;
  String? _subjectName;

  UserRole? get _role => AuthSession.current?.role;
  bool get _canManage => _role != null && _role != UserRole.student;

  Future<_Options> _loadOptions() async {
    final user = AuthSession.current;
    switch (user?.role) {
      case UserRole.admin:
        return _Options(
          classes: await SchoolRepository().getClasses(),
          subjects: await SchoolRepository().getSubjects(),
          teachers: await TeacherRepository().getAll(),
        );
      case UserRole.teacher:
        final id = user!.teacherId ?? user.id;
        return _Options(
          classes: await classesOfTeacher(id),
          subjects: await SchoolRepository().getSubjectsForTeacher(id),
        );
      case UserRole.student:
      case null:
        return const _Options();
    }
  }

  /// Сүзу серверде жасалады. Оқушыға пән атауымен құрылғыда сүземіз:
  /// оған көрінетін материалдарды сервер онсыз да шектеген.
  Future<List<StudyMaterial>> _load() async {
    final items = await _repository.list(
      classId: _classId,
      subjectId: _subjectId,
      teacherId: _teacherId,
      sort: _sort,
    );
    final subject = _subjectName;
    return subject == null
        ? items
        : items.where((item) => item.subject == subject).toList();
  }

  @override
  void onDataChanged() => setState(() {
    _materials = _load();
  });

  void _reloadAll() => setState(() {
    _options = _loadOptions();
    _materials = _load();
  });

  Future<void> _edit([StudyMaterial? initial]) async {
    final _Options options;
    try {
      options = await _options;
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
      return;
    }
    if (!mounted) return;
    if (options.subjects.isEmpty) {
      showMessage(context, 'Алдымен әкімші пән тағайындауы керек.');
      return;
    }
    if (_role == UserRole.teacher && options.classes.isEmpty) {
      showMessage(context, 'Сізге әлі сынып немесе оқушы тағайындалмаған.');
      return;
    }
    final result = await showDialog<StudyMaterial>(
      context: context,
      builder: (_) => _MaterialDialog(
        subjects: options.subjects,
        classes: options.classes,
        allowWholeSchool: _role == UserRole.admin,
        initial: initial,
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
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _filters()),
                SortMenu(
                  value: _sort,
                  options: const [
                    SortOption('newest', 'Алдымен жаңалары'),
                    SortOption('oldest', 'Алдымен ескілері'),
                    Sorts.title,
                  ],
                  onChanged: (value) => setState(() {
                    _sort = value;
                    _materials = _load();
                  }),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: FutureBuilder<List<StudyMaterial>>(
                future: _materials,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return ErrorView(
                      error: snapshot.error,
                      onRetry: _reloadAll,
                    );
                  }
                  if (!snapshot.hasData) return const LoadingView();
                  final items = snapshot.data!;
                  if (items.isEmpty) {
                    final filtered =
                        _classId != null ||
                        _subjectId != null ||
                        _teacherId != null ||
                        _subjectName != null;
                    return EmptyView(
                      icon: Icons.library_books_outlined,
                      message: 'Оқу материалдары әзірге жоқ',
                      hint: filtered ? 'Сүзгіні өзгертіп көріңіз.' : null,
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

  Widget _filters() {
    if (_role == UserRole.student) return _studentSubjectFilter();
    return FutureBuilder<_Options>(
      future: _options,
      builder: (context, snapshot) {
        final options = snapshot.data ?? const _Options();
        final fields = <Widget>[
          if (options.classes.isNotEmpty)
            _filter('Сынып', _classId, [
              for (final item in options.classes) (item.id, item.name),
            ], (value) => _classId = value),
          if (options.subjects.isNotEmpty)
            _filter('Пән', _subjectId, [
              for (final item in options.subjects) (item.id, item.name),
            ], (value) => _subjectId = value),
          if (_role == UserRole.admin && options.teachers.isNotEmpty)
            _filter('Мұғалім', _teacherId, [
              for (final item in options.teachers) (item.id, item.fullName),
            ], (value) => _teacherId = value),
        ];
        if (fields.isEmpty) return const SizedBox.shrink();
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final field in fields) SizedBox(width: 220, child: field),
          ],
        );
      },
    );
  }

  Widget _studentSubjectFilter() => FutureBuilder<List<StudyMaterial>>(
    future: _materials,
    builder: (context, snapshot) {
      final names = {
        for (final item in snapshot.data ?? const <StudyMaterial>[])
          item.subject,
        ?_subjectName,
      }.toList()..sort();
      if (names.length < 2) return const SizedBox.shrink();
      return SizedBox(
        width: 220,
        child: _filter('Пән', _subjectName, [
          for (final name in names) (name, name),
        ], (value) => _subjectName = value),
      );
    },
  );

  Widget _filter(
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
    onChanged: (selected) => setState(() {
      apply(selected);
      _materials = _load();
    }),
  );

  Widget _card(StudyMaterial item) {
    final mine =
        _role == UserRole.admin ||
        (item.teacherId != null && item.teacherId == AuthSession.current?.id);
    final editable = _canManage && mine;
    return AppCard(
      onTap: editable ? () => _edit(item) : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 3),
                Text(
                  [
                    item.subject,
                    item.materialType,
                    if (_role != UserRole.student) item.audience,
                    if (_role == UserRole.admin && item.teacherName != null)
                      item.teacherName!,
                  ].join(' · '),
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: item.legacy ? AppColors.warning : null),
                ),
                const SizedBox(height: 6),
                Text(item.description),
              ],
            ),
          ),
          if (editable)
            IconButton(
              tooltip: 'Жою',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _delete(item),
            ),
        ],
      ),
    );
  }
}

class _MaterialDialog extends StatefulWidget {
  const _MaterialDialog({
    required this.subjects,
    required this.classes,
    required this.allowWholeSchool,
    this.initial,
  });

  final List<Subject> subjects;
  final List<SchoolClass> classes;

  /// Тек әкімші материалын бүкіл мектепке жариялай алады.
  final bool allowWholeSchool;
  final StudyMaterial? initial;

  @override
  State<_MaterialDialog> createState() => _MaterialDialogState();
}

class _MaterialDialogState extends State<_MaterialDialog> {
  static const _wholeSchool = '__school__';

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
  late String? _audience = _initialAudience();

  String? _initialAudience() {
    final initial = widget.initial;
    if (initial == null) return widget.allowWholeSchool ? _wholeSchool : null;
    if (initial.wholeSchool) return _wholeSchool;
    final id = initial.classId;
    return widget.classes.any((item) => item.id == id) ? id : null;
  }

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
              initialValue: _audience,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Сынып'),
              items: [
                if (widget.allowWholeSchool)
                  const DropdownMenuItem(
                    value: _wholeSchool,
                    child: Text('Бүкіл мектеп'),
                  ),
                for (final item in widget.classes)
                  DropdownMenuItem(
                    value: item.id,
                    child: Text(item.name, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (value) => setState(() => _audience = value),
              validator: (value) => value == null ? 'Сыныпты таңдаңыз' : null,
            ),
            if (widget.initial?.legacy ?? false)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'Бұл материалға сынып таңдалмаған: ол сіздің барлық оқушыларыңызға көрінеді. Сыныпты таңдаңыз.',
                  style: TextStyle(color: AppColors.warning, fontSize: 12),
                ),
              ),
            const SizedBox(height: 10),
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
          final wholeSchool = _audience == _wholeSchool;
          Navigator.pop(
            context,
            StudyMaterial(
              id: widget.initial?.id ?? '',
              subject: _subject!,
              title: _title.text.trim(),
              description: _description.text.trim(),
              materialType: _type.text.trim(),
              createdAt: widget.initial?.createdAt ?? DateTime.now(),
              teacherId: widget.initial?.teacherId,
              classId: wholeSchool ? null : _audience,
              wholeSchool: wholeSchool,
            ),
          );
        },
        child: const Text('Сақтау'),
      ),
    ],
  );
}
