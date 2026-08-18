import 'package:flutter/material.dart';

import '../core/palette.dart';

enum SymbolKind { regular, wild, fishScatter, wheelScatter }

/// A reel symbol plus everything the paytable and the reel strips need.
///
/// `pays` holds the line award for 3, 4 and 5 of a kind expressed in line-bet
/// units (total bet / [Paylines.count]). `weight` is the relative frequency
/// used by the reel generator.
class GameSymbol {
  const GameSymbol({
    required this.id,
    required this.name,
    required this.asset,
    required this.pays,
    required this.weight,
    this.kind = SymbolKind.regular,
    this.reels,
    this.tint = Palette.ice,
    this.scale = 1.0,
  });

  final String id;
  final String name;
  final String asset;
  final List<int> pays;
  final double weight;
  final SymbolKind kind;

  /// Reel indices this symbol may land on (null = every reel).
  final List<int>? reels;

  /// Accent colour used for glows, frames and paytable rows.
  final Color tint;

  /// Extra render scale inside the tile for symbols that read too small.
  final double scale;

  bool get isWild => kind == SymbolKind.wild;
  bool get isScatter =>
      kind == SymbolKind.fishScatter || kind == SymbolKind.wheelScatter;

  int payFor(int count) {
    if (count < 3 || count > 5) return 0;
    return pays[count - 3];
  }

  bool allowedOnReel(int reel) => reels == null || reels!.contains(reel);
}

/// The full symbol set. Order is also the paytable display order (low to high).
class Symbols {
  Symbols._();

  static const cherry = GameSymbol(
    id: 'cherry',
    name: 'Cherry',
    asset: 'assets/symbols/cherry.webp',
    pays: [12, 40, 120],
    weight: 132,
    tint: Color(0xFFFF6B7A),
  );

  static const lemon = GameSymbol(
    id: 'lemon',
    name: 'Lemon',
    asset: 'assets/symbols/lemon.webp',
    pays: [12, 40, 120],
    weight: 132,
    tint: Color(0xFFFFE066),
  );

  static const plum = GameSymbol(
    id: 'plum',
    name: 'Plum',
    asset: 'assets/symbols/plum.webp',
    pays: [16, 50, 160],
    weight: 114,
    tint: Color(0xFFB579FF),
  );

  static const watermelon = GameSymbol(
    id: 'watermelon',
    name: 'Watermelon',
    asset: 'assets/symbols/watermelon.webp',
    pays: [16, 50, 160],
    weight: 114,
    tint: Color(0xFF7BE495),
  );

  static const grapes = GameSymbol(
    id: 'grapes',
    name: 'Grapes',
    asset: 'assets/symbols/grapes.webp',
    pays: [20, 70, 220],
    weight: 94,
    tint: Color(0xFF9B7BFF),
  );

  static const candy = GameSymbol(
    id: 'candy_heart',
    name: 'Sugar Heart',
    asset: 'assets/symbols/candy_heart.webp',
    pays: [25, 85, 275],
    weight: 68,
    tint: Color(0xFFFF5C7A),
  );

  static const lollipop = GameSymbol(
    id: 'lollipop',
    name: 'Lollipop',
    asset: 'assets/symbols/lollipop.webp',
    pays: [32, 110, 340],
    weight: 58,
    tint: Color(0xFFFF8FA3),
  );

  static const bell = GameSymbol(
    id: 'bell',
    name: 'Frost Bells',
    asset: 'assets/symbols/bell.webp',
    pays: [44, 150, 470],
    weight: 48,
    tint: Palette.gold,
  );

  static const bar = GameSymbol(
    id: 'bar',
    name: 'Gold Bar',
    asset: 'assets/symbols/bar.webp',
    pays: [62, 185, 600],
    weight: 40,
    tint: Palette.gold,
  );

  static const gemGreen = GameSymbol(
    id: 'gem_green',
    name: 'Emerald',
    asset: 'assets/symbols/gem_green.webp',
    pays: [80, 250, 800],
    weight: 32,
    tint: Color(0xFF5BE07C),
  );

  static const gemRed = GameSymbol(
    id: 'gem_red',
    name: 'Ruby',
    asset: 'assets/symbols/gem_red.webp',
    pays: [100, 320, 1100],
    weight: 25,
    tint: Color(0xFFFF5B6E),
  );

  static const gemBlue = GameSymbol(
    id: 'gem_blue',
    name: 'Glacier Diamond',
    asset: 'assets/symbols/gem_blue.webp',
    pays: [130, 460, 1600],
    weight: 18,
    tint: Palette.cyan,
  );

  static const zeus = GameSymbol(
    id: 'zeus',
    name: 'Frozen Zeus',
    asset: 'assets/symbols/zeus.webp',
    pays: [200, 800, 3200],
    weight: 10,
    tint: Palette.goldLight,
    scale: 1.06,
  );

  static const wild = GameSymbol(
    id: 'wild',
    name: 'Joker Wild',
    asset: 'assets/symbols/wild.webp',
    pays: [80, 380, 1900],
    weight: 24,
    kind: SymbolKind.wild,
    reels: [1, 2, 3],
    tint: Palette.purple,
  );

  static const fish = GameSymbol(
    id: 'fish_gold',
    name: 'Golden Fish',
    asset: 'assets/symbols/fish_gold.webp',
    pays: [0, 0, 0],
    weight: 29,
    kind: SymbolKind.fishScatter,
    tint: Palette.gold,
  );

  static const wheel = GameSymbol(
    id: 'wheel',
    name: 'Treasure Wheel',
    asset: 'assets/symbols/wheel.webp',
    pays: [0, 0, 0],
    weight: 25,
    kind: SymbolKind.wheelScatter,
    tint: Palette.cyan,
  );

  /// Paying symbols in ascending value order.
  static const List<GameSymbol> paying = [
    cherry,
    lemon,
    plum,
    watermelon,
    grapes,
    candy,
    lollipop,
    bell,
    bar,
    gemGreen,
    gemRed,
    gemBlue,
    zeus,
    wild,
  ];

  static const List<GameSymbol> all = [
    cherry,
    lemon,
    plum,
    watermelon,
    grapes,
    candy,
    lollipop,
    bell,
    bar,
    gemGreen,
    gemRed,
    gemBlue,
    zeus,
    wild,
    fish,
    wheel,
  ];

  static final Map<String, GameSymbol> byId = {
    for (final s in all) s.id: s,
  };

  /// Scatter pay (in total-bet units) awarded on top of the triggered feature.
  static double fishScatterPay(int count) => switch (count) {
    3 => 1,
    4 => 4,
    _ => 15,
  };
}
