import 'package:flutter/material.dart';

import '../../core/constants/app_sizes.dart';
import '../../core/utils/error_text.dart';
import '../../repositories/notification_repository.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/notification_tile.dart';
import '../../shared/widgets/state_views.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({
    required this.repository,
    this.showBack = true,
    super.key,
  });

  final NotificationRepository repository;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: AnimatedBuilder(
        animation: repository,
        builder: (context, _) => Padding(
          padding: const EdgeInsets.all(AppSizes.screenPadding),
          child: Column(
            children: [
              AppHeader(title: 'Хабарландырулар', showBack: showBack),
              const SizedBox(height: 12),
              Expanded(
                child: repository.items.isEmpty && repository.loadError != null
                    ? ErrorView(
                        error: repository.loadError,
                        onRetry: repository.load,
                      )
                    : repository.items.isEmpty
                    ? const EmptyView(
                        icon: Icons.notifications_none_rounded,
                        message: 'Хабарландырулар әзірге жоқ',
                      )
                    : ListView.separated(
                        itemCount: repository.items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final item = repository.items[index];
                          return NotificationTile(
                            item: item,
                            onTap: () async {
                              try {
                                await repository.markRead(item.id);
                              } catch (error) {
                                if (context.mounted) {
                                  showMessage(context, errorText(error));
                                }
                              }
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
