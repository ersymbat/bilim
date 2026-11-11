import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/constants/app_colors.dart';
import '../../models/teacher_location.dart';

final _time = DateFormat('HH:mm');
final _timeSeconds = DateFormat('HH:mm:ss');
final _dateTime = DateFormat('dd.MM.yyyy HH:mm');

String clockTime(DateTime value) => _time.format(value);

/// «12 сек бұрын», «5 мин бұрын», ескі болса нақты уақыт.
String agoText(DateTime? value, {DateTime? now}) {
  if (value == null) return 'жаңарту болмаған';
  final difference = (now ?? DateTime.now()).difference(value);
  if (difference.inSeconds < 60) {
    return '${difference.inSeconds.clamp(0, 59)} сек бұрын '
        '(${_timeSeconds.format(value)})';
  }
  if (difference.inMinutes < 60) {
    return '${difference.inMinutes} мин бұрын (${_time.format(value)})';
  }
  final today = DateUtils.isSameDay(value, now ?? DateTime.now());
  return today ? 'бүгін ${_time.format(value)}' : _dateTime.format(value);
}

Color statusColor(TrackingStatus status) => switch (status) {
  TrackingStatus.online => AppColors.success,
  TrackingStatus.noConnection => AppColors.warning,
  TrackingStatus.disabled => AppColors.secondaryText,
};

String coordinatesText(double latitude, double longitude) =>
    '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}';

class StatusChip extends StatelessWidget {
  const StatusChip({required this.status, super.key});

  final TrackingStatus status;

  @override
  Widget build(BuildContext context) {
    final color = statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.circle, size: 9, color: color),
          const SizedBox(width: 6),
          Text(
            status.label,
            style: TextStyle(color: color, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
