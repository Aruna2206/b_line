// lib/core/colors.dart
import 'package:flutter/material.dart';

class AppColors {
  // Role-specific Colors
    static const Color adminPrimary = Color(0xFF7B1FA2); // Violet/Purple
  static const Color adminDark = Color(0xFF4A148C);
  static const Color adminLight = Color(0xFFE1BEE7);
  
  // Keep other colors same...
  static const Color marketingPrimary = Color(0xFF1976D2); // Blue
  static const Color marketingDark = Color(0xFF0D47A1);
  static const Color marketingLight = Color(0xFFBBDEFB);
  
  static const Color collectionPrimary = Color(0xFF388E3C); // Green
  static const Color collectionDark = Color(0xFF1B5E20);
  static const Color collectionLight = Color(0xFFC8E6C9);
  
  static const Color fboPrimary = Color(0xFFF57C00); // Orange
  static const Color fboDark = Color(0xFFE65100);
  static const Color fboLight = Color(0xFFFFE0B2);
  

  // Common Colors
  static const Color background = Color(0xFFF8F9FA);
  static const Color cardBackground = Color(0xFFFFFFFF);
  static const Color textPrimary = Color(0xFF212121);
  static const Color textSecondary = Color(0xFF757575);
  static const Color textLight = Color(0xFF9E9E9E);
  static const Color borderColor = Color(0xFFE0E0E0);
  
  // Get role colors
  static Map<String, Color> getRoleColors(String role) {
    switch (role) {
      case 'admin':
        return {
          'primary': adminPrimary,
          'dark': adminDark,
          'light': adminLight,
        };
      case 'enrollment_team':
        return {
          'primary': marketingPrimary,
          'dark': marketingDark,
          'light': marketingLight,
        };
      case 'collection_team':
        return {
          'primary': collectionPrimary,
          'dark': collectionDark,
          'light': collectionLight,
        };
      case 'fbo':
        return {
          'primary': fboPrimary,
          'dark': fboDark,
          'light': fboLight,
        };
      default:
        return {
          'primary': collectionPrimary,
          'dark': collectionDark,
          'light': collectionLight,
        };
    }
  }
}



