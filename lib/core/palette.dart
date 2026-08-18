import 'package:flutter/material.dart';

/// Frozen-Olympus palette: deep glacial blues, ice cyan and temple gold.
class Palette {
  Palette._();

  static const abyss = Color(0xFF040B1C);
  static const midnight = Color(0xFF091734);
  static const deepBlue = Color(0xFF0E2450);
  static const royal = Color(0xFF163A6E);
  static const frame = Color(0xFF12305F);
  static const panel = Color(0xFF0B1D40);
  static const panelSoft = Color(0xFF14305E);

  static const ice = Color(0xFF9BE4FF);
  static const iceDeep = Color(0xFF3FA9E0);
  static const cyan = Color(0xFF57D7FF);
  static const frost = Color(0xFFE8F7FF);

  static const gold = Color(0xFFFFC738);
  static const goldDeep = Color(0xFFD98A12);
  static const goldLight = Color(0xFFFFE9A3);

  static const win = Color(0xFF5BE07C);
  static const danger = Color(0xFFFF5B6E);
  static const purple = Color(0xFFA46BFF);

  /// Warm casino-red accent for the slot screen chrome, so the roulette
  /// itself reads closer to the fruit symbols than the icy bonus screens.
  static const ember = Color(0xFFFF5C6E);
  static const emberLight = Color(0xFFFFA6AE);
  static const emberDeep = Color(0xFF7A1220);

  static const textPrimary = Color(0xFFF3FAFF);
  static const textMuted = Color(0xFF9FB6D8);

  static const skyGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF0C2456), Color(0xFF061229), Color(0xFF03080F)],
    stops: [0.0, 0.55, 1.0],
  );

  static const goldGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFFF1BC), Color(0xFFFFC738), Color(0xFFE08A0C)],
    stops: [0.0, 0.5, 1.0],
  );

  static const iceGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFDCF6FF), Color(0xFF6FD3FF), Color(0xFF1E7FC4)],
  );

  static const dangerGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFF9AA6), Color(0xFFFF4F63), Color(0xFFB0142A)],
  );

  static const greenGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFBDFFCE), Color(0xFF4ED97A), Color(0xFF12894A)],
  );

  static const emberGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFB33A4A), Color(0xFF3A0A14), Color(0xFF7A1620)],
  );
}
