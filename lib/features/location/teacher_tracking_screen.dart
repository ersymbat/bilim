import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/utils/error_text.dart';
import '../../models/teacher_location.dart';
import '../../services/teacher_location_tracker.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/map_layers.dart';
import '../../shared/widgets/state_views.dart';
import 'location_format.dart';

/// Мұғалімнің «Геолокация» экраны. Жұмыс күні ашық тұрғанда ғана орын
/// жіберіледі, және оны тек әкімші көреді.
class TeacherTrackingScreen extends StatefulWidget {
  const TeacherTrackingScreen({super.key});

  @override
  State<TeacherTrackingScreen> createState() => _TeacherTrackingScreenState();
}

class _TeacherTrackingScreenState extends State<TeacherTrackingScreen> {
  final _tracker = TeacherLocationTracker.instance;
  late Future<void> _loaded = _tracker.refresh();

  Future<void> _start() async {
    final agreed = await confirmAction(
      context,
      message:
          'Жұмыс күнін бастасаңыз, телефонның орны мектеп әкімшісіне '
          'көрінеді: картада және күн бойғы маршрутта. Оқушылар мен басқа '
          'мұғалімдер көрмейді.\n\n'
          'Жіберу тек жұмыс күні ашық кезде жүреді. Android-та бұл туралы '
          'тұрақты хабарлама тұрады. Кез келген уақытта «Жұмыс күнін '
          'аяқтау» батырмасымен тоқтатасыз.\n\n'
          'Маршрут тарихы 30 күн сақталып, кейін өшіріледі.',
      confirmLabel: 'Келісемін, бастау',
    );
    if (!agreed || !mounted) return;
    await _run(_tracker.startWorkday);
  }

  Future<void> _stop() async {
    final confirmed = await confirmAction(
      context,
      message: 'Жұмыс күні аяқталсын ба? Орныңызды жіберу тоқтайды.',
      confirmLabel: 'Аяқтау',
    );
    if (confirmed) await _run(_tracker.stopWorkday);
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: FutureBuilder<void>(
        future: _loaded,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ErrorView(
              error: snapshot.error,
              onRetry: () => setState(() => _loaded = _tracker.refresh()),
            );
          }
          if (snapshot.connectionState != ConnectionState.done) {
            return const LoadingView();
          }
          return ListenableBuilder(
            listenable: _tracker,
            builder: (context, _) => _content(context),
          );
        },
      ),
    ),
  );

  Widget _content(BuildContext context) {
    final state = _tracker.serverState;
    final open = _tracker.workdayOpen;
    final streaming = _tracker.isStreaming;
    final issue = _tracker.issue;
    final status = state?.statusAt(DateTime.now()) ?? TrackingStatus.disabled;
    return ListView(
      padding: const EdgeInsets.all(AppSizes.screenPadding),
      children: [
        const AppHeader(title: 'Геолокация'),
        const SizedBox(height: 12),
        AppCard(
          color: open && streaming ? AppColors.banner : AppColors.white,
          child: Row(
            children: [
              _Beacon(active: open && streaming),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      open ? 'Жұмыс күні ашық' : 'Жұмыс күні жабық',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      !open
                          ? 'Орныңыз ешкімге жіберілмейді.'
                          : streaming
                          ? 'Орныңыз әкімшіге жіберілуде.'
                          : 'Бұл құрылғы қазір координат жібермейді.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (open) ...[
                      const SizedBox(height: 8),
                      StatusChip(status: status),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        if (issue != null) ...[
          const SizedBox(height: 12),
          _IssueCard(issue: issue, tracker: _tracker),
        ],
        if (open) ...[
          const SizedBox(height: 12),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _line(
                  context,
                  'Соңғы жіберу',
                  agoText(_tracker.lastSentAt ?? state?.receivedAt),
                ),
                if (state?.startedAt != null)
                  _line(
                    context,
                    'Жұмыс күні басталды',
                    clockTime(state!.startedAt!),
                  ),
                if (_tracker.queued > 0)
                  _line(context, 'Жіберуді күтуде', '${_tracker.queued} нүкте'),
              ],
            ),
          ),
        ],
        if (state?.point != null) ...[
          const SizedBox(height: 12),
          _OwnPositionMap(location: state!),
        ],
        const SizedBox(height: 20),
        if (!open)
          FilledButton.icon(
            onPressed: _tracker.busy ? null : _start,
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('Жұмыс күнін бастау'),
          )
        else ...[
          if (!streaming)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: FilledButton.icon(
                onPressed: _tracker.busy
                    ? null
                    : () => _run(_tracker.startWorkday),
                icon: const Icon(Icons.my_location_rounded),
                label: const Text('Жіберуді жалғастыру'),
              ),
            ),
          OutlinedButton.icon(
            onPressed: _tracker.busy ? null : _stop,
            style: OutlinedButton.styleFrom(foregroundColor: AppColors.error),
            icon: const Icon(Icons.stop_circle_outlined),
            label: const Text('Жұмыс күнін аяқтау'),
          ),
        ],
        if (_tracker.busy) ...[
          const SizedBox(height: 12),
          const LinearProgressIndicator(),
        ],
        const SizedBox(height: 16),
        Text(
          'Орныңызды тек мектеп әкімшісі көреді. Телефон жүйесі қолданбаны '
          'толық жапса немесе батареяны үнемдеу режимі фондағы жұмысты '
          'тоқтатса, жіберу үзіледі: әкімші мұны «Байланыс жоқ» деп көреді.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _line(BuildContext context, String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(label, style: Theme.of(context).textTheme.bodySmall),
        ),
        const SizedBox(width: 12),
        Flexible(child: Text(value, textAlign: TextAlign.end)),
      ],
    ),
  );
}

class _Beacon extends StatelessWidget {
  const _Beacon({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: 26,
    backgroundColor: (active ? AppColors.success : AppColors.secondaryText)
        .withValues(alpha: 0.15),
    child: Icon(
      active ? Icons.location_on_rounded : Icons.location_off_outlined,
      color: active ? AppColors.success : AppColors.secondaryText,
      size: 30,
    ),
  );
}

class _IssueCard extends StatelessWidget {
  const _IssueCard({required this.issue, required this.tracker});

  final TrackerIssue issue;
  final TeacherLocationTracker tracker;

  @override
  Widget build(BuildContext context) => AppCard(
    color: AppColors.error.withValues(alpha: 0.08),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              issue == TrackerIssue.offline
                  ? Icons.wifi_off_rounded
                  : Icons.warning_amber_rounded,
              color: AppColors.error,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(issue.message)),
          ],
        ),
        if (issue == TrackerIssue.serviceDisabled)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: tracker.openLocationSettings,
              child: const Text('Геолокацияны қосу'),
            ),
          ),
        if (issue == TrackerIssue.permissionDeniedForever)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: tracker.openAppSettings,
              child: const Text('Баптауларды ашу'),
            ),
          ),
      ],
    ),
  );
}

/// Мұғалім тек өз нүктесін көреді.
class _OwnPositionMap extends StatelessWidget {
  const _OwnPositionMap({required this.location});

  final TeacherLocation location;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(AppSizes.cardRadius),
    child: SizedBox(
      height: 200,
      child: FlutterMap(
        key: ValueKey(location.point),
        options: MapOptions(
          initialCenter: location.point!,
          initialZoom: 15,
          interactionOptions: const InteractionOptions(
            flags: InteractiveFlag.pinchZoom | InteractiveFlag.drag,
          ),
        ),
        children: [
          MapBase.tiles(),
          MarkerLayer(
            markers: [
              Marker(
                point: location.point!,
                width: 40,
                height: 40,
                child: const Icon(
                  Icons.person_pin_circle_rounded,
                  color: AppColors.primary,
                  size: 40,
                ),
              ),
            ],
          ),
          MapBase.attribution(),
        ],
      ),
    ),
  );
}
