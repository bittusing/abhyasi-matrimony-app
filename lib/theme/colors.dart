import 'package:flutter/material.dart';

class AppColors {
  // Primary Colors
  // Taken from the AM app icon: wine-magenta, with the icon's deep wine and hot pink around it
  static const Color primary = Color(0xFFA3124A);
  static const Color secondary = Color(0xFF6E0A2C);
  static const Color deep = Color(0xFF5C0112);
  static const Color hotPink = Color(0xFFE8136F);
  static const Color soft = Color(0xFFFBE7F0);
  static const Color accent = Color(0xFFD19A1C);

  // Gradient
  static const List<Color> gradientColors = [
    Color(0xFFE8136F),
    Color(0xFFA3124A),
    Color(0xFF6E0A2C),
  ];

  // Status Colors
  static const Color success = Color(0xFF10B981);
  static const Color error = Color(0xFFA3124A); // brand wine, no plain red anywhere
  static const Color warning = Color(0xFFF59E0B);
  static const Color info = Color(0xFF3B82F6);

  // Light Theme Colors
  static const Color lightBackground = Color(0xFFFFFFFF);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightBorder = Color(0xFFE2E8F0);
  static const Color lightText = Color(0xFF0F172A);
  static const Color lightTextSecondary = Color(0xFF64748B);

  // Dark Theme Colors
  static const Color darkBackground = Color(0xFF0F172A);
  static const Color darkSurface = Color(0xFF1E293B);
  static const Color darkCard = Color(0xFF1E293B);
  static const Color darkBorder = Color(0xFF334155);
  static const Color darkText = Color(0xFFF8FAFC);
  static const Color darkTextSecondary = Color(0xFF94A3B8);
}
