import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';

class DecorativeBackground extends StatelessWidget {
  const DecorativeBackground({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned(
          right: -65,
          top: -70,
          child: Container(
            width: 190,
            height: 190,
            decoration: const BoxDecoration(
              color: AppColors.banner,
              shape: BoxShape.circle,
            ),
          ),
        ),
        Positioned(
          left: 10,
          bottom: 8,
          child: Icon(
            Icons.spa_outlined,
            size: 72,
            color: AppColors.primary.withValues(alpha: 0.12),
          ),
        ),
        child,
      ],
    );
  }
}
