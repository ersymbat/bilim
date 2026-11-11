import 'package:flutter/material.dart';

import '../../app/routes.dart';
import '../../core/constants/app_strings.dart';
import '../../core/utils/error_text.dart';
import '../../core/utils/validators.dart';
import '../../models/app_user.dart';
import '../../models/school_structure.dart';
import '../../models/student.dart';
import '../../models/teacher.dart';
import '../../repositories/account_repository.dart';
import '../../repositories/school_repository.dart';
import '../../repositories/student_repository.dart';
import '../../repositories/teacher_repository.dart';
import '../../services/data_events.dart';
import '../../shared/widgets/list_controls.dart';
import '../../shared/widgets/profile_avatar.dart';
import '../../shared/widgets/state_views.dart';
import 'admin_forms.dart';

class _DirectoryData {
  const _DirectoryData(
    this.students,
    this.teachers,
    this.classes,
    this.subjects,
    this.admins,
  );
  final List<Student> students;
  final List<Teacher> teachers;
  final List<SchoolClass> classes;
  final List<Subject> subjects;
  final List<AppUser> admins;
}

class AdminDirectoryScreen extends StatefulWidget {
  const AdminDirectoryScreen({this.initialTab = 0, super.key});
  final int initialTab;
  @override
  State<AdminDirectoryScreen> createState() => _AdminDirectoryScreenState();
}

class _AdminDirectoryScreenState extends State<AdminDirectoryScreen>
    with ReloadOnDataChange, SingleTickerProviderStateMixin {
  final _students = StudentRepository();
  final _teachers = TeacherRepository();
  final _school = SchoolRepository();
  final _accounts = AccountRepository();
  final _search = TextEditingController();

  late final _tabs = TabController(
    length: 5,
    vsync: this,
    initialIndex: widget.initialTab,
  )..addListener(() => setState(() {}));
  late Future<_DirectoryData> _data = _load();

  // Оқушылар мен мұғалімдердің сүзгісі мен сұрыптауын сервер орындайды.
  String _studentSort = Sorts.nameAsc.key;
  String? _studentClassId;
  String _teacherSort = Sorts.nameAsc.key;
  String? _teacherSubjectId;

  // Сыныптар, пәндер және әкімшілер аз: олар клиентте сұрыпталады.
  String _classSort = 'name_asc';
  String _subjectSort = 'name_asc';
  String _adminSort = 'name_asc';

  Future<_DirectoryData> _load() async => _DirectoryData(
    await _students.getAll(classId: _studentClassId, sort: _studentSort),
    await _teachers.getAll(subjectId: _teacherSubjectId, sort: _teacherSort),
    await _school.getClasses(),
    await _school.getSubjects(),
    await _accounts.getAdmins(),
  );

  @override
  void onDataChanged() => setState(() {
    _data = _load();
    _archived = null;
  });

  @override
  void dispose() {
    _tabs.dispose();
    _search.dispose();
    super.dispose();
  }

  bool _matches(String text) =>
      text.toLowerCase().contains(_search.text.trim().toLowerCase());

  void _reload(void Function() change) => setState(() {
    change();
    _data = _load();
    _archived = null;
  });

  static const _nameSorts = [
    SortOption('name_asc', 'Атауы бойынша А–Я'),
    SortOption('name_desc', 'Атауы бойынша Я–А'),
  ];

  List<T> _clientSorted<T>(
    List<T> items,
    String sort,
    String Function(T) name,
  ) => sortedByName(items, name, descending: sort == 'name_desc');

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    }
  }

  /// Тізімде оқушының барлық өрісі жоқ: форма толық карточкамен ашылады,
  /// әйтпесе сақтағанда толтырылмаған өрістер өшіп кетер еді.
  Future<void> _openStudentForm([Student? student]) => _run(() async {
    final full = student == null ? null : await _students.getById(student.id);
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => StudentFormScreen(initial: full)),
    );
  });

  void _openTeacherForm([Teacher? teacher]) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => TeacherFormScreen(initial: teacher),
    ),
  );

  Future<void> _deleteStudent(Student student) async {
    final confirmed = await confirmAction(
      context,
      message:
          '«${student.fullName}» жойылсын ба? Оның аккаунты, тапсырмалары, '
          'сабақтары және хабарламалары да жойылады.',
    );
    if (confirmed) await _run(() => _students.delete(student.id));
  }

  Future<void> _deleteTeacher(Teacher teacher) async {
    final confirmed = await confirmAction(
      context,
      message:
          '«${teacher.fullName}» мұрағатқа жіберілсін бе? Ол жүйеге кіре алмайды, '
          'тағайындаулары мен болашақ сабақтары алынады. Сабақтар тарихы мен '
          'бағалар сақталады, мұғалімді кейін қалпына келтіруге болады.',
      confirmLabel: 'Мұрағатқа',
    );
    if (!confirmed) return;
    await _run(() => _teachers.delete(teacher.id));
  }

  Future<void> _resetPassword(
    String accountId,
    String name,
    String phone,
  ) => _run(() async {
    final confirmed = await confirmAction(
      context,
      message:
          '«$name» үшін жаңа құпия сөз жасалсын ба? Ескі құпия сөз жұмыс істемей қалады.',
      confirmLabel: 'Жаңарту',
    );
    if (!confirmed) return;
    final password = await _accounts.resetPassword(accountId);
    if (mounted) {
      await showCredentials(
        context,
        name: name,
        phone: phone,
        password: password,
      );
    }
  });

  Future<void> _addAdmin() async {
    final input = await showDialog<(String, String)>(
      context: context,
      builder: (_) => const _AdminDialog(),
    );
    if (input == null) return;
    await _run(() async {
      final (name, phone) = input;
      final result = await saveWithAccountLink(
        context,
        (link) => _accounts.addAdmin(
          fullName: name,
          phone: phone,
          linkExistingAccount: link,
        ),
      );
      final password = result.password;
      if (!mounted || !result.saved) return;
      if (password != null) {
        await showCredentials(
          context,
          name: name,
          phone: Validators.normalizePhone(phone),
          password: password,
        );
      } else if (result.linked) {
        showMessage(context, linkedProfileMessage);
      }
    });
  }

  Future<void> _deleteAdmin(AppUser admin) async {
    final confirmed = await confirmAction(
      context,
      message: '«${admin.fullName}» әкімшілер қатарынан жойылсын ба?',
    );
    if (confirmed) await _run(() => _accounts.deleteAdmin(admin.id));
  }

  Future<void> _classDialog(
    List<AppUser> admins, [
    SchoolClass? initial,
  ]) async {
    final result = await showDialog<(String, String?)>(
      context: context,
      builder: (_) => _ClassDialog(admins: admins, initial: initial),
    );
    if (result == null) return;
    await _run(
      () => _school.saveClass(
        id: initial?.id,
        name: result.$1,
        curatorAccountId: result.$2,
      ),
    );
  }

  Future<void> _subjectDialog([Subject? initial]) async {
    final name = await askName(
      context,
      title: initial == null ? 'Пән қосу' : 'Пәнді өзгерту',
      label: 'Пән атауы',
      initial: initial?.name,
    );
    if (name == null) return;
    await _run(() => _school.saveSubject(id: initial?.id, name: name));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Басқару'),
      bottom: TabBar(
        controller: _tabs,
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        tabs: [
          const Tab(text: 'Оқушылар'),
          const Tab(text: 'Мұғалімдер'),
          const Tab(text: 'Сыныптар'),
          const Tab(text: 'Пәндер'),
          const Tab(text: 'Әкімшілер'),
        ],
      ),
    ),
    floatingActionButton: FutureBuilder<_DirectoryData>(
      future: _data,
      builder: (context, snapshot) {
        final admins = snapshot.data?.admins ?? const <AppUser>[];
        final (label, action) = switch (_tabs.index) {
          0 => ('Оқушы қосу', () => _openStudentForm()),
          1 => ('Мұғалім қосу', () => _openTeacherForm()),
          2 => ('Сынып қосу', () => _classDialog(admins)),
          3 => ('Пән қосу', () => _subjectDialog()),
          _ => ('Әкімші қосу', () => _addAdmin()),
        };
        return FloatingActionButton.extended(
          onPressed: action,
          icon: const Icon(Icons.add),
          label: Text(label),
        );
      },
    ),
    body: FutureBuilder<_DirectoryData>(
      future: _data,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return ErrorView(error: snapshot.error, onRetry: onDataChanged);
        }
        if (!snapshot.hasData) return const LoadingView();
        final data = snapshot.data!;
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: _tabs.index == 2 || _tabs.index == 3
                      ? 'Атауы бойынша іздеу'
                      : 'Аты-жөні бойынша іздеу',
                  prefixIcon: const Icon(Icons.search),
                ),
              ),
            ),
            _toolbar(data),
            Expanded(
              child: TabBarView(
                controller: _tabs,
                children: [
                  _studentsTab(data),
                  _teachersTab(data),
                  _classesTab(data),
                  _subjectsTab(data),
                  _adminsTab(data),
                ],
              ),
            ),
          ],
        );
      },
    ),
  );

  Widget _toolbar(_DirectoryData data) => switch (_tabs.index) {
    0 => ListToolbar(
      filters: [
        FilterMenuChip<String>(
          label: 'Сынып',
          icon: Icons.class_outlined,
          value: _studentClassId,
          options: [for (final item in data.classes) (item.id, item.name)],
          onChanged: (value) => _reload(() => _studentClassId = value),
        ),
      ],
      sort: SortMenu(
        value: _studentSort,
        options: Sorts.students,
        onChanged: (value) => _reload(() => _studentSort = value),
      ),
    ),
    1 => ListToolbar(
      filters: [
        FilterChip(
          label: const Text('Мұрағат'),
          avatar: const Icon(Icons.inventory_2_outlined, size: 18),
          selected: _showArchived,
          onSelected: (value) => setState(() {
            _showArchived = value;
            _archived = null;
          }),
        ),
        FilterMenuChip<String>(
          label: 'Пән',
          icon: Icons.menu_book_outlined,
          value: _teacherSubjectId,
          options: [for (final item in data.subjects) (item.id, item.name)],
          onChanged: (value) => _reload(() => _teacherSubjectId = value),
        ),
      ],
      sort: SortMenu(
        value: _teacherSort,
        options: Sorts.people,
        onChanged: (value) => _reload(() => _teacherSort = value),
      ),
    ),
    2 => ListToolbar(
      sort: SortMenu(
        value: _classSort,
        options: const [
          ..._nameSorts,
          SortOption('students', 'Оқушы саны бойынша'),
        ],
        onChanged: (value) => setState(() => _classSort = value),
      ),
    ),
    3 => ListToolbar(
      sort: SortMenu(
        value: _subjectSort,
        options: _nameSorts,
        onChanged: (value) => setState(() => _subjectSort = value),
      ),
    ),
    _ => ListToolbar(
      sort: SortMenu(
        value: _adminSort,
        options: _nameSorts,
        onChanged: (value) => setState(() => _adminSort = value),
      ),
    ),
  };

  Widget _studentsTab(_DirectoryData data) {
    final students = data.students
        .where((item) => _matches(item.fullName))
        .toList();
    if (students.isEmpty) {
      return EmptyView(
        icon: Icons.school_outlined,
        message: data.students.isEmpty
            ? 'Оқушылар әлі қосылмаған'
            : 'Ештеңе табылмады',
        hint: data.students.isEmpty ? '«Оқушы қосу» батырмасын басыңыз.' : null,
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
      itemCount: students.length,
      itemBuilder: (context, index) {
        final student = students[index];
        return ListTile(
          contentPadding: EdgeInsets.zero,
          leading: ProfileAvatar(
            path: student.avatarPath,
            radius: 22,
            icon: Icons.person_outline,
          ),
          title: Text(student.fullName),
          subtitle: Text(
            '${student.className.isEmpty ? 'Сыныпсыз' : student.className}'
            ' · ${student.accountPhone ?? ''}',
          ),
          onTap: () => Navigator.pushNamed(
            context,
            AppRoutes.studentDetails,
            arguments: student.id,
          ),
          trailing: PopupMenuButton<String>(
            tooltip: 'Әрекеттер',
            onSelected: (value) async {
              switch (value) {
                case 'edit':
                  _openStudentForm(student);
                case 'password':
                  await _resetPassword(
                    student.id,
                    student.fullName,
                    student.accountPhone ?? '',
                  );
                case 'delete':
                  await _deleteStudent(student);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Өзгерту')),
              PopupMenuItem(
                value: 'password',
                child: Text('Құпия сөзді жаңарту'),
              ),
              PopupMenuItem(value: 'delete', child: Text('Жою')),
            ],
          ),
        );
      },
    );
  }

  /// Жойылған мұғалімдер мұрағатта: оларды қалпына келтіруге болады.
  bool _showArchived = false;
  Future<List<Teacher>>? _archived;

  Widget _teachersTab(_DirectoryData data) =>
      _showArchived ? _archivedTeachers() : _activeTeachers(data);

  Widget _archivedTeachers() => FutureBuilder<List<Teacher>>(
    // Мұрағатта әдепкі тәртіп: соңғы жойылғаны жоғарыда.
    future: _archived ??= _teachers.getArchived(
      subjectId: _teacherSubjectId,
      sort: _teacherSort == Sorts.nameAsc.key ? null : _teacherSort,
    ),
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return ErrorView(
          error: snapshot.error,
          onRetry: () => setState(() => _archived = null),
        );
      }
      if (!snapshot.hasData) return const LoadingView();
      final teachers = snapshot.data!
          .where((item) => _matches(item.fullName))
          .toList();
      if (teachers.isEmpty) {
        return const EmptyView(
          icon: Icons.inventory_2_outlined,
          message: 'Мұрағат бос',
        );
      }
      return ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
        itemCount: teachers.length,
        itemBuilder: (context, index) {
          final teacher = teachers[index];
          return ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.person_off_outlined),
            title: Text(teacher.fullName),
            subtitle: Text(teacher.accountPhone ?? ''),
            trailing: TextButton(
              onPressed: () => _restoreTeacher(teacher),
              child: const Text('Қалпына келтіру'),
            ),
          );
        },
      );
    },
  );

  Future<void> _restoreTeacher(Teacher teacher) async {
    final confirmed = await confirmAction(
      context,
      message:
          '«${teacher.fullName}» қалпына келтірілсін бе? Ол бұрынғы құпия сөзімен '
          'кіре алады. Пәндер мен сыныптарды қайта тағайындаңыз.',
      confirmLabel: 'Қалпына келтіру',
    );
    if (!confirmed) return;
    await _run(() async {
      await _teachers.restore(teacher.id);
      if (mounted) setState(() => _archived = null);
    });
  }

  Widget _activeTeachers(_DirectoryData data) {
    final teachers = data.teachers
        .where((item) => _matches(item.fullName))
        .toList();
    if (teachers.isEmpty) {
      return EmptyView(
        icon: Icons.groups_outlined,
        message: data.teachers.isEmpty
            ? 'Мұғалімдер әлі қосылмаған'
            : 'Ештеңе табылмады',
        hint: data.teachers.isEmpty
            ? '«Мұғалім қосу» батырмасын басыңыз.'
            : null,
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
      itemCount: teachers.length,
      itemBuilder: (context, index) {
        final teacher = teachers[index];
        return ListTile(
          contentPadding: EdgeInsets.zero,
          leading: ProfileAvatar(
            path: teacher.avatarPath,
            radius: 22,
            icon: Icons.co_present_outlined,
          ),
          title: Text(teacher.fullName),
          subtitle: Text(
            '${teacher.subject.isEmpty ? 'Пән тағайындалмаған' : teacher.subject}'
            '\n${teacher.accountPhone ?? ''}',
          ),
          isThreeLine: true,
          onTap: () => _openTeacherForm(teacher),
          trailing: PopupMenuButton<String>(
            tooltip: 'Әрекеттер',
            onSelected: (value) async {
              switch (value) {
                case 'edit':
                  _openTeacherForm(teacher);
                case 'password':
                  await _resetPassword(
                    teacher.id,
                    teacher.fullName,
                    teacher.accountPhone ?? '',
                  );
                case 'delete':
                  await _deleteTeacher(teacher);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Өзгерту')),
              PopupMenuItem(
                value: 'password',
                child: Text('Құпия сөзді жаңарту'),
              ),
              PopupMenuItem(value: 'delete', child: Text('Мұрағатқа жіберу')),
            ],
          ),
        );
      },
    );
  }

  Widget _classesTab(_DirectoryData data) {
    if (data.classes.isEmpty) {
      return const EmptyView(
        icon: Icons.class_outlined,
        message: 'Сыныптар әлі қосылмаған',
        hint: 'Сынып қосып, оған оқушылар мен мұғалімдерді тағайындаңыз.',
      );
    }
    final found = data.classes.where((item) => _matches(item.name)).toList();
    final classes = _classSort == 'students'
        ? (found..sort((a, b) => b.studentCount.compareTo(a.studentCount)))
        : _clientSorted(found, _classSort, (item) => item.name);
    if (classes.isEmpty) {
      return const EmptyView(
        icon: Icons.search_off,
        message: 'Ештеңе табылмады',
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
      itemCount: classes.length,
      itemBuilder: (context, index) {
        final item = classes[index];
        return ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.class_outlined),
          title: Text(item.name),
          subtitle: Text(
            'Оқушылар: ${item.studentCount} · Жетекшісі: '
            '${item.curatorName.isEmpty ? AppStrings.notSpecified : item.curatorName}',
          ),
          onTap: () => _classDialog(data.admins, item),
          trailing: IconButton(
            tooltip: 'Жою',
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              final confirmed = await confirmAction(
                context,
                message:
                    '«${item.name}» сыныбы жойылсын ба? Оқушылар жойылмайды, '
                    'бірақ сыныпсыз қалады.',
              );
              if (confirmed) await _run(() => _school.deleteClass(item.id));
            },
          ),
        );
      },
    );
  }

  Widget _adminsTab(_DirectoryData data) {
    final admins = _clientSorted(
      data.admins
          .where(
            (item) =>
                _matches(item.fullName) ||
                item.phone.contains(_search.text.trim()),
          )
          .toList(),
      _adminSort,
      (item) => item.fullName,
    );
    if (admins.isEmpty) {
      return const EmptyView(
        icon: Icons.search_off,
        message: 'Ештеңе табылмады',
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
      itemCount: admins.length,
      itemBuilder: (context, index) {
        final admin = admins[index];
        return ListTile(
          contentPadding: EdgeInsets.zero,
          leading: ProfileAvatar(
            path: admin.avatarPath,
            radius: 22,
            icon: Icons.admin_panel_settings_outlined,
          ),
          title: Text(admin.fullName),
          subtitle: Text(admin.phone),
          trailing: PopupMenuButton<String>(
            tooltip: 'Әрекеттер',
            onSelected: (value) async {
              switch (value) {
                case 'password':
                  await _resetPassword(admin.id, admin.fullName, admin.phone);
                case 'delete':
                  await _deleteAdmin(admin);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'password',
                child: Text('Құпия сөзді жаңарту'),
              ),
              PopupMenuItem(value: 'delete', child: Text('Жою')),
            ],
          ),
        );
      },
    );
  }

  Widget _subjectsTab(_DirectoryData data) {
    if (data.subjects.isEmpty) {
      return const EmptyView(
        icon: Icons.menu_book_outlined,
        message: 'Пәндер әлі қосылмаған',
        hint: 'Пән қосып, оны мұғалімге тағайындаңыз.',
      );
    }
    final subjects = _clientSorted(
      data.subjects.where((item) => _matches(item.name)).toList(),
      _subjectSort,
      (item) => item.name,
    );
    if (subjects.isEmpty) {
      return const EmptyView(
        icon: Icons.search_off,
        message: 'Ештеңе табылмады',
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
      itemCount: subjects.length,
      itemBuilder: (context, index) {
        final item = subjects[index];
        return ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.menu_book_outlined),
          title: Text(item.name),
          onTap: () => _subjectDialog(item),
          trailing: IconButton(
            tooltip: 'Жою',
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              final confirmed = await confirmAction(
                context,
                message:
                    '«${item.name}» пәні жойылсын ба? Бұрынғы сабақтар мен '
                    'тапсырмалар сақталады.',
              );
              if (confirmed) await _run(() => _school.deleteSubject(item.id));
            },
          ),
        );
      },
    );
  }
}

class _AdminDialog extends StatefulWidget {
  const _AdminDialog();
  @override
  State<_AdminDialog> createState() => _AdminDialogState();
}

class _AdminDialogState extends State<_AdminDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Әкімші қосу'),
    content: Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            controller: _name,
            autofocus: true,
            validator: (value) => Validators.requiredValue(value, 'Аты-жөнін'),
            decoration: const InputDecoration(labelText: 'Аты-жөні'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            validator: Validators.phone,
            decoration: const InputDecoration(labelText: 'Телефон нөмірі'),
          ),
        ],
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
          Navigator.pop(context, (_name.text.trim(), _phone.text.trim()));
        },
        child: const Text('Сақтау'),
      ),
    ],
  );
}

class _ClassDialog extends StatefulWidget {
  const _ClassDialog({required this.admins, this.initial});
  final List<AppUser> admins;
  final SchoolClass? initial;
  @override
  State<_ClassDialog> createState() => _ClassDialogState();
}

class _ClassDialogState extends State<_ClassDialog> {
  late final _name = TextEditingController(text: widget.initial?.name);
  late String? _curatorId =
      widget.initial?.curatorAccountId ??
      (widget.admins.isEmpty ? null : widget.admins.first.id);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.initial == null ? 'Сынып қосу' : 'Сыныпты өзгерту'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _name,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Сынып атауы',
            hintText: 'Мысалы: 8 «А» сынып',
          ),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _curatorId,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Сынып жетекшісі'),
          items: widget.admins
              .map(
                (item) => DropdownMenuItem(
                  value: item.id,
                  child: Text(item.fullName, overflow: TextOverflow.ellipsis),
                ),
              )
              .toList(),
          onChanged: (value) => setState(() => _curatorId = value),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Бас тарту'),
      ),
      FilledButton(
        onPressed: () {
          if (_name.text.trim().isEmpty) return;
          Navigator.pop(context, (_name.text.trim(), _curatorId));
        },
        child: const Text('Сақтау'),
      ),
    ],
  );
}
