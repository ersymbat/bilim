import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/network/api_exception.dart';
import '../../core/utils/date_formatter.dart';
import '../../models/teacher.dart';
import '../../models/teacher_location.dart';
import '../../repositories/teacher_location_repository.dart';
import '../../repositories/teacher_repository.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/map_layers.dart';
import '../../shared/widgets/state_views.dart';
import 'location_format.dart';

class TeacherRouteArgs {
  const TeacherRouteArgs({this.teacherId, this.teacherName});

  final String? teacherId;
  final String? teacherName;
}

/// Мұғалімнің таңдалған күнгі маршруты. Тарих 30 күн сақталады.
class TeacherRouteHistoryScreen extends StatefulWidget {
  const TeacherRouteHistoryScreen({this.args, super.key});

  final TeacherRouteArgs? args;

  @override
  State<TeacherRouteHistoryScreen> createState() =>
      _TeacherRouteHistoryScreenState();
}

class _TeacherRouteHistoryScreenState extends State<TeacherRouteHistoryScreen> {
  static const _retentionDays = 30;
  static const _sessionColors = [
    AppColors.primary,
    AppColors.info,
    AppColors.purple,
    AppColors.warning,
  ];

  final _repository = TeacherLocationRepository();
  final _map = MapController();
  late final Future<List<Teacher>> _teachers = TeacherRepository().getAll();
  late String? _teacherId = widget.args?.teacherId;
  DateTime _date = DateUtils.dateOnly(DateTime.now());
  Future<LocationHistory>? _history;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final id = _teacherId;
    setState(() {
      _history = id == null ? null : _repository.history(id, _date);
    });
  }

  Future<void> _pickDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: today.subtract(const Duration(days: _retentionDays - 1)),
      lastDate: today,
      helpText: 'Күнді таңдаңыз',
    );
    if (picked == null) return;
    _date = picked;
    _load();
  }

  void _fit(List<LatLng> points) {
    if (points.isEmpty) return;
    if (points.length == 1) {
      _map.move(points.single, 16);
      return;
    }
    _map.fitCamera(
      CameraFit.coordinates(
        coordinates: points,
        padding: const EdgeInsets.all(36),
        maxZoom: 17,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(AppSizes.screenPadding),
        children: [
          const AppHeader(title: 'Мұғалімнің маршруты'),
          const SizedBox(height: 12),
          FutureBuilder<List<Teacher>>(
            future: _teachers,
            builder: (context, snapshot) {
              final teachers = snapshot.data ?? const <Teacher>[];
              final known = teachers.any((item) => item.id == _teacherId);
              return DropdownButtonFormField<String>(
                initialValue: known ? _teacherId : null,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'Мұғалім',
                  hintText: snapshot.hasData
                      ? 'Мұғалімді таңдаңыз'
                      : widget.args?.teacherName ?? 'Жүктелуде…',
                ),
                items: [
                  for (final teacher in teachers)
                    DropdownMenuItem(
                      value: teacher.id,
                      child: Text(teacher.fullName),
                    ),
                ],
                onChanged: (value) {
                  _teacherId = value;
                  _load();
                },
              );
            },
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _pickDate,
            icon: const Icon(Icons.calendar_month_outlined),
            label: Text('Күні: ${DateFormatter.date(_date)}'),
          ),
          const SizedBox(height: 14),
          if (_history == null)
            const EmptyView(
              message: 'Мұғалімді таңдаңыз',
              icon: Icons.person_search_outlined,
            )
          else
            FutureBuilder<LocationHistory>(
              future: _history,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  final error = snapshot.error;
                  if (error is ApiException &&
                      error.code == 'LOCATION_HISTORY_EXPIRED') {
                    return const EmptyView(
                      message: 'Бұл күннің тарихы өшірілген',
                      hint: 'Маршрут 30 күн сақталады.',
                      icon: Icons.history_toggle_off_rounded,
                    );
                  }
                  return ErrorView(error: error, onRetry: _load);
                }
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Padding(
                    padding: EdgeInsets.all(32),
                    child: LoadingView(),
                  );
                }
                return _HistoryView(
                  history: snapshot.data!,
                  map: _map,
                  colors: _sessionColors,
                  onReady: _fit,
                );
              },
            ),
        ],
      ),
    ),
  );
}

class _HistoryView extends StatelessWidget {
  const _HistoryView({
    required this.history,
    required this.map,
    required this.colors,
    required this.onReady,
  });

  final LocationHistory history;
  final MapController map;
  final List<Color> colors;
  final ValueChanged<List<LatLng>> onReady;

  @override
  Widget build(BuildContext context) {
    final sessions = history.sessions;
    final all = history.allPoints;
    if (sessions.isEmpty) {
      return const EmptyView(
        message: 'Бұл күні жұмыс күні ашылмаған',
        hint: 'Мұғалім геолокацияны қоспаған немесе басқа күнді таңдаңыз.',
        icon: Icons.location_off_outlined,
      );
    }
    final coordinates = [for (final point in all) point.point];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (all.isEmpty)
          const AppCard(
            child: Text(
              'Жұмыс күні ашылған, бірақ құрылғыдан бірде-бір координат '
              'келмеген.',
            ),
          )
        else
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSizes.cardRadius),
            child: SizedBox(
              height: 340,
              child: FlutterMap(
                key: ValueKey('${history.teacherId}-${history.date}'),
                mapController: map,
                options: MapOptions(
                  initialCenter: coordinates.first,
                  initialZoom: 14,
                  onMapReady: () => onReady(coordinates),
                ),
                children: [
                  MapBase.tiles(),
                  PolylineLayer(
                    polylines: [
                      for (var index = 0; index < sessions.length; index++)
                        if (sessions[index].points.length > 1)
                          Polyline(
                            points: [
                              for (final point in sessions[index].points)
                                point.point,
                            ],
                            strokeWidth: 4,
                            color: colors[index % colors.length],
                          ),
                    ],
                  ),
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: all.first.point,
                        width: 32,
                        height: 32,
                        child: const Icon(
                          Icons.trip_origin_rounded,
                          color: AppColors.success,
                        ),
                      ),
                      Marker(
                        point: all.last.point,
                        width: 36,
                        height: 36,
                        alignment: Alignment.topCenter,
                        child: const Icon(
                          Icons.location_on_rounded,
                          color: AppColors.error,
                          size: 36,
                        ),
                      ),
                    ],
                  ),
                  MapBase.attribution(),
                ],
              ),
            ),
          ),
        const SizedBox(height: 12),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                history.teacherName,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              _row(
                context,
                'Белсенділік',
                '${clockTime(sessions.first.startedAt)} – '
                    '${sessions.last.endedAt == null ? 'әлі ашық' : clockTime(sessions.last.endedAt!)}',
              ),
              _row(
                context,
                'Соңғы жаңарту',
                all.isEmpty ? 'жоқ' : clockTime(all.last.recordedAt),
              ),
              _row(context, 'Нүктелер', '${all.length}'),
            ],
          ),
        ),
        const SizedBox(height: 8),
        for (var index = 0; index < sessions.length; index++)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              Icons.timeline_rounded,
              color: colors[index % colors.length],
            ),
            title: Text(
              '${clockTime(sessions[index].startedAt)} – '
              '${sessions[index].endedAt == null ? 'әлі ашық' : clockTime(sessions[index].endedAt!)}',
            ),
            subtitle: Text('${sessions[index].points.length} нүкте'),
          ),
      ],
    );
  }

  Widget _row(BuildContext context, String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        SizedBox(
          width: 120,
          child: Text(label, style: Theme.of(context).textTheme.bodySmall),
        ),
        Expanded(child: Text(value)),
      ],
    ),
  );
}
