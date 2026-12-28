import 'package:flutter/material.dart';

class AppColors {
  static const navy = Color(0xFF14243A);
  static const navyLight = Color(0xFF203650);
  static const blue = Color(0xFF365777);
  static const chocolate = Color(0xFF493225);
  static const bronze = Color(0xFFAD8258);
  static const champagne = Color(0xFFE4D2B9);
  static const ivory = Color(0xFFF3EEE7);
  static const muted = Color(0xFF9BA9B8);
  static const mutedLight = Color(0xFF667487);
  static const success = Color(0xFF78A895);
}

class AppTheme {
  static ThemeData get dark => ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: AppColors.navy,
        colorScheme: const ColorScheme.dark(
          primary: AppColors.champagne,
          secondary: AppColors.bronze,
          surface: AppColors.navyLight,
          error: Color(0xFFE58B83),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: AppColors.navy,
          foregroundColor: AppColors.champagne,
          elevation: 0,
          centerTitle: false,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: AppColors.navyLight,
          hintStyle: const TextStyle(color: AppColors.muted),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: BorderSide.none,
          ),
        ),
        cardTheme: CardThemeData(
          color: AppColors.navyLight,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        ),
      );

  static ThemeData get light => ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        scaffoldBackgroundColor: AppColors.ivory,
        colorScheme: const ColorScheme.light(
          primary: AppColors.navy,
          secondary: AppColors.bronze,
          surface: Colors.white,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: AppColors.ivory,
          foregroundColor: AppColors.navy,
          elevation: 0,
        ),
        textTheme: ThemeData.light().textTheme.apply(
          bodyColor: AppColors.navy,
          displayColor: AppColors.navy,
        ),
        iconTheme: const IconThemeData(color: AppColors.navy),
        hintColor: AppColors.mutedLight,
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          hintStyle: const TextStyle(color: AppColors.mutedLight),
          labelStyle: const TextStyle(color: AppColors.mutedLight),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: BorderSide.none,
          ),
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        ),
      );
}
