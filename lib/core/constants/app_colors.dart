import 'package:flutter/material.dart';

/// Application color constants
class AppColors {
  AppColors._(); // Private constructor to prevent instantiation

  // Primary colors
  static const Color primary = Color(0xFF030211);
  static const Color secondary = Color(0xFFDDDDDD);

  // Background colors
  static const Color background = Colors.white;
  static const Color cardBackground = Colors.white;
  static const Color lightGrey = Color.fromARGB(255, 226, 226, 226);
  static const Color darkGrey = Color.fromARGB(255, 203, 203, 203);
  static const Color mediumGrey = Color.fromARGB(255, 119, 119, 119);

  // Text colors
  static const Color textPrimary = Color(0xFF030211);
  static const Color textSecondary = Colors.grey;
  static const Color textOnPrimary = Colors.white;
  static const Color textOnSecondary = Color(0xFF030211);

  // Status colors
  static const Color success = Colors.green;
  static const Color error = Colors.red;
  static const Color warning = Colors.orange;
  static const Color info = Colors.blue;

  // Media type colors
  static const Color musicBackground = Color(0xFFE8F5E8);
  static const Color musicForeground = Color(0xFF2E7D32);

  static const Color movieBackground = Color(0xFFE3F2FD);
  static const Color movieForeground = Color(0xFF1976D2);

  static const Color dialogueBackground = Color(0xFFFFF3E0);
  static const Color dialogueForeground = Color(0xFFFF5722);

  // Shadow colors
  static Color shadowLight = Colors.black.withOpacity(0.01);
  static Color shadowMedium = Colors.black.withOpacity(0.05);
  static Color shadowDark = Colors.black.withOpacity(0.1);

  // Chewie Progress Colors
  static Color playedColor = Color.fromARGB(255, 186, 5, 5);
  static Color handleColor = Color.fromARGB(255, 186, 5, 5);
  static Color backgroundColor = Color.fromARGB(90, 202, 202, 202);
  static Color bufferedColor = Color.fromARGB(255, 230, 230, 230);
}
