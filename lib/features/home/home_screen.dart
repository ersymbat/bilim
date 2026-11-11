import 'package:flutter/material.dart';

import '../../app/routes.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../models/app_user.dart';
import '../../models/school_news.dart';
import '../../repositories/news_repository.dart';
import '../../services/auth_session.dart';
import '../../services/data_events.dart';
import '../../services/teacher_location_tracker.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/profile_avatar.dart';
import 'widgets/dashboard_card.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({this.onOpenProfile, super.key});

  final VoidCallback? onOpenProfile;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ValueListenableBuilder<AppUser?>(
        valueListenable: AuthSession.user,
        builder: (context, user, _) {
          final role = user?.role ?? UserRole.student;
          final tiles = _tilesFor(role);
          return CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSizes.screenPadding,
                  18,
                  AppSizes.screenPadding,
                  12,
                ),
                sliver: SliverToBoxAdapter(
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Сәлеметсіз бе!',
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${user?.fullName ?? ''} · ${role.label}',
                              style: Theme.of(context).textTheme.bodySmall,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Tooltip(
                        message: 'Жеке кабинет',
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: onOpenProfile,
                          child: ProfileAvatar(
                            path: user?.avatarPath,
                            radius: 24,
                            icon: Icons.person_outline_rounded,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSizes.screenPadding,
                ),
                sliver: SliverToBoxAdapter(
                  child: AppCard(
                    color: AppColors.banner,
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(switch (role) {
                            UserRole.admin => 'Мұғалімдерді, оқушыларды және кестені осы жерден басқарыңыз',
                            UserRole.teacher => 'Оқушыларыңыз, тапсырмаларыңыз және олардың жауаптары осында',
                            UserRole.student => 'Сабақ кестесі, тапсырмалар мен бағалар осында. Ата-ана да осы аккаунтпен кіреді',
                          }, style: Theme.of(context).textTheme.titleMedium),
                        ),
                        const SizedBox(width: 8),
                        const Icon(
                          Icons.auto_stories_rounded,
                          color: AppColors.primary,
                          size: 46,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (role == UserRole.teacher)
                const SliverToBoxAdapter(child: _WorkdayBanner()),
              const SliverToBoxAdapter(child: _LatestAnnouncements()),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSizes.screenPadding,
                  20,
                  AppSizes.screenPadding,
                  24,
                ),
                sliver: SliverGrid(
                  delegate: SliverChildBuilderDelegate((context, index) {
                    final tile = tiles[index];
                    return DashboardCard(
                      title: tile.title,
                      icon: tile.icon,
                      color: tile.color,
                      onTap: () => Navigator.pushNamed(
                        context,
                        tile.route,
                        arguments: tile.arguments,
                      ),
                    );
                  }, childCount: tiles.length),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 220,
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 14,
                    mainAxisExtent: 136,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

typedef _Tile = ({
  String title,
  IconData icon,
  Color color,
  String route,
  Object? arguments,
});

_Tile _tile(
  String title,
  IconData icon,
  Color color,
  String route, [
  Object? arguments,
]) => (
  title: title,
  icon: icon,
  color: color,
  route: route,
  arguments: arguments,
);

List<_Tile> _tilesFor(UserRole role) => switch (role) {
  UserRole.student => [
    _tile(
      'Тапсырмалар',
      Icons.assignment_outlined,
      AppColors.warning,
      AppRoutes.tasks,
    ),
    _tile(
      'Пәндер',
      Icons.menu_book_outlined,
      AppColors.info,
      AppRoutes.subjects,
    ),
    _tile(
      'Мұғалімдер',
      Icons.groups_outlined,
      AppColors.primary,
      AppRoutes.teacherDirectory,
    ),
    _tile(
      'Бағалар',
      Icons.bar_chart_rounded,
      AppColors.purple,
      AppRoutes.reports,
    ),
    _tile(
      'Оқу материалдары',
      Icons.library_books_outlined,
      AppColors.info,
      AppRoutes.materials,
    ),
    _tile(
      'Хабарламалар',
      Icons.chat_bubble_outline,
      AppColors.primary,
      AppRoutes.messageHistory,
    ),
    _tile(
      'Сабақтар журналы',
      Icons.event_note_outlined,
      AppColors.success,
      AppRoutes.lessonJournal,
    ),
    _tile(
      'Үйге бару журналы',
      Icons.home_work_outlined,
      AppColors.warning,
      AppRoutes.homeVisits,
    ),
    _tile(
      'Ата-аналар жиналысы',
      Icons.event_outlined,
      AppColors.purple,
      AppRoutes.parentMeetings,
    ),
    _tile(
      'Жаңалықтар',
      Icons.newspaper_outlined,
      AppColors.error,
      AppRoutes.news,
    ),
  ],
  UserRole.teacher => [
    _tile(
      'Геолокация',
      Icons.my_location_rounded,
      AppColors.success,
      AppRoutes.teacherTracking,
    ),
    _tile(
      'Оқушылар',
      Icons.groups_outlined,
      AppColors.primary,
      AppRoutes.teacherStudents,
    ),
    _tile(
      'Тапсырмалар',
      Icons.assignment_outlined,
      AppColors.warning,
      AppRoutes.tasks,
    ),
    _tile(
      'Бағалар',
      Icons.bar_chart_rounded,
      AppColors.purple,
      AppRoutes.reports,
    ),
    _tile(
      'Оқу материалдары',
      Icons.library_books_outlined,
      AppColors.info,
      AppRoutes.materials,
    ),
    _tile(
      'Хабарламалар',
      Icons.chat_bubble_outline,
      AppColors.primary,
      AppRoutes.messageHistory,
    ),
    _tile(
      'Сабақтар журналы',
      Icons.event_note_outlined,
      AppColors.success,
      AppRoutes.lessonJournal,
    ),
    _tile(
      'Үйге бару журналы',
      Icons.home_work_outlined,
      AppColors.warning,
      AppRoutes.homeVisits,
    ),
    _tile(
      'Мекенжайлар картасы',
      Icons.map_outlined,
      AppColors.info,
      AppRoutes.teacherMap,
    ),
    _tile(
      'Жаңалықтар',
      Icons.newspaper_outlined,
      AppColors.error,
      AppRoutes.news,
    ),
  ],
  UserRole.admin => [
    _tile(
      'Оқушылар',
      Icons.school_outlined,
      AppColors.primary,
      AppRoutes.adminDirectory,
      0,
    ),
    _tile(
      'Мұғалімдер',
      Icons.groups_outlined,
      AppColors.info,
      AppRoutes.adminDirectory,
      1,
    ),
    _tile(
      'Сыныптар',
      Icons.class_outlined,
      AppColors.purple,
      AppRoutes.adminDirectory,
      2,
    ),
    _tile(
      'Пәндер',
      Icons.menu_book_outlined,
      AppColors.warning,
      AppRoutes.adminDirectory,
      3,
    ),
    _tile(
      'Тапсырмалар',
      Icons.assignment_outlined,
      AppColors.warning,
      AppRoutes.tasks,
    ),
    _tile(
      'Бағалар',
      Icons.bar_chart_rounded,
      AppColors.purple,
      AppRoutes.reports,
    ),
    _tile(
      'Оқу материалдары',
      Icons.library_books_outlined,
      AppColors.info,
      AppRoutes.materials,
    ),
    _tile(
      'Сабақтар журналы',
      Icons.event_note_outlined,
      AppColors.success,
      AppRoutes.lessonJournal,
    ),
    _tile(
      'Кезең кестелері',
      Icons.event_repeat_outlined,
      AppColors.purple,
      AppRoutes.lessonSeries,
    ),
    _tile(
      'Мұғалімдер геолокациясы',
      Icons.share_location_rounded,
      AppColors.success,
      AppRoutes.teacherLocations,
    ),
    _tile(
      'Үйге бару журналы',
      Icons.home_work_outlined,
      AppColors.primary,
      AppRoutes.homeVisits,
    ),
    _tile(
      'Мекенжайлар картасы',
      Icons.map_outlined,
      AppColors.info,
      AppRoutes.teacherMap,
    ),
    _tile(
      'Ата-аналар жиналысы',
      Icons.event_outlined,
      AppColors.purple,
      AppRoutes.parentMeetings,
    ),
    _tile(
      'Жаңалықтар',
      Icons.newspaper_outlined,
      AppColors.error,
      AppRoutes.news,
    ),
  ],
};

/// Жұмыс күні ашық болса, мұғалім орны жіберіліп жатқанын әрдайым көреді.
class _WorkdayBanner extends StatelessWidget {
  const _WorkdayBanner();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: TeacherLocationTracker.instance,
    builder: (context, _) {
      final tracker = TeacherLocationTracker.instance;
      if (!tracker.workdayOpen) return const SizedBox.shrink();
      final streaming = tracker.isStreaming;
      return Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSizes.screenPadding,
          12,
          AppSizes.screenPadding,
          0,
        ),
        child: AppCard(
          onTap: () => Navigator.pushNamed(context, AppRoutes.teacherTracking),
          color: (streaming ? AppColors.success : AppColors.warning).withValues(
            alpha: 0.12,
          ),
          child: Row(
            children: [
              Icon(
                streaming
                    ? Icons.location_on_rounded
                    : Icons.location_disabled_rounded,
                color: streaming ? AppColors.success : AppColors.warning,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  streaming
                      ? 'Жұмыс күні ашық: орныңыз әкімшіге жіберілуде'
                      : 'Жұмыс күні ашық, бірақ орын жіберілмей тұр',
                ),
              ),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      );
    },
  );
}

/// Соңғы жарияланған хабарландырулар. Бұл қосымша блок: жүктелмесе,
/// басты бет онсыз көрсетіледі, ал толық тізім «Жаңалықтар» бөлімінде.
class _LatestAnnouncements extends StatefulWidget {
  const _LatestAnnouncements();

  @override
  State<_LatestAnnouncements> createState() => _LatestAnnouncementsState();
}

class _LatestAnnouncementsState extends State<_LatestAnnouncements>
    with ReloadOnDataChange {
  late Future<List<SchoolNews>> _news = NewsRepository().latest();

  @override
  void onDataChanged() => setState(() {
    _news = NewsRepository().latest();
  });

  @override
  Widget build(BuildContext context) => FutureBuilder<List<SchoolNews>>(
    future: _news,
    builder: (context, snapshot) {
      final items = snapshot.data ?? const <SchoolNews>[];
      if (items.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSizes.screenPadding,
          16,
          AppSizes.screenPadding,
          0,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Соңғы хабарландырулар',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            for (final item in items) ...[
              AppCard(
                onTap: () => Navigator.pushNamed(context, AppRoutes.news),
                child: Row(
                  children: [
                    const Icon(Icons.campaign_outlined, color: AppColors.error),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            item.body,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
          ],
        ),
      );
    },
  );
}
