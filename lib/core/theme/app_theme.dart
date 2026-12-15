import 'package:flutter/material.dart';

class AppTheme {
  static const Color navy = Color(0xFF173B70);
  static const Color blue = Color(0xFF2563EB);
  static const Color background = Color(0xFFF5F8FC);

  static ThemeData get light => ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: background,
        colorScheme: ColorScheme.fromSeed(seedColor: blue),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: navy,
          elevation: 0,
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: Color(0xFFE3EAF3)),
          ),
        ),
      );
}
