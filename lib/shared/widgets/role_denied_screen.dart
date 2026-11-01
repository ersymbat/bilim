import 'package:flutter/material.dart';

import '../../app/routes.dart';
import '../../core/constants/app_sizes.dart';
import '../../services/auth_session.dart';

class RoleDeniedScreen extends StatelessWidget {
  const RoleDeniedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final signedIn = AuthSession.current != null;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSizes.screenPadding),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock_outline, size: 48),
                const SizedBox(height: 12),
                Text(
                  signedIn
                      ? 'Бұл бөлімге кіруге рұқсат жоқ'
                      : 'Алдымен жүйеге кіріңіз',
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => Navigator.pushNamedAndRemoveUntil(
                    context,
                    signedIn ? AppRoutes.shell : AppRoutes.login,
                    (_) => false,
                  ),
                  child: Text(signedIn ? 'Жеке кабинетке қайту' : 'Кіру'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
