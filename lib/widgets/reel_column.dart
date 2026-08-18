import 'dart:math';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../core/palette.dart';
import '../game/symbols.dart';
import 'symbol_tile.dart';

/// A single spinning reel.
///
/// The strip is `fillers + 3 final symbols + 2 tail fillers`; only the six
/// cells around the current scroll position are built, so a five-reel spin
/// costs ~30 image widgets instead of the whole strip.
class ReelColumn extends StatelessWidget {
  const ReelColumn({
    super.key,
    required this.strip,
    required this.targetIndex,
    required this.progress,
    required this.speed,
    required this.settled,
    required this.cellHeight,
    required this.highlights,
    required this.dimmed,
    required this.electrified,
    this.anticipating = false,
  });

  final List<GameSymbol> strip;

  /// Index in [strip] that must end up on the top visible row.
  final int targetIndex;

  /// 0..1 eased scroll progress; may briefly exceed 1 for the landing bounce.
  final double progress;

  /// 0..1 scroll velocity, used for the motion blur and vertical stretch.
  final double speed;
  final bool settled;
  final double cellHeight;

  /// Per-row (0..2) win pulse amount, applied once the reel has stopped.
  final List<double> highlights;
  final List<bool> dimmed;
  final List<double> electrified;
  final bool anticipating;

  @override
  Widget build(BuildContext context) {
    final pos = progress * targetIndex;
    final base = pos.floor();
    final frac = pos - base;

    final cells = <Widget>[];
    for (var i = -1; i <= 4; i++) {
      final index = base + i;
      if (index < 0 || index >= strip.length) continue;
      final dy = (i - frac) * cellHeight;
      final visibleRow = i;
      final settledRow = settled && visibleRow >= 0 && visibleRow <= 2;
      cells.add(
        Positioned(
          top: dy,
          left: 0,
          right: 0,
          height: cellHeight,
          child: Transform.scale(
            scaleY: 1 + speed * 0.12,
            child: SymbolTile(
              symbol: strip[index],
              highlight: settledRow ? highlights[visibleRow] : 0,
              dim: settledRow && dimmed[visibleRow],
              electrified: settledRow ? electrified[visibleRow] : 0,
            ),
          ),
        ),
      );
    }

    Widget moving = Stack(clipBehavior: Clip.hardEdge, children: cells);
    if (speed > 0.06) {
      moving = ImageFiltered(
        imageFilter: ImageFilter.blur(
          sigmaY: speed * 4.2,
          tileMode: TileMode.decal,
        ),
        child: moving,
      );
    }

    return ClipRect(
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: anticipating
                      ? [
                          Palette.gold.withValues(alpha: 0.16),
                          Palette.goldDeep.withValues(alpha: 0.08),
                          Palette.gold.withValues(alpha: 0.16),
                        ]
                      : [
                          Colors.white.withValues(alpha: 0.045),
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.18),
                        ],
                ),
              ),
            ),
          ),
          Positioned.fill(child: moving),
          // Soft shading at the top and bottom of the reel window sells depth.
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Palette.abyss.withValues(alpha: 0.55),
                      Colors.transparent,
                      Colors.transparent,
                      Palette.abyss.withValues(alpha: 0.55),
                    ],
                    stops: const [0.0, 0.16, 0.84, 1.0],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Builds a randomised filler strip that ends on [finals].
List<GameSymbol> buildStrip({
  required List<GameSymbol> finals,
  required int fillerCount,
  required Random random,
}) {
  // Fillers are drawn from the paying set only: scatters flashing past during
  // the spin would fake an anticipation moment on every single spin.
  final pool = Symbols.paying;
  final strip = <GameSymbol>[];
  GameSymbol? previous;
  for (var i = 0; i < fillerCount; i++) {
    var s = pool[random.nextInt(pool.length)];
    var guard = 0;
    while (previous != null && s.id == previous.id && guard < 4) {
      s = pool[random.nextInt(pool.length)];
      guard++;
    }
    previous = s;
    strip.add(s);
  }
  strip.addAll(finals);
  for (var i = 0; i < 2; i++) {
    strip.add(pool[random.nextInt(pool.length)]);
  }
  return strip;
}
