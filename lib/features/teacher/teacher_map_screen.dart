import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../models/app_user.dart';
import '../../models/home_visit.dart';
import '../../repositories/home_visit_repository.dart';
import '../../services/auth_session.dart';
import '../../services/home_visit_tools.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/state_views.dart';

class TeacherMapScreen extends StatefulWidget {
  const TeacherMapScreen({super.key});
  @override
  State<TeacherMapScreen> createState() => _TeacherMapScreenState();
}

class _TeacherMapScreenState extends State<TeacherMapScreen> {
  final _repository = HomeVisitRepository();
  final _tools = HomeVisitTools();
  late Future<List<HomeVisit>> _visits = _load();

  Future<List<HomeVisit>> _load() async {
    final user = AuthSession.current;
    final visits = await _repository.getVisits(
      teacherId: user?.role == UserRole.teacher ? user?.teacherId : null,
    );
    final points = <String, HomeVisit>{};
    for (final visit in visits) {
      final previous = points[visit.teacherId];
      if (previous == null ||
          visit.scheduledDate.isAfter(previous.scheduledDate)) {
        points[visit.teacherId] = visit;
      }
    }
    return points.values.toList()
      ..sort((a, b) => a.teacherName.compareTo(b.teacherName));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSizes.screenPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AppHeader(title: 'Мекенжайлар картасы'),
            const SizedBox(height: 8),
            const Text(
              'Карта 2GIS қолданбасында немесе веб-картада ашылады. Картаны ашу барғанын растамайды.',
              style: TextStyle(color: AppColors.secondaryText),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: FutureBuilder<List<HomeVisit>>(
                future: _visits,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return ErrorView(
                      error: snapshot.error,
                      onRetry: () => setState(() {
                        _visits = _load();
                      }),
                    );
                  }
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final visits = snapshot.data ?? const <HomeVisit>[];
                  if (visits.isEmpty) {
                    return const EmptyView(
                      icon: Icons.map_outlined,
                      message: 'Үйге бару мекенжайлары жоқ',
                    );
                  }
                  return ListView.separated(
                    itemCount: visits.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, index) => _Card(
                      visit: visits[index],
                      onOpen: () => _open(visits[index]),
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

  Future<void> _open(HomeVisit visit) async {
    final opened = await _tools.open2Gis(visit);
    if (!opened && mounted) {
      showMessage(context, '2GIS ашылмады. Интернет байланысын тексеріңіз.');
    }
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.visit, required this.onOpen});
  final HomeVisit visit;
  final VoidCallback onOpen;
  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.person_pin_circle_outlined,
              color: AppColors.primary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                visit.teacherName,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(visit.address),
        const SizedBox(height: 4),
        Text(
          'Оқушы: ${visit.studentName} · ${visit.status.label}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: OutlinedButton.icon(
            onPressed: onOpen,
            icon: const Icon(Icons.directions),
            label: const Text('Маршрут'),
          ),
        ),
      ],
    ),
  );
}
