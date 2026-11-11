import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/network/api_exception.dart';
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
import '../../services/dgis_route_service.dart';
import '../../shared/widgets/state_views.dart';

/// Кіру деректерін бір рет көрсетеді: БД-да құпия сөздің тек хеші сақталады.
Future<void> showCredentials(
  BuildContext context, {
  required String name,
  required String phone,
  required String password,
}) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  builder: (dialogContext) => AlertDialog(
    title: const Text('Кіру деректері'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(name, style: Theme.of(dialogContext).textTheme.titleMedium),
        const SizedBox(height: 10),
        SelectableText('Телефон: $phone\nҚұпия сөз: $password'),
        const SizedBox(height: 10),
        const Text(
          'Құпия сөзді қазір көшіріп алып, пайдаланушыға беріңіз: ол қайта '
          'көрсетілмейді. Ұмытылса, жаңасын жасауға болады.',
          style: TextStyle(color: AppColors.secondaryText, fontSize: 12),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Clipboard.setData(
          ClipboardData(text: 'Телефон: $phone\nҚұпия сөз: $password'),
        ),
        child: const Text('Көшіру'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(dialogContext),
        child: const Text('Дайын'),
      ),
    ],
  ),
);

/// Профиль жасау нәтижесі: [saved] жалған болса, әкімші бас тартты.
typedef AccountSaveResult = ({bool saved, String? password, bool linked});

/// Нөмір басқа рөлдегі профильге тіркелген болса, сервер профильді өзі
/// қоспайды. Әкімшіге нөмір кімдікі екенін көрсетіп, сол адамға жаңа профиль
/// қосуды сұраймыз: бұл қате нөмірден және кездейсоқ дубльден қорғайды.
Future<AccountSaveResult> saveWithAccountLink(
  BuildContext context,
  Future<String?> Function(bool linkExistingAccount) save,
) async {
  try {
    return (saved: true, password: await save(false), linked: false);
  } on ApiException catch (error) {
    if (error.code != 'PHONE_HAS_ACCOUNT' || !context.mounted) rethrow;
    final owners = [
      for (final item in error.details['profiles'] as List<dynamic>? ?? [])
        '• ${UserRole.fromApi((item as Map<String, dynamic>)['role'] as String).label}: '
            '${item['fullName']}',
    ].join('\n');
    final confirmed = await confirmAction(
      context,
      message:
          'Бұл нөмірге профиль тіркелген:\n$owners\n\n'
          'Бұл сол адам болса, оған жаңа профиль қосылады. Ол бұрынғы '
          'құпия сөзімен кіріп, керек профильді таңдайды. Әр профильдің '
          'құқықтары бөлек.\n\nБасқа адам болса, нөмірді тексеріңіз.',
      confirmLabel: 'Профиль қосу',
    );
    if (!confirmed) return (saved: false, password: null, linked: false);
    return (saved: true, password: await save(true), linked: true);
  }
}

const linkedProfileMessage =
    'Профиль бар аккаунтқа қосылды. Пайдаланушы бұрынғы құпия сөзімен кіреді.';

Future<String?> askName(
  BuildContext context, {
  required String title,
  required String label,
  String? initial,
}) => showDialog<String>(
  context: context,
  builder: (_) => _NameDialog(title: title, label: label, initial: initial),
);

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.title, required this.label, this.initial});
  final String title;
  final String label;
  final String? initial;
  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: _controller,
      autofocus: true,
      decoration: InputDecoration(labelText: widget.label),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Бас тарту'),
      ),
      FilledButton(
        onPressed: () {
          final text = _controller.text.trim();
          if (text.isNotEmpty) Navigator.pop(context, text);
        },
        child: const Text('Сақтау'),
      ),
    ],
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text, {this.trailing});
  final String text;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 8),
    child: Row(
      children: [
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.titleMedium),
        ),
        ?trailing,
      ],
    ),
  );
}

class _ChipSelector extends StatelessWidget {
  const _ChipSelector({
    required this.items,
    required this.selected,
    required this.onChanged,
    required this.emptyText,
  });
  final List<(String, String)> items;
  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return Text(emptyText, style: Theme.of(context).textTheme.bodySmall);
    }
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final (id, name) in items)
          FilterChip(
            label: Text(name),
            selected: selected.contains(id),
            onSelected: (value) => onChanged(
              value ? {...selected, id} : ({...selected}..remove(id)),
            ),
          ),
      ],
    );
  }
}

class StudentFormScreen extends StatefulWidget {
  const StudentFormScreen({this.initial, super.key});
  final Student? initial;
  @override
  State<StudentFormScreen> createState() => _StudentFormScreenState();
}

class _StudentFormScreenState extends State<StudentFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _school = SchoolRepository();
  final _accounts = AccountRepository();
  late final _name = TextEditingController(text: widget.initial?.fullName);
  late final _schoolName = TextEditingController(text: widget.initial?.school);
  late final _phone = TextEditingController(text: widget.initial?.accountPhone);
  late final _address = TextEditingController(
    text: widget.initial?.homeAddress,
  );
  late final _latitude = TextEditingController(
    text: widget.initial?.latitude?.toString(),
  );
  late final _longitude = TextEditingController(
    text: widget.initial?.longitude?.toString(),
  );
  late final _health = TextEditingController(
    text: widget.initial?.healthStatus,
  );
  late final _attendance = TextEditingController(
    text: widget.initial?.attendancePercentage.toString(),
  );
  late final _performance = TextEditingController(
    text: widget.initial?.academicPerformance,
  );
  late String? _classId = widget.initial?.classId;
  Set<String> _teacherIds = {};
  List<SchoolClass> _classes = const [];
  List<Teacher> _teachers = const [];
  Object? _loadError;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final classes = await _school.getClasses();
      final teachers = await TeacherRepository().getAll();
      final direct = widget.initial == null
          ? <String>{}
          : await _school.getDirectTeacherIds(widget.initial!.id);
      if (!mounted) return;
      setState(() {
        _classes = classes;
        _teachers = teachers;
        _teacherIds = direct;
        _loading = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _loadError = error;
          _loading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    for (final controller in [
      _name,
      _schoolName,
      _phone,
      _address,
      _latitude,
      _longitude,
      _health,
      _attendance,
      _performance,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _retryLoad() {
    setState(() {
      _loadError = null;
      _loading = true;
    });
    _load();
  }

  Future<void> _addClass() async {
    final name = await askName(
      context,
      title: 'Сынып қосу',
      label: 'Сынып атауы',
    );
    if (name == null) return;
    try {
      final admins = await _accounts.getAdmins();
      final id = await _school.saveClass(
        name: name,
        curatorAccountId: admins.isEmpty ? null : admins.first.id,
      );
      final classes = await _school.getClasses();
      if (mounted) {
        setState(() {
          _classes = classes;
          _classId = id;
        });
      }
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    }
  }

  Future<void> _searchIn2Gis() async {
    final address = _address.text.trim();
    if (address.isEmpty) {
      showMessage(context, 'Алдымен мекенжайды жазыңыз.');
      return;
    }
    final result = await DgisRouteService().openSearch(address);
    if (mounted && result == RouteOpenResult.failed) {
      showMessage(context, '2GIS ашылмады. Интернет байланысын тексеріңіз.');
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final coordinateError = Validators.coordinates(
      _latitude.text,
      _longitude.text,
    );
    if (coordinateError != null) {
      showMessage(context, coordinateError);
      return;
    }
    setState(() => _saving = true);
    try {
      final initial = widget.initial;
      final id = initial?.id ?? '';
      final selectedClass = _classes.where((item) => item.id == _classId);
      final name = _name.text.trim();
      final student = Student(
        id: id,
        fullName: name,
        school: _schoolName.text.trim(),
        className: selectedClass.isEmpty ? '' : selectedClass.first.name,
        curatorName: selectedClass.isEmpty
            ? ''
            : selectedClass.first.curatorName,
        educationForm: initial?.educationForm ?? 'Үйден оқыту',
        healthStatus: _health.text.trim().isEmpty
            ? 'Көрсетілмеген'
            : _health.text.trim(),
        attendancePercentage: int.tryParse(_attendance.text.trim()) ?? 0,
        academicPerformance: _performance.text.trim().isEmpty
            ? 'Әлі бағаланбаған'
            : _performance.text.trim(),
        homeAddress: _address.text.trim(),
        latitude: Validators.parseCoordinate(_latitude.text),
        longitude: Validators.parseCoordinate(_longitude.text),
        classId: _classId,
        avatarPath: initial?.avatarPath,
      );
      final result = await saveWithAccountLink(
        context,
        (link) => StudentRepository().saveWithAccount(
          phone: _phone.text,
          directTeacherIds: _teacherIds,
          student: student,
          linkExistingAccount: link,
        ),
      );
      if (!mounted || !result.saved) return;
      final password = result.password;
      if (password != null) {
        await showCredentials(
          context,
          name: name,
          phone: Validators.normalizePhone(_phone.text),
          password: password,
        );
      } else if (result.linked) {
        showMessage(context, linkedProfileMessage);
      }
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Өрісті толтырыңыз' : null;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.initial == null ? 'Оқушы қосу' : 'Оқушыны өзгерту'),
    ),
    body: _loading
        ? const LoadingView()
        : _loadError != null
        ? ErrorView(error: _loadError, onRetry: _retryLoad)
        : Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(AppSizes.screenPadding),
              children: [
                TextFormField(
                  controller: _name,
                  validator: _required,
                  decoration: const InputDecoration(labelText: 'Аты-жөні'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  validator: Validators.phone,
                  decoration: const InputDecoration(
                    labelText: 'Кіруге арналған телефон',
                    helperText: 'Оқушы мен ата-ана бір аккаунтпен осы нөмір арқылы кіреді',
                    helperMaxLines: 2,
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _schoolName,
                  validator: _required,
                  decoration: const InputDecoration(labelText: 'Мектеп'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        key: ValueKey(_classId),
                        initialValue: _classId,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Сынып'),
                        validator: (value) =>
                            value == null ? 'Сыныпты таңдаңыз' : null,
                        items: _classes
                            .map(
                              (item) => DropdownMenuItem(
                                value: item.id,
                                child: Text(item.name),
                              ),
                            )
                            .toList(),
                        onChanged: (value) => setState(() => _classId = value),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Жаңа сынып',
                      onPressed: _addClass,
                      icon: const Icon(Icons.add_circle_outline),
                    ),
                  ],
                ),
                const _SectionTitle('Мекенжай'),
                TextFormField(
                  controller: _address,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Тұратын мекенжайы',
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: _coordinate(_latitude, 'Ендік (lat)')),
                    const SizedBox(width: 8),
                    Expanded(child: _coordinate(_longitude, 'Бойлық (lon)')),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Координата болса, 2GIS маршрутты бірден құрады. Болмаса, '
                  'мекенжай бойынша іздеу ашылады.',
                  style: TextStyle(
                    color: AppColors.secondaryText,
                    fontSize: 12,
                  ),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _searchIn2Gis,
                    icon: const Icon(Icons.travel_explore),
                    label: const Text('Мекенжайды 2GIS-те тексеру'),
                  ),
                ),
                _SectionTitle('Мұғалімдер'),
                Text(
                  'Сыныпқа тағайындалған мұғалімдер оқушыны автоматты көреді. '
                  'Мұнда жеке тағайындауды белгілеңіз.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                _ChipSelector(
                  items: [for (final t in _teachers) (t.id, t.fullName)],
                  selected: _teacherIds,
                  emptyText: 'Мұғалімдер әлі қосылмаған.',
                  onChanged: (value) => setState(() => _teacherIds = value),
                ),
                const _SectionTitle('Қосымша'),
                TextFormField(
                  controller: _health,
                  decoration: const InputDecoration(
                    labelText: 'Денсаулық жағдайы',
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _attendance,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Қатысуы, %'),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) return null;
                    final number = int.tryParse(value.trim());
                    return number == null || number < 0 || number > 100
                        ? '0-ден 100-ге дейін жазыңыз'
                        : null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _performance,
                  decoration: const InputDecoration(
                    labelText: 'Жалпы үлгерімі',
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: const Icon(Icons.save_outlined),
                  label: Text(_saving ? 'Сақталуда...' : 'Сақтау'),
                ),
              ],
            ),
          ),
  );

  Widget _coordinate(TextEditingController controller, String label) =>
      TextFormField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(
          decimal: true,
          signed: true,
        ),
        decoration: InputDecoration(labelText: label),
      );
}

class TeacherFormScreen extends StatefulWidget {
  const TeacherFormScreen({this.initial, super.key});
  final Teacher? initial;
  @override
  State<TeacherFormScreen> createState() => _TeacherFormScreenState();
}

class _TeacherFormScreenState extends State<TeacherFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _school = SchoolRepository();
  late final _name = TextEditingController(text: widget.initial?.fullName);
  late final _position = TextEditingController(text: widget.initial?.position);
  late final _hours = TextEditingController(text: widget.initial?.workingHours);
  late final _phone = TextEditingController(
    text: widget.initial?.accountPhone ?? widget.initial?.phone,
  );
  late final _email = TextEditingController(text: widget.initial?.email);
  List<Subject> _subjects = const [];
  List<SchoolClass> _classes = const [];
  List<Student> _students = const [];
  Set<String> _subjectIds = {};
  Set<String> _classIds = {};
  Set<String> _studentIds = {};
  Object? _loadError;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final subjects = await _school.getSubjects();
      final classes = await _school.getClasses();
      final students = await StudentRepository().getAll();
      final current = widget.initial == null
          ? const TeacherAssignments()
          : await _school.getTeacherAssignments(widget.initial!.id);
      if (!mounted) return;
      setState(() {
        _subjects = subjects;
        _classes = classes;
        _students = students;
        _subjectIds = {...current.subjectIds};
        _classIds = {...current.classIds};
        _studentIds = {...current.studentIds};
        _loading = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _loadError = error;
          _loading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    for (final controller in [_name, _position, _hours, _phone, _email]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _retryLoad() {
    setState(() {
      _loadError = null;
      _loading = true;
    });
    _load();
  }

  Future<void> _addSubject() async {
    final name = await askName(context, title: 'Пән қосу', label: 'Пән атауы');
    if (name == null) return;
    try {
      final id = await _school.saveSubject(name: name);
      final subjects = await _school.getSubjects();
      if (mounted) {
        setState(() {
          _subjects = subjects;
          _subjectIds = {..._subjectIds, id};
        });
      }
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final initial = widget.initial;
      final id = initial?.id ?? '';
      final name = _name.text.trim();
      final phone = Validators.normalizePhone(_phone.text);
      final assignments = TeacherAssignments(
        subjectIds: _subjectIds,
        classIds: _classIds,
        studentIds: _studentIds,
      );
      final teacher = Teacher(
        id: id,
        fullName: name,
        position: _position.text.trim().isEmpty
            ? 'Мұғалім'
            : _position.text.trim(),
        workingHours: _hours.text.trim().isEmpty
            ? 'Келісім бойынша'
            : _hours.text.trim(),
        communicationStyle: initial?.communicationStyle ?? 'Келісім бойынша',
        consultationHours: initial?.consultationHours ?? 'Келісім бойынша',
        phone: phone,
        email: _email.text.trim().isEmpty ? null : _email.text.trim(),
        avatarPath: initial?.avatarPath,
      );
      final result = await saveWithAccountLink(
        context,
        (link) => TeacherRepository().saveWithAccount(
          phone: phone,
          assignments: assignments,
          teacher: teacher,
          linkExistingAccount: link,
        ),
      );
      if (!mounted || !result.saved) return;
      final password = result.password;
      if (password != null) {
        await showCredentials(
          context,
          name: name,
          phone: phone,
          password: password,
        );
      } else if (result.linked) {
        showMessage(context, linkedProfileMessage);
      }
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        widget.initial == null ? 'Мұғалім қосу' : 'Мұғалімді өзгерту',
      ),
    ),
    body: _loading
        ? const LoadingView()
        : _loadError != null
        ? ErrorView(error: _loadError, onRetry: _retryLoad)
        : Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(AppSizes.screenPadding),
              children: [
                TextFormField(
                  controller: _name,
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Өрісті толтырыңыз'
                      : null,
                  decoration: const InputDecoration(labelText: 'Аты-жөні'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  validator: Validators.phone,
                  decoration: const InputDecoration(
                    labelText: 'Кіруге арналған телефон',
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Электрондық пошта',
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _position,
                  decoration: const InputDecoration(labelText: 'Лауазымы'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _hours,
                  decoration: const InputDecoration(labelText: 'Жұмыс уақыты'),
                ),
                _SectionTitle(
                  'Пәндер',
                  trailing: TextButton.icon(
                    onPressed: _addSubject,
                    icon: const Icon(Icons.add),
                    label: const Text('Жаңа пән'),
                  ),
                ),
                _ChipSelector(
                  items: [for (final s in _subjects) (s.id, s.name)],
                  selected: _subjectIds,
                  emptyText: 'Пәндер әлі қосылмаған.',
                  onChanged: (value) => setState(() => _subjectIds = value),
                ),
                const _SectionTitle('Сыныптар'),
                _ChipSelector(
                  items: [for (final c in _classes) (c.id, c.name)],
                  selected: _classIds,
                  emptyText: 'Сыныптар әлі қосылмаған.',
                  onChanged: (value) => setState(() => _classIds = value),
                ),
                const _SectionTitle('Жеке тағайындалған оқушылар'),
                Text(
                  'Таңдалған сыныптардың оқушылары тізімге автоматты кіреді.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                _ChipSelector(
                  items: [for (final s in _students) (s.id, s.fullName)],
                  selected: _studentIds,
                  emptyText: 'Оқушылар әлі қосылмаған.',
                  onChanged: (value) => setState(() => _studentIds = value),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: const Icon(Icons.save_outlined),
                  label: Text(_saving ? 'Сақталуда...' : 'Сақтау'),
                ),
              ],
            ),
          ),
  );
}
