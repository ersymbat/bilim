import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../app/routes.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../models/teacher_location.dart';
import '../../services/teacher_location_feed.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/map_layers.dart';
import '../../shared/widgets/profile_avatar.dart';
import '../../shared/widgets/state_views.dart';
import 'location_format.dart';
import 'teacher_route_history_screen.dart';

enum _Filter {
  all('Барлығы'),
  online('Онлайн'),
  noConnection('Байланыс жоқ'),
  disabled('Өшірулі');

  const _Filter(this.label);
  final String label;

  bool accepts(TrackingStatus status) => switch (this) {
    all => true,
    online => status == TrackingStatus.online,
    noConnection => status == TrackingStatus.noConnection,
    disabled => status == TrackingStatus.disabled,
  };
}

/// Әкімшінің «Мұғалімдер геолокациясы» картасы: курьерлер картасы сияқты,
/// маркерлер бетті қайта жүктемей жылжиды.
class TeacherLocationsMapScreen extends StatefulWidget {
  const TeacherLocationsMapScreen({super.key});

  @override
  State<TeacherLocationsMapScreen> createState() =>
      _TeacherLocationsMapScreenState();
}

class _TeacherLocationsMapScreenState extends State<TeacherLocationsMapScreen> {
  final _feed = TeacherLocationFeed();
  final _map = MapController();
  final _search = TextEditingController();
  _Filter _filter = _Filter.all;
  String? _selectedId;
  bool _mapReady = false;
  bool _fitted = false;

  @override
  void initState() {
    super.initState();
    _feed.addListener(_fitOnce);
    _feed.start();
  }

  @override
  void dispose() {
    _feed.removeListener(_fitOnce);
    _feed.dispose();
    _search.dispose();
    super.dispose();
  }

  /// Алғаш жүктелгенде барлық мұғалімді көрсететіндей масштаб.
  void _fitOnce() {
    if (_fitted || !_mapReady || !_feed.loaded) return;
    final points = [
      for (final item in _feed.teachers)
        if (item.point != null && item.trackingEnabled) item.point!,
    ];
    _fitted = true;
    if (points.isEmpty) return;
    if (points.length == 1) {
      _map.move(points.single, 15);
    } else {
      _map.fitCamera(
        CameraFit.coordinates(
          coordinates: points,
          padding: const EdgeInsets.fromLTRB(60, 160, 60, 220),
          maxZoom: 16,
        ),
      );
    }
  }

  List<TeacherLocation> _visible(DateTime now) {
    final query = _search.text.trim().toLowerCase();
    return [
      for (final item in _feed.teachers)
        if (_filter.accepts(item.statusAt(now)) &&
            (query.isEmpty || item.teacherName.toLowerCase().contains(query)))
          item,
    ];
  }

  void _select(TeacherLocation teacher, {bool center = true}) {
    setState(() => _selectedId = teacher.teacherId);
    final point = teacher.point;
    if (center && point != null && _mapReady) {
      _map.move(point, math.max(_map.camera.zoom, 15));
    }
  }

  void _openHistory(TeacherLocation teacher) => Navigator.pushNamed(
    context,
    AppRoutes.teacherRouteHistory,
    arguments: TeacherRouteArgs(
      teacherId: teacher.teacherId,
      teacherName: teacher.teacherName,
    ),
  );

  Future<void> _showList(DateTime now) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 0.92,
      builder: (context, controller) {
        final items = _visible(now);
        if (items.isEmpty) {
          return const EmptyView(
            message: 'Сүзгіге сай мұғалім жоқ',
            icon: Icons.person_search_outlined,
          );
        }
        return ListView.separated(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          itemCount: items.length,
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (context, index) {
            final item = items[index];
            final status = item.statusAt(now);
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: ProfileAvatar(path: item.avatarPath, radius: 20),
              title: Text(item.teacherName),
              subtitle: Text(
                item.point == null
                    ? 'Координат әлі келмеген'
                    : 'Жаңарту: ${agoText(item.lastUpdate, now: now)}',
              ),
              trailing: Icon(
                Icons.circle,
                size: 12,
                color: statusColor(status),
              ),
              onTap: () {
                Navigator.pop(sheetContext);
                _select(item);
              },
            );
          },
        );
      },
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    body: ListenableBuilder(
      listenable: _feed,
      builder: (context, _) {
        final now = DateTime.now();
        final visible = _visible(now);
        final selected = _selectedId == null ? null : _feed.byId(_selectedId!);
        return Stack(
          children: [
            FlutterMap(
              mapController: _map,
              options: MapOptions(
                initialCenter: MapBase.center,
                initialZoom: 12,
                onMapReady: () {
                  _mapReady = true;
                  _fitOnce();
                },
                onTap: (_, _) => setState(() => _selectedId = null),
              ),
              children: [
                MapBase.tiles(),
                for (final teacher in visible)
                  if (teacher.point != null)
                    _AnimatedTeacherMarker(
                      key: ValueKey(teacher.teacherId),
                      teacher: teacher,
                      status: teacher.statusAt(now),
                      selected: teacher.teacherId == _selectedId,
                      onTap: () => _select(teacher, center: false),
                    ),
                MapBase.attribution(),
              ],
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _TopBar(
                      feed: _feed,
                      search: _search,
                      onSearch: () => setState(() {}),
                      onList: () => _showList(now),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 38,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          for (final filter in _Filter.values)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text(
                                  '${filter.label} '
                                  '${_feed.teachers.where((t) => filter.accepts(t.statusAt(now))).length}',
                                ),
                                selected: _filter == filter,
                                onSelected: (_) =>
                                    setState(() => _filter = filter),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (_feed.error != null && !_feed.loaded) ...[
                      const SizedBox(height: 8),
                      AppCard(
                        child: ErrorView(
                          error: _feed.error,
                          onRetry: _feed.reload,
                        ),
                      ),
                    ] else if (_feed.loaded && _feed.teachers.isEmpty) ...[
                      const SizedBox(height: 8),
                      const AppCard(
                        child: Text(
                          'Әзірге ешбір мұғалім жұмыс күнін бастамаған. Мұғалім '
                          'өз қолданбасында «Геолокация» бөлімінен жұмыс күнін '
                          'бастағанда, ол картада пайда болады.',
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (selected != null)
              Positioned(
                left: 12,
                right: 12,
                bottom: 12,
                child: SafeArea(
                  top: false,
                  child: _TeacherCard(
                    teacher: selected,
                    now: now,
                    onCenter: selected.point == null
                        ? null
                        : () => _select(selected),
                    onHistory: () => _openHistory(selected),
                    onClose: () => setState(() => _selectedId = null),
                  ),
                ),
              ),
            if (!_feed.loaded && _feed.error == null)
              const Center(child: CircularProgressIndicator()),
          ],
        );
      },
    ),
  );
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.feed,
    required this.search,
    required this.onSearch,
    required this.onList,
  });

  final TeacherLocationFeed feed;
  final TextEditingController search;
  final VoidCallback onSearch;
  final VoidCallback onList;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.fromLTRB(4, 4, 8, 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              onPressed: () => Navigator.maybePop(context),
              icon: const Icon(Icons.arrow_back_ios_new_rounded),
              tooltip: 'Артқа',
            ),
            Expanded(
              child: TextField(
                controller: search,
                onChanged: (_) => onSearch(),
                decoration: const InputDecoration(
                  hintText: 'Мұғалімді іздеу',
                  border: InputBorder.none,
                  isDense: true,
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
            ),
            IconButton(
              onPressed: onList,
              icon: const Icon(Icons.format_list_bulleted_rounded),
              tooltip: 'Тізім',
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 8, 6),
          child: Row(
            children: [
              Icon(
                feed.state == FeedState.live
                    ? Icons.sensors_rounded
                    : feed.state == FeedState.reconnecting
                    ? Icons.sensors_off_rounded
                    : Icons.sync_rounded,
                size: 16,
                color: feed.state == FeedState.reconnecting
                    ? AppColors.warning
                    : AppColors.success,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Мұғалімдер геолокациясы · ${feed.state.label}',
                  style: Theme.of(context).textTheme.bodySmall,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _LatLngTween extends Tween<LatLng> {
  _LatLngTween({required LatLng begin, required LatLng end})
    : super(begin: begin, end: end);

  @override
  LatLng lerp(double t) => LatLng(
    begin!.latitude + (end!.latitude - begin!.latitude) * t,
    begin!.longitude + (end!.longitude - begin!.longitude) * t,
  );
}

/// Жаңа координат келгенде маркер секірмей, жаңа орынға жылжиды.
class _AnimatedTeacherMarker extends StatelessWidget {
  const _AnimatedTeacherMarker({
    required this.teacher,
    required this.status,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final TeacherLocation teacher;
  final TrackingStatus status;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<LatLng>(
    tween: _LatLngTween(begin: teacher.point!, end: teacher.point!),
    duration: const Duration(milliseconds: 1200),
    curve: Curves.easeInOut,
    builder: (context, point, child) => MarkerLayer(
      markers: [
        Marker(
          point: point,
          width: 132,
          height: 76,
          alignment: Alignment.topCenter,
          child: child!,
        ),
      ],
    ),
    child: GestureDetector(
      onTap: onTap,
      child: _MarkerBody(teacher: teacher, status: status, selected: selected),
    ),
  );
}

class _MarkerBody extends StatelessWidget {
  const _MarkerBody({
    required this.teacher,
    required this.status,
    required this.selected,
  });

  final TeacherLocation teacher;
  final TrackingStatus status;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final color = statusColor(status);
    final stale = status != TrackingStatus.online;
    return Opacity(
      opacity: status == TrackingStatus.disabled ? 0.55 : 1,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            constraints: const BoxConstraints(maxWidth: 132),
            decoration: BoxDecoration(
              color: selected ? AppColors.primary : AppColors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: const [
                BoxShadow(color: Color(0x33000000), blurRadius: 4),
              ],
            ),
            child: Text(
              stale
                  ? '${_shortName(teacher.teacherName)} · '
                        '${teacher.lastUpdate == null ? '?' : clockTime(teacher.lastUpdate!)}'
                  : _shortName(teacher.teacherName),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: selected ? AppColors.white : AppColors.text,
              ),
            ),
          ),
          const SizedBox(height: 3),
          Container(
            padding: const EdgeInsets.all(2.5),
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: ProfileAvatar(
              path: teacher.avatarPath,
              radius: 18,
              icon: Icons.person_rounded,
            ),
          ),
        ],
      ),
    );
  }

  static String _shortName(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length < 2) return name;
    return '${parts[0]} ${parts[1].characters.first}.';
  }
}

class _TeacherCard extends StatelessWidget {
  const _TeacherCard({
    required this.teacher,
    required this.now,
    required this.onCenter,
    required this.onHistory,
    required this.onClose,
  });

  final TeacherLocation teacher;
  final DateTime now;
  final VoidCallback? onCenter;
  final VoidCallback onHistory;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final status = teacher.statusAt(now);
    final point = teacher.point;
    return AppCard(
      padding: const EdgeInsets.all(AppSizes.cardPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              ProfileAvatar(path: teacher.avatarPath, radius: 24),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      teacher.teacherName,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    StatusChip(status: status),
                  ],
                ),
              ),
              IconButton(
                onPressed: onClose,
                icon: const Icon(Icons.close_rounded),
                tooltip: 'Жабу',
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (point != null)
            _info(
              context,
              status == TrackingStatus.online
                  ? 'Координаттар'
                  : 'Соңғы белгілі орны',
              '${coordinatesText(point.latitude, point.longitude)}'
              '${teacher.accuracyMeters == null ? '' : ' (±${teacher.accuracyMeters!.round()} м)'}',
            ),
          _info(
            context,
            'Соңғы жаңарту',
            agoText(teacher.lastUpdate, now: now),
          ),
          if (teacher.startedAt != null)
            _info(
              context,
              teacher.trackingEnabled ? 'Жұмыс күні басталды' : 'Жұмыс күні',
              teacher.trackingEnabled || teacher.endedAt == null
                  ? clockTime(teacher.startedAt!)
                  : '${clockTime(teacher.startedAt!)} – ${clockTime(teacher.endedAt!)}',
            ),
          if (status == TrackingStatus.noConnection)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                'Жұмыс күні ашық, бірақ координат 2 минуттан артық келмеді. '
                'Картада соңғы белгілі орны көрсетілген.',
                style: TextStyle(color: AppColors.warning, fontSize: 12),
              ),
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onCenter,
                  icon: const Icon(Icons.center_focus_strong_outlined),
                  label: const Text('Ортаға'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: onHistory,
                  icon: const Icon(Icons.timeline_rounded),
                  label: const Text('Маршрут'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _info(BuildContext context, String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 130,
          child: Text(label, style: Theme.of(context).textTheme.bodySmall),
        ),
        Expanded(child: Text(value)),
      ],
    ),
  );
}
