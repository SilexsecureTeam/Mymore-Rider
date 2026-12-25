import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

class SuccessCheckIcon extends StatelessWidget {
  const SuccessCheckIcon({super.key, this.size = 72});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.successBg,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.success, width: 2),
      ),
      child: Icon(Icons.check, color: AppColors.success, size: size * 0.5),
    );
  }
}
