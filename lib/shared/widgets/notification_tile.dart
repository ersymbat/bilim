import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/date_formatter.dart';
import '../../models/notification_item.dart';
import 'app_card.dart';
import 'subject_icon.dart';

class NotificationTile extends StatelessWidget {
  const NotificationTile({required this.item, required this.onTap, super.key});

  final NotificationItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      color: item.isRead ? AppColors.white : const Color(0xFFFFFCF6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SubjectIcon(type: item.type),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(item.body),
                const SizedBox(height: 6),
                Text(
                  '${DateFormatter.date(item.timestamp)}, ${item.timestamp.hour.toString().padLeft(2, '0')}:${item.timestamp.minute.toString().padLeft(2, '0')}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          if (!item.isRead)
            const Padding(
              padding: EdgeInsets.only(top: 5),
              child: Icon(Icons.circle, size: 9, color: AppColors.primary),
            ),
        ],
      ),
    );
  }
}
