import 'package:flutter/material.dart';

/// Brand palette derived from assets/logo.png and the rider app mockups.
class AppColors {
  AppColors._();

  static const Color primaryDark = Color(0xFF4A0000);
  static const Color primary = Color(0xFF7A0C0C);
  static const Color primaryLight = Color(0xFFA31515);

  static const List<Color> primaryGradient = [primary, primaryDark];

  static const Color textPrimary = Color(0xFF1A1A1A);
  static const Color textSecondary = Color(0xFF6B6B6B);
  static const Color textOnPrimary = Color(0xFFFFFFFF);

  static const Color background = Color(0xFFF5F5F5);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFE5E5E5);
  static const Color divider = Color(0xFFEFEFEF);

  static const Color success = Color(0xFF1E8E3E);
  static const Color successBg = Color(0xFFE6F4EA);
  static const Color warning = Color(0xFFE8A800);
  static const Color warningBg = Color(0xFFFDF2DA);
  static const Color error = Color(0xFFD32F2F);
  static const Color errorBg = Color(0xFFFBE9E9);

  static const Color mapRoutePast = Color(0xFF1A1A1A);
  static const Color mapRouteAhead = Color(0xFF7A0C0C);
}
