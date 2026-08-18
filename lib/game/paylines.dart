import 'package:flutter/material.dart';

import '../core/palette.dart';

/// 20 fixed lines over a 5x3 grid. Each entry lists the row (0 = top) that the
/// line occupies on reels 0..4.
class Paylines {
  Paylines._();

  static const int reels = 5;
  static const int rows = 3;
  static const int count = 20;

  static const List<List<int>> lines = [
    [1, 1, 1, 1, 1],
    [0, 0, 0, 0, 0],
    [2, 2, 2, 2, 2],
    [0, 1, 2, 1, 0],
    [2, 1, 0, 1, 2],
    [0, 0, 1, 2, 2],
    [2, 2, 1, 0, 0],
    [1, 2, 2, 2, 1],
    [1, 0, 0, 0, 1],
    [0, 1, 1, 1, 0],
    [2, 1, 1, 1, 2],
    [1, 2, 1, 0, 1],
    [1, 0, 1, 2, 1],
    [0, 1, 0, 1, 0],
    [2, 1, 2, 1, 2],
    [1, 1, 0, 1, 1],
    [1, 1, 2, 1, 1],
    [0, 2, 0, 2, 0],
    [2, 0, 2, 0, 2],
    [1, 0, 2, 0, 1],
  ];

  static const List<Color> colors = [
    Color(0xFFFFC738),
    Color(0xFF57D7FF),
    Color(0xFF5BE07C),
    Color(0xFFFF5B6E),
    Color(0xFFA46BFF),
    Color(0xFFFF9C3F),
    Color(0xFF6BFFE0),
    Color(0xFFFF7BD5),
    Color(0xFF8FB8FF),
    Color(0xFFFFE066),
    Color(0xFF4FE3C1),
    Color(0xFFFF6B4F),
    Color(0xFFC38FFF),
    Color(0xFF7DFF9C),
    Color(0xFF52B8FF),
    Color(0xFFFFB05B),
    Color(0xFFFF87A8),
    Color(0xFF9BE4FF),
    Color(0xFFD8FF6B),
    Color(0xFFFF5BA8),
  ];

  static Color colorFor(int lineIndex) =>
      colors[lineIndex % colors.length];

  static Color lineTint(int lineIndex) =>
      Color.lerp(colorFor(lineIndex), Palette.frost, 0.15)!;
}
