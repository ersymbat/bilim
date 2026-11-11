import 'package:flutter/material.dart';

import '../../core/constants/app_sizes.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/utils/error_text.dart';
import '../../models/app_user.dart';
import '../../models/parent_meeting.dart';
import '../../repositories/parent_meeting_repository.dart';
import '../../services/auth_session.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/list_controls.dart';
import '../../shared/widgets/state_views.dart';

class ParentMeetingsScreen extends StatefulWidget {
  const ParentMeetingsScreen({super.key});

  @override
  State<ParentMeetingsScreen> createState() => _ParentMeetingsScreenState();
}

class _ParentMeetingsScreenState extends State<ParentMeetingsScreen> {
  final _repository = ParentMeetingRepository();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _location = TextEditingController();

  /// Әдепкі: алдағы жиналыстар, ең жақыны жоғарыда.
  String? _when = 'upcoming';

  /// null: серверлік әдепкі тәртіп (алдағылары өсу, өткендері кему бойынша).
  String? _sort;
  late Future<List<ParentMeeting>> _meetings = _load();

  Future<List<ParentMeeting>> _load() =>
      _repository.getAll(when: _when, sort: _sort);

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _location.dispose();
    super.dispose();
  }

  void _reload() => setState(() {
    _meetings = _load();
  });

  String get _effectiveSort =>
      _sort ?? (_when == 'past' ? 'date_desc' : 'date_asc');

  Future<void> _guarded(Future<void> Function() action) async {
    try {
      await action();
      if (mounted) _reload();
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: FutureBuilder<List<ParentMeeting>>(
        future: _meetings,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ErrorView(error: snapshot.error, onRetry: _reload);
          }
          if (snapshot.connectionState != ConnectionState.done) {
            return const LoadingView();
          }
          final meetings = snapshot.data ?? const <ParentMeeting>[];
          return ListView(
            padding: const EdgeInsets.all(AppSizes.screenPadding),
            children: [
              const AppHeader(title: 'Ата-аналар жиналысы'),
              if (AuthSession.current?.role == UserRole.admin) ...[
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _create,
                  icon: const Icon(Icons.add),
                  label: const Text('Жиналыс қосу'),
                ),
              ],
              const SizedBox(height: 12),
              ListToolbar(
                padding: EdgeInsets.zero,
                filters: [
                  SegmentedButton<String>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: 'upcoming', label: Text('Алдағы')),
                      ButtonSegment(value: 'past', label: Text('Өткен')),
                      ButtonSegment(value: 'all', label: Text('Барлығы')),
                    ],
                    selected: {_when ?? 'all'},
                    onSelectionChanged: (value) {
                      _when = value.first == 'all' ? null : value.first;
                      _sort = null;
                      _reload();
                    },
                  ),
                ],
                sort: SortMenu(
                  value: _effectiveSort,
                  options: const [
                    SortOption('date_asc', 'Күні бойынша: ертерегі'),
                    SortOption('date_desc', 'Күні бойынша: кейінгісі'),
                  ],
                  onChanged: (value) {
                    _sort = value;
                    _reload();
                  },
                ),
              ),
              const SizedBox(height: 12),
              if (meetings.isEmpty)
                EmptyView(
                  icon: Icons.event_outlined,
                  message: switch (_when) {
                    'upcoming' => 'Алдағы жиналыстар жоспарланбаған',
                    'past' => 'Өткен жиналыстар жоқ',
                    _ => 'Жиналыстар әзірге жоспарланбаған',
                  },
                ),
              for (final meeting in meetings) ...[
                Card(
                  child: ListTile(
                    leading: Icon(
                      Icons.groups_outlined,
                      color: _isPast(meeting)
                          ? Theme.of(context).disabledColor
                          : null,
                    ),
                    title: Text(
                      _isPast(meeting)
                          ? '${meeting.title} · өтті'
                          : meeting.title,
                    ),
                    subtitle: Text(
                      '${DateFormatter.date(meeting.date)} · ${meeting.startTime}\n${meeting.location}\n${meeting.description}',
                    ),
                    isThreeLine: true,
                    trailing: AuthSession.current?.role == UserRole.admin
                        ? IconButton(
                            tooltip: 'Жою',
                            onPressed: () async {
                              final confirmed = await confirmAction(
                                context,
                                message: 'Жиналыс жойылсын ба?',
                              );
                              if (!confirmed) return;
                              await _guarded(
                                () => _repository.delete(meeting.id),
                              );
                            },
                            icon: const Icon(Icons.delete_outline),
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ],
          );
        },
      ),
    ),
  );

  static bool _isPast(ParentMeeting meeting) {
    final now = DateTime.now();
    return meeting.date.isBefore(DateTime(now.year, now.month, now.day));
  }

  static String _timeText(TimeOfDay time) =>
      '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

  Future<void> _create() async {
    final title = _title..clear();
    final description = _description..clear();
    final location = _location..text = 'Онлайн';
    var date = DateTime.now().add(const Duration(days: 7));
    var time = const TimeOfDay(hour: 18, minute: 0);
    final result = await showDialog<ParentMeeting>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Жиналыс қосу'),
          content: SingleChildScrollView(
            child: Column(
              children: [
                TextField(
                  controller: title,
                  decoration: const InputDecoration(labelText: 'Тақырып'),
                ),
                TextField(
                  controller: description,
                  decoration: const InputDecoration(labelText: 'Сипаттама'),
                ),
                TextField(
                  controller: location,
                  decoration: const InputDecoration(labelText: 'Өтетін орны'),
                ),
                ListTile(
                  title: const Text('Күні'),
                  subtitle: Text(DateFormatter.date(date)),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: date,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 3650)),
                    );
                    if (picked != null) setDialogState(() => date = picked);
                  },
                ),
                ListTile(
                  title: const Text('Уақыты'),
                  subtitle: Text(_timeText(time)),
                  onTap: () async {
                    final picked = await showTimePicker(
                      context: context,
                      initialTime: time,
                    );
                    if (picked != null) setDialogState(() => time = picked);
                  },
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
              onPressed: () => title.text.trim().isEmpty
                  ? null
                  : Navigator.pop(
                      context,
                      ParentMeeting(
                        id: 'meeting-${DateTime.now().microsecondsSinceEpoch}',
                        title: title.text.trim(),
                        description: description.text.trim(),
                        date: date,
                        startTime: _timeText(time),
                        location: location.text.trim(),
                        createdAt: DateTime.now(),
                      ),
                    ),
              child: const Text('Сақтау'),
            ),
          ],
        ),
      ),
    );
    if (result != null) {
      await _guarded(() => _repository.save(result));
    }
  }
}
