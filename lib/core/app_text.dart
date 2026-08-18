import 'package:flutter/material.dart';

import 'palette.dart';

/// Shared typography. `display` is the chunky poster font used for numbers and
/// titles, `body` is the readable UI font.
class AppText {
  AppText._();

  static const String display = 'Baloo';
  static const String body = 'Nunito';

  static TextStyle title(double size, {Color color = Palette.frost}) => TextStyle(
    fontFamily: display,
    fontWeight: FontWeight.w800,
    fontSize: size,
    height: 1.05,
    letterSpacing: 0.4,
    color: color,
  );

  static TextStyle number(double size, {Color color = Palette.goldLight}) => TextStyle(
    fontFamily: display,
    fontWeight: FontWeight.w800,
    fontSize: size,
    height: 1.0,
    letterSpacing: 0.2,
    color: color,
  );

  static TextStyle label(
    double size, {
    Color color = Palette.textPrimary,
    FontWeight weight = FontWeight.w700,
    double spacing = 0.6,
  }) => TextStyle(
    fontFamily: body,
    fontWeight: weight,
    fontSize: size,
    height: 1.15,
    letterSpacing: spacing,
    color: color,
  );

  static TextStyle copy(double size, {Color color = Palette.textMuted}) => TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w400,
    fontSize: size,
    height: 1.4,
    color: color,
  );

  static List<Shadow> glow(Color color, {double blur = 12, double opacity = 0.85}) => [
    Shadow(color: color.withValues(alpha: opacity), blurRadius: blur),
  ];

  static const List<Shadow> hardShadow = [
    Shadow(color: Color(0xCC000818), offset: Offset(0, 2), blurRadius: 4),
  ];
}
