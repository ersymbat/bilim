import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../features/admin/admin_profile_screen.dart';
import '../features/home/home_screen.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/schedule/schedule_screen.dart';
import '../features/student/student_profile_screen.dart';
import '../features/teacher/teacher_profile_screen.dart';
import '../models/app_user.dart';
import '../repositories/notification_repository.dart';
import '../services/auth_service.dart';
import '../services/auth_session.dart';
import '../services/data_events.dart';
import '../services/offline_cache.dart';
import '../services/teacher_location_tracker.dart';
import '../shared/widgets/bottom_navigation.dart';
import '../shared/widgets/state_views.dart';
import 'routes.dart';

class MainShell extends StatefulWidget {
  const MainShell({this.initialIndex = 0, super.key});
  final int initialIndex;
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell>
    with ReloadOnDataChange, WidgetsBindingObserver {
  /// Сервер хабарландыруларды өзі жібермейді, сондықтан қолданба сұрап тұрады.
  static const _notificationsRefresh = Duration(seconds: 60);

  Timer? _refreshTimer;
  late int _selectedIndex = widget.initialIndex;
  late final _notifications = NotificationRepository(
    cache: context.read<OfflineCache>(),
  );
  late final Future<void> _loaded = _notifications.load();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshTimer = Timer.periodic(
      _notificationsRefresh,
      (_) => _notifications.load(),
    );
    _resumeWorkday();
  }

  /// Жұмыс күні серверде ашық болса, қолданба қайта ашылғанда жіберу жалғасады.
  /// Рұқсат қайта сұралмайды: мұғалім жұмыс күнін бастағанда келісім берген.
  void _resumeWorkday() {
    if (AuthSession.current?.role == UserRole.teacher) {
      TeacherLocationTracker.instance.resumeIfOpen();
    }
  }

  /// Басқа пайдаланушының өзгерістері қолданбаға оралғанда көрінеді.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      DataEvents.changed();
      _resumeWorkday();
    }
  }

  @override
  void onDataChanged() => _notifications.load();

  @override
  void dispose() {
    _refreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _notifications.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(onOpenProfile: () => setState(() => _selectedIndex = 3)),
      const ScheduleScreen(showBack: false),
      NotificationsScreen(repository: _notifications, showBack: false),
      switch (AuthSession.current?.role) {
        UserRole.admin => const AdminProfileScreen(showBack: false),
        UserRole.teacher => const TeacherProfileScreen(showBack: false),
        _ => const StudentProfileScreen(showBack: false),
      },
    ];
    return FutureBuilder<void>(
      future: _loaded,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(body: ErrorView(error: snapshot.error));
        }
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(body: LoadingView());
        }
        return Scaffold(
          body: IndexedStack(index: _selectedIndex, children: pages),
          bottomNavigationBar: AnimatedBuilder(
            animation: _notifications,
            builder: (context, _) => AppBottomNavigation(
              selectedIndex: _selectedIndex,
              unreadCount: _notifications.unreadCount,
              onSelected: (index) {
                setState(() => _selectedIndex = index);
                _notifications.load();
              },
            ),
          ),
        );
      },
    );
  }
}

Future<void> signOut(BuildContext context) async {
  // Шыққаннан кейін бұл телефон мұғалімнің атынан орын жібермеуі керек.
  await TeacherLocationTracker.instance.shutdownForSessionChange();
  await AuthService().logout();
  if (context.mounted) {
    Navigator.pushNamedAndRemoveUntil(context, AppRoutes.login, (_) => false);
  }
}
