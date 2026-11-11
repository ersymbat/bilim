import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/utils/error_text.dart';
import '../../models/app_user.dart';
import '../../models/home_visit.dart';
import '../../models/student.dart';
import '../../models/school_structure.dart';
import '../../models/teacher.dart';
import '../../repositories/home_visit_repository.dart';
import '../../repositories/student_repository.dart';
import '../../repositories/teacher_repository.dart';
import '../../services/auth_session.dart';
import '../../services/dgis_route_service.dart';
import '../../services/home_visit_tools.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/list_controls.dart';
import '../../shared/widgets/state_views.dart';

class HomeVisitScreen extends StatefulWidget {
  const HomeVisitScreen({super.key});

  @override
  State<HomeVisitScreen> createState() => _HomeVisitScreenState();
}

class _HomeVisitScreenState extends State<HomeVisitScreen> {
  final _visits = HomeVisitRepository();
  final _studentsRepository = StudentRepository();
  final _teachersRepository = TeacherRepository();
  late Future<List<HomeVisit>> _items = _loadVisits();
  List<Student> _students = const [];
  List<Teacher> _teachers = const [];
  String? _studentId;
  String? _teacherId;
  HomeVisitStatus? _status;
  DateTime? _date;

  /// Әдепкі: соңғы барулар жоғарыда.
  String _sort = 'newest';

  bool get _isAdmin => AuthSession.current?.role == UserRole.admin;

  @override
  void initState() {
    super.initState();
    _loadFilters();
  }

  /// Мұғалім мен оқушы тек өз журналын көреді (сүзгі арқылы да кеңейтілмейді).
  Future<List<HomeVisit>> _loadVisits() async {
    final user = AuthSession.current;
    return _visits.getVisits(
      studentId: user?.role == UserRole.student ? user?.studentId : _studentId,
      teacherId: user?.role == UserRole.teacher ? user?.teacherId : _teacherId,
      status: _status,
      date: _date,
      sort: _sort,
    );
  }

  Future<void> _loadFilters() async {
    if (!_isAdmin) return;
    try {
      final students = await _studentsRepository.getAll();
      final teachers = await _teachersRepository.getAll();
      if (mounted) {
        setState(() {
          _students = students;
          _teachers = teachers;
        });
      }
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    }
  }

  void _reload() {
    if (_isAdmin && _students.isEmpty) _loadFilters();
    setState(() {
      _items = _loadVisits();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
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
            const AppHeader(title: 'Үйге бару журналы'),
            const SizedBox(height: 8),
            const Text(
              'Белгі тек пайдаланушы әрекетінен кейін сақталады. Картаны ашу барғанын растамайды.',
              style: TextStyle(color: AppColors.secondaryText),
            ),
            const SizedBox(height: 10),
            if (_isAdmin)
              FilledButton.icon(
                onPressed: _students.isEmpty || _teachers.isEmpty
                    ? null
                    : _create,
                icon: const Icon(Icons.add_home_work_outlined),
                label: const Text('Үйге баруды жоспарлау'),
              ),
            const SizedBox(height: 10),
            _filters(),
            const SizedBox(height: 10),
            Expanded(
              child: FutureBuilder<List<HomeVisit>>(
                future: _items,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return ErrorView(error: snapshot.error, onRetry: _reload);
                  }
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final items = snapshot.data ?? const <HomeVisit>[];
                  if (items.isEmpty) {
                    return const EmptyView(
                      icon: Icons.home_work_outlined,
                      message: 'Таңдалған сүзгі бойынша бару жоқ',
                    );
                  }
                  return ListView.separated(
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, index) => _VisitCard(
                      visit: items[index],
                      onTap: () => _showDetails(items[index]),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _filters() => Column(
    children: [
      if (_isAdmin) ...[
        Row(
          children: [
            Expanded(
              child: _dropdown<String>(
                'Оқушы',
                _studentId ?? '',
                [
                  ('', 'Барлық оқушы'),
                  ..._students.map((item) => (item.id, item.fullName)),
                ],
                (value) {
                  _studentId = value.isEmpty ? null : value;
                  _reload();
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _dropdown<String>(
                'Мұғалім',
                _teacherId ?? '',
                [
                  ('', 'Барлық мұғалім'),
                  ..._teachers.map((item) => (item.id, item.fullName)),
                ],
                (value) {
                  _teacherId = value.isEmpty ? null : value;
                  _reload();
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
      ],
      Row(
        children: [
          Expanded(
            child: DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _status?.name ?? '',
              decoration: const InputDecoration(
                labelText: 'Нәтиже',
                isDense: true,
                border: OutlineInputBorder(),
              ),
              items: [
                const DropdownMenuItem(
                  value: '',
                  child: Text('Барлық мәртебе'),
                ),
                ...HomeVisitStatus.values.map(
                  (item) => DropdownMenuItem(
                    value: item.name,
                    child: Text(item.label),
                  ),
                ),
              ],
              onChanged: (value) {
                _status = value == null || value.isEmpty
                    ? null
                    : HomeVisitStatus.values.byName(value);
                _reload();
              },
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _date ?? DateTime.now(),
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2100),
                );
                if (picked != null && mounted) {
                  _date = picked;
                  _reload();
                }
              },
              icon: const Icon(Icons.calendar_month_outlined),
              label: Text(
                _date == null
                    ? 'Кез келген күн'
                    : DateFormat('dd.MM.yyyy').format(_date!),
              ),
            ),
          ),
          if (_date != null)
            IconButton(
              onPressed: () {
                _date = null;
                _reload();
              },
              icon: const Icon(Icons.close),
            ),
          SortMenu(
            value: _sort,
            options: const [
              SortOption('newest', 'Алдымен соңғылары'),
              SortOption('oldest', 'Алдымен ертеректері'),
            ],
            onChanged: (value) {
              _sort = value;
              _reload();
            },
          ),
        ],
      ),
    ],
  );

  Widget _dropdown<T>(
    String label,
    T value,
    List<(T, String)> values,
    ValueChanged<T> onChanged,
  ) => DropdownButtonFormField<T>(
    isExpanded: true,
    initialValue: value,
    decoration: InputDecoration(
      labelText: label,
      isDense: true,
      border: const OutlineInputBorder(),
    ),
    items: values
        .map(
          (item) => DropdownMenuItem(
            value: item.$1,
            child: Text(item.$2, overflow: TextOverflow.ellipsis),
          ),
        )
        .toList(),
    onChanged: (selected) {
      if (selected != null) onChanged(selected);
    },
  );

  Future<void> _showDetails(HomeVisit visit) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _Details(
        visit: visit,
        repository: _visits,
        canManage:
            AuthSession.current?.role == UserRole.teacher &&
            AuthSession.current?.teacherId == visit.teacherId,
      ),
    );
    if (mounted) _reload();
  }

  Future<void> _create() async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _CreateVisit(
        students: _students,
        teachers: _teachers,
        repository: _visits,
      ),
    );
    if (result == true && mounted) _reload();
  }
}

class _CreateVisit extends StatefulWidget {
  const _CreateVisit({
    required this.students,
    required this.teachers,
    required this.repository,
  });
  final List<Student> students;
  final List<Teacher> teachers;
  final HomeVisitRepository repository;
  @override
  State<_CreateVisit> createState() => _CreateVisitState();
}

class _CreateVisitState extends State<_CreateVisit> {
  final _address = TextEditingController();

  /// Мұғалімнің өз пәндерінің бірі.
  String? _subject;
  Student? _student;

  /// Оқушының толық карточкасы: координаталар тек осында бар.
  Student? _profile;
  Teacher? _teacher;
  DateTime _date = DateTime.now().add(const Duration(days: 1));
  TimeOfDay _start = const TimeOfDay(hour: 16, minute: 0);
  TimeOfDay _end = const TimeOfDay(hour: 17, minute: 0);
  bool _addressLoading = false;
  bool _saving = false;

  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  /// Мекенжай оқушы профилінен алынады. Тізімде ол жоқ, сондықтан толық
  /// карточка сұралады.
  Future<void> _fillAddress(Student selected) async {
    setState(() {
      _addressLoading = true;
      _address.text = selected.homeAddress;
    });
    try {
      final student = await StudentRepository().getById(selected.id);
      if (!mounted || student == null || _student?.id != selected.id) return;
      setState(() {
        _profile = student;
        _address.text = student.homeAddress;
      });
    } catch (error) {
      if (mounted) _error(errorText(error));
    } finally {
      if (mounted && _student?.id == selected.id) {
        setState(() => _addressLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(
      AppSizes.screenPadding,
      18,
      AppSizes.screenPadding,
      MediaQuery.viewInsetsOf(context).bottom + 18,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Жаңа үйге бару', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        DropdownButtonFormField<Student>(
          isExpanded: true,
          initialValue: _student,
          decoration: const InputDecoration(labelText: 'Оқушы'),
          items: widget.students
              .map(
                (item) =>
                    DropdownMenuItem(value: item, child: Text(item.fullName)),
              )
              .toList(),
          onChanged: (value) {
            setState(() {
              _student = value;
              _profile = null;
              if (value == null) {
                _addressLoading = false;
                _address.clear();
              }
            });
            if (value != null) _fillAddress(value);
          },
        ),
        DropdownButtonFormField<Teacher>(
          isExpanded: true,
          initialValue: _teacher,
          decoration: const InputDecoration(labelText: 'Мұғалім'),
          items: widget.teachers
              .map(
                (item) =>
                    DropdownMenuItem(value: item, child: Text(item.fullName)),
              )
              .toList(),
          onChanged: (value) {
            setState(() {
              _teacher = value;
              final own = value?.subjects ?? const [];
              if (!own.any((item) => item.name == _subject)) {
                _subject = own.length == 1 ? own.first.name : null;
              }
            });
          },
        ),
        if (_teacher != null && _teacher!.subjects.isEmpty)
          InputDecorator(
            decoration: const InputDecoration(labelText: 'Пән'),
            child: Text(
              'Бұл мұғалімге пән тағайындалмаған.',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          )
        else
          // Мұғалім өз пәнінен ғана сабақ береді.
          DropdownButtonFormField<String>(
            key: ValueKey('visit-subject-${_teacher?.id}'),
            isExpanded: true,
            initialValue: _subject,
            decoration: InputDecoration(
              labelText: 'Пән',
              hintText: _teacher == null ? 'Алдымен мұғалімді таңдаңыз' : null,
            ),
            items: [
              for (final item in _teacher?.subjects ?? const <Subject>[])
                DropdownMenuItem(value: item.name, child: Text(item.name)),
            ],
            onChanged: (value) => setState(() => _subject = value),
          ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: _date,
              firstDate: DateTime.now().subtract(const Duration(days: 1)),
              lastDate: DateTime.now().add(const Duration(days: 730)),
            );
            if (picked != null && mounted) setState(() => _date = picked);
          },
          icon: const Icon(Icons.calendar_today_outlined),
          label: Text(DateFormat('dd.MM.yyyy').format(_date)),
        ),
        Row(
          children: [
            Expanded(child: _timeButton('Басталуы', _start, true)),
            const SizedBox(width: 8),
            Expanded(child: _timeButton('Аяқталуы', _end, false)),
          ],
        ),
        TextField(
          controller: _address,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Оқушының мекенжайы',
            hintText: 'Үйдегі сабақтың толық мекенжайы',
          ),
        ),
        const SizedBox(height: 14),
        FilledButton(
          onPressed: _saving || _addressLoading ? null : _save,
          child: _saving
              ? const CircularProgressIndicator()
              : const Text('Баруды сақтау'),
        ),
      ],
    ),
  );

  Widget _timeButton(String label, TimeOfDay time, bool start) =>
      OutlinedButton(
        onPressed: () async {
          final picked = await showTimePicker(
            context: context,
            initialTime: time,
          );
          if (picked != null && mounted) {
            setState(() {
              if (start) {
                _start = picked;
              } else {
                _end = picked;
              }
            });
          }
        },
        child: Text('$label: ${time.format(context)}'),
      );

  Future<void> _save() async {
    if (_student == null || _teacher == null || _address.text.trim().isEmpty) {
      _error('Оқушыны, мұғалімді және оқушының мекенжайын толтырыңыз.');
      return;
    }
    if (_toMinutes(_end) <= _toMinutes(_start)) {
      _error('Аяқталу уақыты басталу уақытынан кейін болуы керек.');
      return;
    }
    if (_subject == null) {
      _error('Мұғалімнің пәнін таңдаңыз.');
      return;
    }
    // Координаталар көрінбейді: олар профильден алынады және мекенжай
    // өзгермеген болса ғана жіберіледі, әйтпесе басқа нүктені көрсетер еді.
    final profile = _profile;
    final coordinates =
        profile != null &&
            profile.id == _student!.id &&
            profile.homeAddress.trim() == _address.text.trim() &&
            DgisRouteService.validCoordinates(
              profile.latitude,
              profile.longitude,
            )
        ? (profile.latitude!, profile.longitude!)
        : null;
    setState(() => _saving = true);
    try {
      await widget.repository.create(
        student: _student!,
        teacher: _teacher!,
        date: _date,
        startTime: _timeText(_start),
        endTime: _timeText(_end),
        address: _address.text,
        latitude: coordinates?.$1,
        longitude: coordinates?.$2,
        subject: _subject!,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) _error(errorText(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _error(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  String _timeText(TimeOfDay time) =>
      '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

  int _toMinutes(TimeOfDay time) => time.hour * 60 + time.minute;
}

class _VisitCard extends StatelessWidget {
  const _VisitCard({required this.visit, required this.onTap});
  final HomeVisit visit;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => AppCard(
    onTap: onTap,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                DateFormat('dd.MM.yyyy').format(visit.scheduledDate),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            _StatusBadge(status: visit.status),
          ],
        ),
        const SizedBox(height: 6),
        Text(visit.studentName),
        Text(visit.teacherName, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 4),
        Text(
          '${visit.scheduledStartTime}–${visit.scheduledEndTime} · ${visit.address}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    ),
  );
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});
  final HomeVisitStatus status;
  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      HomeVisitStatus.planned => AppColors.info,
      HomeVisitStatus.onTheWay => AppColors.warning,
      HomeVisitStatus.arrived => AppColors.purple,
      HomeVisitStatus.completed => AppColors.success,
      HomeVisitStatus.notHeld || HomeVisitStatus.cancelled => AppColors.error,
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Text(status.label, style: TextStyle(color: color, fontSize: 12)),
      ),
    );
  }
}

class _Details extends StatefulWidget {
  const _Details({
    required this.visit,
    required this.repository,
    required this.canManage,
  });
  final HomeVisit visit;
  final HomeVisitRepository repository;
  final bool canManage;
  @override
  State<_Details> createState() => _DetailsState();
}

class _DetailsState extends State<_Details> {
  final _tools = HomeVisitTools();
  late final _comment = TextEditingController(text: widget.visit.comment ?? '');
  final _reasonText = TextEditingController();
  bool _busy = false;
  @override
  void dispose() {
    _comment.dispose();
    _reasonText.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final visit = widget.visit;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSizes.screenPadding,
        20,
        AppSizes.screenPadding,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            visit.studentName,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Text('Мұғалім: ${visit.teacherName}'),
          Text(
            '${DateFormat('dd.MM.yyyy').format(visit.scheduledDate)}, ${visit.scheduledStartTime}–${visit.scheduledEndTime}',
          ),
          const SizedBox(height: 10),
          _StatusBadge(status: visit.status),
          const SizedBox(height: 10),
          Text('Мекенжай: ${visit.address}'),
          if (visit.departedAt != null)
            Text('Жолға шығу: ${_time(visit.departedAt!)}'),
          if (visit.arrivedAt != null) ...[
            Text('Келу: ${_time(visit.arrivedAt!)}'),
            Text(_verification(visit)),
          ],
          if (visit.leftAt != null) Text('Аяқталуы: ${_time(visit.leftAt!)}'),
          if (visit.outcomeReason != null)
            Text('Себебі: ${visit.outcomeReason}'),
          const SizedBox(height: 12),
          if (AuthSession.current?.role != UserRole.student)
            FilledButton.icon(
              onPressed: _busy ? null : _openMap,
              icon: const Icon(Icons.directions),
              label: const Text('Маршрут'),
            ),
          const SizedBox(height: 8),
          if (widget.canManage)
            TextField(
              controller: _comment,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Мұғалімнің түсіндірмесі',
                border: OutlineInputBorder(),
              ),
            ),
          const SizedBox(height: 8),
          if (widget.canManage && visit.status == HomeVisitStatus.planned) ...[
            FilledButton.icon(
              onPressed: _busy ? null : _start,
              icon: const Icon(Icons.directions_walk),
              label: const Text('Жолға шығуды белгілеу'),
            ),
            OutlinedButton(
              onPressed: _busy ? null : () => _finish(false),
              child: const Text('Баруды тоқтату'),
            ),
            OutlinedButton(
              onPressed: _busy ? null : () => _finish(true),
              child: const Text('Сабақ өтпеді'),
            ),
          ],
          if (widget.canManage && visit.status == HomeVisitStatus.onTheWay) ...[
            // Координатасыз бару тек мекенжаймен жүреді: GPS-ті салыстыратын нүкте жоқ.
            if (DgisRouteService.validCoordinates(
              visit.latitude,
              visit.longitude,
            ))
              FilledButton.icon(
                onPressed: _busy ? null : _gps,
                icon: const Icon(Icons.my_location),
                label: const Text('GPS арқылы келгенді тексеру'),
              ),
            OutlinedButton(
              onPressed: _busy ? null : _manual,
              child: const Text('GPS-сыз келгенді белгілеу'),
            ),
            OutlinedButton(
              onPressed: _busy ? null : () => _finish(true),
              child: const Text('Сабақ өтпеді'),
            ),
          ],
          if (widget.canManage && visit.status == HomeVisitStatus.arrived)
            FilledButton.icon(
              onPressed: _busy ? null : _complete,
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('Сабақты аяқтау'),
            ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.all(8),
              child: Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }

  String _time(DateTime value) => DateFormat('HH:mm').format(value.toLocal());
  String _verification(HomeVisit visit) => visit.arrivalVerification == 'gps'
      ? 'Растау тәсілі: GPS, қашықтық ${visit.arrivalDistanceM?.round() ?? '—'} м.'
      : visit.arrivalVerification == 'manual'
      ? 'Растау тәсілі: мұғалімнің қолмен белгілеуі. GPS расталмады.'
      : 'Растау тәсілі көрсетілмеген.';
  Future<void> _openMap() async {
    final opened = await _tools.open2Gis(widget.visit);
    if (!opened && mounted) {
      _message('2GIS ашылмады. Интернет байланысын тексеріңіз.');
    }
  }

  Future<void> _start() =>
      _save(() => widget.repository.startJourney(widget.visit.id));
  Future<void> _gps() async {
    setState(() => _busy = true);
    try {
      final check = await _tools.verifyArrival(widget.visit);
      await widget.repository.markArrived(
        widget.visit.id,
        verification: 'gps',
        distanceM: check.distance,
        latitude: check.latitude,
        longitude: check.longitude,
      );
      _updated('GPS арқылы орналасу расталды.');
    } catch (error) {
      if (mounted) _message(errorText(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _manual() async {
    final okay = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Қолмен растау'),
        content: const Text(
          'Бұл белгі GPS арқылы расталмайды. Жалғастыру керек пе?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Бас тарту'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Белгілеу'),
          ),
        ],
      ),
    );
    if (okay == true) {
      await _save(
        () => widget.repository.markArrived(
          widget.visit.id,
          verification: 'manual',
        ),
      );
    }
  }

  Future<void> _complete() => _save(
    () => widget.repository.complete(widget.visit.id, comment: _comment.text),
  );
  Future<void> _finish(bool notHeld) async {
    final reason = await _reason(
      notHeld ? 'Сабақ неге өтпеді?' : 'Бас тарту себебі',
    );
    if (reason == null) return;
    await _save(
      notHeld
          ? () => widget.repository.markNotHeld(widget.visit.id, reason)
          : () => widget.repository.cancel(widget.visit.id, reason),
    );
  }

  Future<String?> _reason(String title) async {
    final controller = _reasonText..clear();
    return showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Себеп',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Бас тарту'),
          ),
          FilledButton(
            onPressed: () => controller.text.trim().isEmpty
                ? null
                : Navigator.pop(context, controller.text.trim()),
            child: const Text('Сақтау'),
          ),
        ],
      ),
    );
  }

  Future<void> _save(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
      _updated('Деректер сақталды.');
    } catch (error) {
      if (mounted) _message(errorText(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _updated(String message) {
    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _message(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }
}
