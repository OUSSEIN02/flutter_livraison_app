import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

class DotIndicator extends StatelessWidget {
  final bool active;

  const DotIndicator({
    super.key,
    required this.active,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      margin: const EdgeInsets.symmetric(horizontal: 5),
      width: active ? 22 : 8,
      height: 8,
      decoration: BoxDecoration(
        color: active
            ? AppColors.orange
            : AppColors.orange.withOpacity(.25),
        borderRadius: BorderRadius.circular(50),
      ),
    );
  }
}