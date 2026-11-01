import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';

IconData iconForSubject(String type) => switch (type) {
  'math' => Icons.calculate_outlined,
  'language' => Icons.menu_book_outlined,
  'world' => Icons.public_outlined,
  'computer' => Icons.computer_outlined,
  'assignment' => Icons.assignment_outlined,
  'meeting' => Icons.groups_outlined,
  'health' => Icons.health_and_safety_outlined,
  'school' => Icons.school_outlined,
  'home' => Icons.home_work_outlined,
  'message' => Icons.chat_bubble_outline,
  'news' => Icons.newspaper_outlined,
  _ => Icons.notifications_none_rounded,
};

Color colorForSubject(String type) => switch (type) {
  'math' => AppColors.purple,
  'language' => AppColors.primary,
  'world' => AppColors.info,
  'computer' => AppColors.warning,
  'meeting' => AppColors.purple,
  'health' => AppColors.success,
  _ => AppColors.primary,
};

/// Пән атауынан белгіше түрін анықтайды.
String iconTypeForSubject(String subject) {
  final value = subject.toLowerCase();
  if (value.contains('алгебр') ||
      value.contains('геометр') ||
      value.contains('мат')) {
    return 'math';
  }
  if (value.contains('тіл') || value.contains('әдебиет')) return 'language';
  if (value.contains('информ') || value.contains('компьютер')) {
    return 'computer';
  }
  return 'world';
}

class SubjectIcon extends StatelessWidget {
  const SubjectIcon({required this.type, super.key});

  final String type;

  @override
  Widget build(BuildContext context) {
    final color = colorForSubject(type);
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(iconForSubject(type), color: color),
    );
  }
}
