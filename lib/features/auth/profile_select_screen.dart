import 'package:flutter/material.dart';

import '../../app/routes.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/utils/error_text.dart';
import '../../models/app_user.dart';
import '../../services/auth_service.dart';
import '../../services/auth_session.dart';
import '../../services/teacher_location_tracker.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/decorative_background.dart';
import '../../shared/widgets/state_views.dart';

/// Бір нөмірде бірнеше профиль болса, кіргеннен кейін осы экран ашылады.
class ProfileSelectArgs {
  const ProfileSelectArgs({
    required this.selectionToken,
    required this.profiles,
  });

  final String selectionToken;
  final List<ProfileOption> profiles;
}

class ProfileSelectScreen extends StatefulWidget {
  const ProfileSelectScreen({required this.args, super.key});

  final ProfileSelectArgs args;

  @override
  State<ProfileSelectScreen> createState() => _ProfileSelectScreenState();
}

class _ProfileSelectScreenState extends State<ProfileSelectScreen> {
  String? _openingId;

  Future<void> _open(ProfileOption profile) async {
    setState(() => _openingId = profile.id);
    try {
      await AuthService().selectProfile(
        selectionToken: widget.args.selectionToken,
        profileId: profile.id,
      );
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(context, AppRoutes.shell, (_) => false);
    } catch (error) {
      if (!mounted) return;
      showMessage(context, errorText(error));
      setState(() => _openingId = null);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: DecorativeBackground(
        child: ListView(
          padding: const EdgeInsets.all(AppSizes.screenPadding),
          children: [
            const AppHeader(title: 'Профильді таңдаңыз'),
            const SizedBox(height: 8),
            Text(
              'Бұл нөмірге бірнеше профиль тіркелген. Құқықтар мен деректер '
              'әр профильде бөлек. Кейін «Жеке кабинет» бөлімінен ауыстыра аласыз.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            ProfileOptionList(
              profiles: widget.args.profiles,
              busyId: _openingId,
              onSelected: _openingId == null ? _open : null,
            ),
          ],
        ),
      ),
    ),
  );
}

/// Профильдер тізімі: кіргенде де, ауыстырғанда да бірдей көрінеді.
class ProfileOptionList extends StatelessWidget {
  const ProfileOptionList({
    required this.profiles,
    required this.onSelected,
    this.currentId,
    this.busyId,
    super.key,
  });

  final List<ProfileOption> profiles;
  final ValueChanged<ProfileOption>? onSelected;
  final String? currentId;
  final String? busyId;

  static IconData iconFor(UserRole role) => switch (role) {
    UserRole.admin => Icons.admin_panel_settings_outlined,
    UserRole.teacher => Icons.co_present_outlined,
    UserRole.student => Icons.school_outlined,
  };

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final profile in profiles) ...[
        AppCard(
          onTap: profile.id == currentId || onSelected == null
              ? null
              : () => onSelected!(profile),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: AppColors.banner,
                foregroundColor: AppColors.primary,
                child: Icon(iconFor(profile.role)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      profile.role.label,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      profile.fullName,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (profile.id == busyId)
                const SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else if (profile.id == currentId)
                const Chip(label: Text('Қазір ашық'))
              else
                const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
        const SizedBox(height: 10),
      ],
    ],
  );
}

/// «Жеке кабинетте»: нөмірде бір ғана профиль болса, ештеңе көрсетпейді.
class SwitchProfileButton extends StatefulWidget {
  const SwitchProfileButton({super.key});

  @override
  State<SwitchProfileButton> createState() => _SwitchProfileButtonState();
}

class _SwitchProfileButtonState extends State<SwitchProfileButton> {
  late final Future<List<ProfileOption>> _profiles = AuthService().profiles();

  Future<void> _choose(List<ProfileOption> profiles, String currentId) async {
    final chosen = await showModalBottomSheet<ProfileOption>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSizes.screenPadding,
            0,
            AppSizes.screenPadding,
            AppSizes.screenPadding,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Профильді ауыстыру',
                style: Theme.of(sheetContext).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              ProfileOptionList(
                profiles: profiles,
                currentId: currentId,
                onSelected: (profile) => Navigator.pop(sheetContext, profile),
              ),
            ],
          ),
        ),
      ),
    );
    if (chosen == null || !mounted) return;
    try {
      // Жаңа профиль басқа рөл: мұғалім жұмыс күні осы жерде жабылады.
      await TeacherLocationTracker.instance.shutdownForSessionChange();
      await AuthService().switchProfile(chosen.id);
      if (!mounted) return;
      // Рөл ауысты: бүкіл интерфейс жаңа құқықтармен қайта құрылады.
      Navigator.pushNamedAndRemoveUntil(context, AppRoutes.shell, (_) => false);
      showMessage(context, '«${chosen.role.label}» профилі ашылды');
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<ProfileOption>>(
    future: _profiles,
    builder: (context, snapshot) {
      final profiles = snapshot.data ?? const <ProfileOption>[];
      final currentId = AuthSession.current?.id;
      if (profiles.length < 2 || currentId == null) {
        return const SizedBox.shrink();
      }
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: OutlinedButton.icon(
          onPressed: () => _choose(profiles, currentId),
          icon: const Icon(Icons.swap_horiz_rounded),
          label: const Text('Профильді ауыстыру'),
        ),
      );
    },
  );
}
