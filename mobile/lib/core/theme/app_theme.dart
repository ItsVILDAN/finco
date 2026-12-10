import 'package:flutter/material.dart';

class AppTheme {
  static const seed = Color(0xFF00897B);

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: seed, brightness: brightness),
        inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
      );

  static const incomeColor = Color(0xFF2E7D32);
  static const expenseColor = Color(0xFFC62828);
}
