import 'package:flutter/material.dart';

class AppColors {
  // Web exact HSL converted to Hex
  static const Color primary = Color(0xFF10B77F); // --primary: 160 84% 39%
  static const Color secondary = Color(0xFF0DB3E6); // --secondary: 196 89% 48%
  static const Color accent = Color(0xFFFDCC21); // --accent: 45 93% 56%
  
  static const Color background = Colors.white;
  static const Color surface = Color(0xFFF9FAFB); // Very light grey for cards
  
  static const Color destructive = Color(0xFFEF4444); // --destructive: 0 84.2% 60.2%
  static const Color danger = destructive;
  static const Color success = Color(0xFF16A34A);
  static const Color warning = Color(0xFFF59E0B);
  
  static const Color border = Color(0xFFE5E7EB); // --border: 0 0% 90%
  
  static const Color textMain = Color(0xFF111827); // --foreground: 0 0% 13%
  static const Color textMuted = Color(0xFF6B7280); // --muted-foreground: 0 0% 40%
}
