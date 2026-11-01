import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/routes.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../models/teacher.dart';
import '../../repositories/teacher_repository.dart';
import '../../services/auth_session.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/profile_avatar.dart';
import '../../shared/widgets/state_views.dart';
import 'message_history_screen.dart';

class TeacherContactScreen extends StatefulWidget {
  const TeacherContactScreen({required this.teacherId, super.key});
  final String teacherId;
  @override
  State<TeacherContactScreen> createState() => _TeacherContactScreenState();
}

class _TeacherContactScreenState extends State<TeacherContactScreen> {
  late Future<Teacher?> _teacher = _load();

  /// Оқушы тек өзіне тағайындалған мұғалімнің байланысын ашады.
  Future<Teacher?> _load() async {
    final studentId = AuthSession.current?.studentId;
    if (studentId == null) return null;
    final teachers = await TeacherRepository().getForStudent(studentId);
    for (final teacher in teachers) {
      if (teacher.id == widget.teacherId) return teacher;
    }
    return null;
  }

  Future<void> _launch(Uri uri, String failure) async {
    var opened = false;
    try {
      opened = await launchUrl(uri);
    } catch (_) {
      opened = false;
    }
    if (!opened && mounted) showMessage(context, failure);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: FutureBuilder<Teacher?>(
        future: _teacher,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ErrorView(
              error: snapshot.error,
              onRetry: () => setState(() {
                _teacher = _load();
              }),
            );
          }
          if (snapshot.connectionState != ConnectionState.done) {
            return const LoadingView();
          }
          final teacher = snapshot.data;
          if (teacher == null) {
            return const EmptyView(
              icon: Icons.lock_outline,
              message: 'Мұғалім табылмады немесе сізге тағайындалмаған',
            );
          }
          final phone = teacher.contactPhone;
          final email = teacher.email;
          return ListView(
            padding: const EdgeInsets.all(AppSizes.screenPadding),
            children: [
              const AppHeader(title: 'Мұғаліммен байланыс'),
              const SizedBox(height: 16),
              AppCard(
                child: Row(
                  children: [
                    ProfileAvatar(
                      path: teacher.avatarPath,
                      radius: 30,
                      icon: Icons.co_present_outlined,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            teacher.fullName,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(teacher.position),
                          Text(
                            teacher.subject,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              AppCard(
                child: Column(
                  children: [
                    _row(
                      Icons.chat_bubble_outline,
                      'Хабарлама жазу',
                      null,
                      () => Navigator.pushNamed(
                        context,
                        AppRoutes.messageCompose,
                        arguments: MessageTarget(teacherId: teacher.id),
                      ),
                    ),
                    if (phone != null) ...[
                      const Divider(height: 1),
                      _row(
                        Icons.call_outlined,
                        'Қоңырау шалу',
                        phone,
                        () => _launch(
                          Uri(scheme: 'tel', path: '+$phone'),
                          'Қоңырау шалу мүмкін болмады.',
                        ),
                      ),
                    ],
                    if (email != null) ...[
                      const Divider(height: 1),
                      _row(
                        Icons.email_outlined,
                        'Электрондық пошта',
                        email,
                        () => _launch(
                          Uri(scheme: 'mailto', path: email),
                          'Пошта қолданбасы ашылмады.',
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Жұмыс уақыты',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(teacher.workingHours),
                    const SizedBox(height: 12),
                    Text(
                      'Кеңес беру уақыты',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(teacher.consultationHours),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    ),
  );

  Widget _row(
    IconData icon,
    String title,
    String? subtitle,
    VoidCallback action,
  ) => ListTile(
    leading: Icon(icon, color: AppColors.primary),
    title: Text(title),
    subtitle: subtitle == null ? null : Text(subtitle),
    trailing: const Icon(Icons.chevron_right),
    onTap: action,
  );
}
