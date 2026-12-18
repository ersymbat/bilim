import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/date_formatter.dart';
import '../../models/assignment.dart';
import 'app_card.dart';
import 'subject_icon.dart';

Color assignmentStatusColor(AssignmentStatus status) => switch (status) {
  AssignmentStatus.newTask || AssignmentStatus.pending => AppColors.info,
  AssignmentStatus.inProgress => AppColors.warning,
  AssignmentStatus.submitted => AppColors.purple,
  AssignmentStatus.completed => AppColors.success,
  AssignmentStatus.overdue => AppColors.error,
};

class AssignmentCard extends StatelessWidget {
  const AssignmentCard({
    required this.assignment,
    required this.onTap,
    this.showStudent = false,
    super.key,
  });

  final Assignment assignment;
  final VoidCallback onTap;
  final bool showStudent;

  @override
  Widget build(BuildContext context) {
    final status = assignment.statusAt(DateTime.now());
    return AppCard(
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SubjectIcon(type: assignment.iconType, subject: assignment.subject),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  assignment.title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 3),
                Text(
                  showStudent && assignment.studentName != null
                      ? '${assignment.subject} · ${assignment.studentName}'
                      : assignment.subject,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 4),
                Text(
                  assignment.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Text(
                  'Мерзімі: ${DateFormatter.date(assignment.dueDate)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 4),
                Text(
                  assignment.grade == null
                      ? status.label
                      : '${status.label} · ${assignment.grade}/100',
                  style: TextStyle(
                    color: assignmentStatusColor(status),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
