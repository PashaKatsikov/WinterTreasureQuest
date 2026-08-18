import 'dart:math';

import 'package:flutter/material.dart';

import '../core/app_assets.dart';
import '../core/palette.dart';

enum JackpotTier { mini, minor, major, grand }

class JackpotInfo {
  const JackpotInfo({
    required this.tier,
    required this.label,
    required this.badge,
    required this.seed,
    required this.contribution,
    required this.tint,
  });

  final JackpotTier tier;
  final String label;
  final String badge;

  /// Value the meter resets to after it is won.
  final int seed;

  /// Share of every total bet that feeds this meter.
  final double contribution;
  final Color tint;

  static const mini = JackpotInfo(
    tier: JackpotTier.mini,
    label: 'MINI',
    badge: Art.badgeMini,
    seed: 2000,
    contribution: 0.004,
    tint: Palette.purple,
  );

  static const minor = JackpotInfo(
    tier: JackpotTier.minor,
    label: 'MINOR',
    badge: Art.badgeMinor,
    seed: 10000,
    contribution: 0.004,
    tint: Palette.cyan,
  );

  static const major = JackpotInfo(
    tier: JackpotTier.major,
    label: 'MAJOR',
    badge: Art.badgeMajor,
    seed: 60000,
    contribution: 0.003,
    tint: Palette.win,
  );

  static const grand = JackpotInfo(
    tier: JackpotTier.grand,
    label: 'GRAND',
    badge: Art.badgeGrand,
    seed: 400000,
    contribution: 0.003,
    tint: Palette.gold,
  );

  static const all = [grand, major, minor, mini];
  static const ascending = [mini, minor, major, grand];

  static JackpotInfo of(JackpotTier tier) => switch (tier) {
    JackpotTier.mini => mini,
    JackpotTier.minor => minor,
    JackpotTier.major => major,
    JackpotTier.grand => grand,
  };
}

/// One wedge of the wheel artwork. [centerDeg] was measured from the supplied
/// asset (the gold spokes are not evenly spaced) so labels sit exactly inside
/// their wedge.
class WheelSector {
  const WheelSector({
    required this.centerDeg,
    required this.spanDeg,
    required this.weight,
    this.coinMultiplier,
    this.jackpot,
  });

  final double centerDeg;
  final double spanDeg;
  final double weight;

  /// Award expressed in total-bet units.
  final int? coinMultiplier;
  final JackpotTier? jackpot;

  bool get isJackpot => jackpot != null;

  String get label => jackpot != null
      ? JackpotInfo.of(jackpot!).label
      : '${coinMultiplier}x';

  Color get tint => jackpot != null ? JackpotInfo.of(jackpot!).tint : Palette.goldLight;
}

class WheelResult {
  const WheelResult({required this.sectorIndex, required this.sector});

  final int sectorIndex;
  final WheelSector sector;
}

/// Measured wedge boundaries of `wheel_disc.webp`, in degrees clockwise from
/// the pointer at the top.
class WheelEngine {
  WheelEngine({Random? random}) : _random = random ?? Random();

  final Random _random;

  static const List<double> _boundaries = [
    11.8, 37.0, 59.4, 90.0, 118.0, 144.9, 168.1, 193.0,
    216.2, 242.4, 270.0, 300.1, 322.1, 347.2,
  ];

  static final List<WheelSector> sectors = _buildSectors();

  static List<WheelSector> _buildSectors() {
    // Prize layout walking clockwise from the wedge just after 11.8 degrees.
    const prizes = <(int?, JackpotTier?, double)>[
      (null, JackpotTier.mini, 60),
      (25, null, 90),
      (null, JackpotTier.minor, 26),
      (15, null, 120),
      (8, null, 140),
      (50, null, 44),
      (null, JackpotTier.major, 9),
      (12, null, 130),
      (null, JackpotTier.mini, 60),
      (20, null, 100),
      (null, JackpotTier.minor, 26),
      (30, null, 70),
      (null, JackpotTier.grand, 3),
      (10, null, 140),
    ];

    final out = <WheelSector>[];
    for (var i = 0; i < _boundaries.length; i++) {
      final start = _boundaries[i];
      final end = i + 1 < _boundaries.length
          ? _boundaries[i + 1]
          : _boundaries.first + 360;
      final span = end - start;
      final center = (start + span / 2) % 360;
      final (coins, jackpot, weight) = prizes[i];
      out.add(
        WheelSector(
          centerDeg: center,
          spanDeg: span,
          weight: weight,
          coinMultiplier: coins,
          jackpot: jackpot,
        ),
      );
    }
    return out;
  }

  static int spinsFor(int scatters) => switch (scatters) {
    3 => 1,
    4 => 2,
    _ => 3,
  };

  WheelResult spin() {
    final total = sectors.fold<double>(0, (a, s) => a + s.weight);
    var roll = _random.nextDouble() * total;
    for (var i = 0; i < sectors.length; i++) {
      roll -= sectors[i].weight;
      if (roll <= 0) return WheelResult(sectorIndex: i, sector: sectors[i]);
    }
    final last = sectors.length - 1;
    return WheelResult(sectorIndex: last, sector: sectors[last]);
  }

  /// Rotation (in degrees, clockwise) that parks [sectorIndex] under the
  /// pointer, with a small random jitter so the wheel never stops identically.
  double restRotationFor(int sectorIndex) {
    final sector = sectors[sectorIndex];
    final jitter = (_random.nextDouble() - 0.5) * sector.spanDeg * 0.5;
    return (360 - sector.centerDeg + jitter) % 360;
  }
}
