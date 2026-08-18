import 'dart:math';

import 'package:flutter/material.dart';

import '../core/app_assets.dart';
import '../core/palette.dart';

enum FishRarity { gold, ice, fire }

/// One catchable fish: how high it can be reeled in and how fast it climbs.
class FishType {
  const FishType({
    required this.rarity,
    required this.name,
    required this.asset,
    required this.cap,
    required this.growth,
    required this.weight,
    required this.tint,
  });

  final FishRarity rarity;
  final String name;
  final String asset;

  /// Landing this fish on the ice pays this multiplier and ends the cast.
  final double cap;

  /// Exponential growth rate per second: multiplier = e^(growth * t).
  final double growth;
  final double weight;
  final Color tint;

  /// Seconds needed to reel the fish all the way onto the ice.
  double get fullReelSeconds => log(cap) / growth;

  static const gold = FishType(
    rarity: FishRarity.gold,
    name: 'Golden Carp',
    asset: Art.fishGold,
    cap: 12,
    growth: 0.60,
    weight: 66,
    tint: Palette.gold,
  );

  static const ice = FishType(
    rarity: FishRarity.ice,
    name: 'Glacier Pike',
    asset: Art.fishIce,
    cap: 30,
    growth: 0.46,
    weight: 27,
    tint: Palette.cyan,
  );

  static const fire = FishType(
    rarity: FishRarity.fire,
    name: 'Ember Koi',
    asset: Art.fishFire,
    cap: 150,
    growth: 0.44,
    weight: 7,
    tint: Color(0xFFFF7A3D),
  );

  static const all = [gold, ice, fire];
}

/// A single cast: the fish on the line and the multiplier at which the line
/// snaps if the player has not cashed out yet.
class FishingCast {
  const FishingCast({
    required this.fish,
    required this.crashAt,
    required this.stake,
    required this.landed,
  });

  final FishType fish;
  final double crashAt;
  final int stake;

  /// True when the crash point is at (or above) the cap, meaning the fish can
  /// be pulled fully onto the ice for a guaranteed maximum payout.
  final bool landed;
}

/// Generates fishing casts with a flat expected return.
///
/// The crash point uses the standard `edge / U` distribution, so the expected
/// return of *any* cash-out target above [floor] is exactly `1 - houseEdge`.
/// The multiplier only advances while the player actively holds the reel
/// button, so they always decide for themselves when to take on risk.
class FishingEngine {
  FishingEngine({Random? random}) : _random = random ?? Random();

  final Random _random;

  static const double houseEdge = 0.05;

  /// The pre-computed outcome for a cast never resolves below this multiplier,
  /// so every cast gets real climbing time before any risk of a snap - no more
  /// lines breaking the instant the arming window ends.
  static const double floor = 2.0;

  /// Casts awarded per bonus entry.
  static const int castsPerBonus = 3;

  /// Stake for each cast, in total-bet units.
  static int stakeMultiplierFor(int scatters) => switch (scatters) {
    3 => 10,
    4 => 25,
    _ => 60,
  };

  FishType rollFish() {
    final total = FishType.all.fold<double>(0, (a, f) => a + f.weight);
    var roll = _random.nextDouble() * total;
    for (final f in FishType.all) {
      roll -= f.weight;
      if (roll <= 0) return f;
    }
    return FishType.gold;
  }

  FishingCast roll({required int stake, FishType? forced}) {
    final fish = forced ?? rollFish();
    // U in (0, 1]; guard against a zero draw.
    final u = 1.0 - _random.nextDouble();
    final raw = (1.0 - houseEdge) / u;
    final crash = min(fish.cap, max(floor, raw));
    return FishingCast(
      fish: fish,
      crashAt: crash,
      stake: stake,
      landed: crash >= fish.cap - 1e-9,
    );
  }

  /// Multiplier shown at elapsed time [t] (seconds) for [fish].
  static double multiplierAt(FishType fish, double t) {
    if (t <= 0) return 1.0;
    return min(fish.cap, exp(fish.growth * t));
  }

  /// Seconds at which the line reaches [multiplier].
  static double timeFor(FishType fish, double multiplier) {
    if (multiplier <= 1) return 0;
    return log(multiplier) / fish.growth;
  }

  /// 0 = deep water, 1 = on the ice. Drives the fish sprite position.
  static double depthProgress(FishType fish, double multiplier) {
    if (multiplier <= 1) return 0;
    return (log(multiplier) / log(fish.cap)).clamp(0.0, 1.0);
  }
}
