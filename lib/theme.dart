import 'package:flutter/material.dart';

// order matches server colors: red, green, yellow, blue
const kLudoColors = <Color>[
  Color(0xFFE53935),
  Color(0xFF43A047),
  Color(0xFFFDD835),
  Color(0xFF1E88E5),
];
const kBgTop = Color(0xFF1A1033);
const kBgBottom = Color(0xFF2B1B5E);

Color shade(Color c, double amount) {
  final h = HSLColor.fromColor(c);
  return h.withLightness((h.lightness + amount).clamp(0.0, 1.0)).toColor();
}

const BoxDecoration kBgDecoration = BoxDecoration(
  gradient: LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [kBgTop, kBgBottom],
  ),
);

ThemeData buildTheme() => ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorSchemeSeed: const Color(0xFF7C4DFF),
      scaffoldBackgroundColor: kBgTop,
    );
