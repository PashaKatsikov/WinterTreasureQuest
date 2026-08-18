import 'dart:math';

import 'paylines.dart';
import 'symbols.dart';

class LineWin {
  const LineWin({
    required this.lineIndex,
    required this.symbol,
    required this.count,
    required this.coins,
    required this.positions,
    required this.wildCount,
  });

  final int lineIndex;
  final GameSymbol symbol;
  final int count;
  final double coins;

  /// Winning cells as (reel, row) pairs, left to right.
  final List<Point<int>> positions;
  final int wildCount;
}

enum BonusTrigger { none, fishing, wheel }

class SpinOutcome {
  SpinOutcome({
    required this.grid,
    required this.lineWins,
    required this.lineCoins,
    required this.scatterCoins,
    required this.fishScatters,
    required this.wheelScatters,
    required this.trigger,
    required this.zeusStruck,
    required this.zeusCells,
    required this.totalBet,
  });

  /// grid[reel][row]
  final List<List<GameSymbol>> grid;
  final List<LineWin> lineWins;
  final double lineCoins;
  final double scatterCoins;
  final int fishScatters;
  final int wheelScatters;
  final BonusTrigger trigger;
  final bool zeusStruck;
  final List<Point<int>> zeusCells;
  final int totalBet;

  double get baseCoins => lineCoins + scatterCoins;

  /// Win size relative to the stake, used to pick the celebration tier.
  double get winMultiplier => totalBet == 0 ? 0 : baseCoins / totalBet;

  Set<Point<int>> get winningCells => {
    for (final w in lineWins) ...w.positions,
  };

  bool get hasWin => baseCoins > 0;
}

enum WinTier { none, small, nice, big, mega, epic }

WinTier tierFor(double multiplier) {
  if (multiplier <= 0) return WinTier.none;
  if (multiplier < 1.5) return WinTier.small;
  if (multiplier < 5) return WinTier.nice;
  if (multiplier < 15) return WinTier.big;
  if (multiplier < 40) return WinTier.mega;
  return WinTier.epic;
}

/// Spin generator and line evaluator.
///
/// Symbols are drawn independently per cell from per-reel weight tables, which
/// keeps the maths transparent while still allowing reel-restricted symbols
/// (the wild only lands on reels 2-4) and scatter thinning.
class SlotEngine {
  SlotEngine({Random? random}) : _random = random ?? Random() {
    for (var reel = 0; reel < Paylines.reels; reel++) {
      final pool = <GameSymbol>[];
      final cumulative = <double>[];
      var total = 0.0;
      for (final s in Symbols.all) {
        if (!s.allowedOnReel(reel)) continue;
        total += s.weight;
        pool.add(s);
        cumulative.add(total);
      }
      _pools.add(pool);
      _cumulative.add(cumulative);
      _totals.add(total);
    }
  }

  final Random _random;
  final List<List<GameSymbol>> _pools = [];
  final List<List<double>> _cumulative = [];
  final List<double> _totals = [];

  /// Chance for the Zeus Strike feature to rescue a dead spin.
  static const double zeusStrikeChance = 0.055;

  GameSymbol _draw(int reel) {
    final roll = _random.nextDouble() * _totals[reel];
    final cum = _cumulative[reel];
    var lo = 0;
    var hi = cum.length - 1;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (roll <= cum[mid]) {
        hi = mid;
      } else {
        lo = mid + 1;
      }
    }
    return _pools[reel][lo];
  }

  List<List<GameSymbol>> generateGrid() {
    final grid = <List<GameSymbol>>[];
    for (var reel = 0; reel < Paylines.reels; reel++) {
      final column = <GameSymbol>[];
      var scattersOnReel = 0;
      for (var row = 0; row < Paylines.rows; row++) {
        var symbol = _draw(reel);
        // At most one of each scatter per reel keeps trigger maths predictable
        // and stops visually noisy stacks.
        var guard = 0;
        while (symbol.isScatter && scattersOnReel > 0 && guard < 8) {
          symbol = _draw(reel);
          guard++;
        }
        if (symbol.isScatter) scattersOnReel++;
        column.add(symbol);
      }
      grid.add(column);
    }
    return grid;
  }

  SpinOutcome spin({required int totalBet, bool allowZeusStrike = true}) {
    final grid = generateGrid();
    var evaluation = _evaluate(grid, totalBet);
    var zeusStruck = false;
    var zeusCells = const <Point<int>>[];

    final noWin = evaluation.lineCoins == 0 &&
        evaluation.trigger == BonusTrigger.none;
    if (allowZeusStrike && noWin && _random.nextDouble() < zeusStrikeChance) {
      zeusCells = _pickZeusCells(grid);
      for (final c in zeusCells) {
        grid[c.x][c.y] = Symbols.wild;
      }
      final struck = _evaluate(grid, totalBet);
      // Only keep the strike when it actually produced something.
      if (struck.lineCoins > 0) {
        evaluation = struck;
        zeusStruck = true;
      } else {
        return spin(totalBet: totalBet, allowZeusStrike: false);
      }
    }

    return SpinOutcome(
      grid: grid,
      lineWins: evaluation.lineWins,
      lineCoins: evaluation.lineCoins,
      scatterCoins: evaluation.scatterCoins,
      fishScatters: evaluation.fishScatters,
      wheelScatters: evaluation.wheelScatters,
      trigger: evaluation.trigger,
      zeusStruck: zeusStruck,
      zeusCells: zeusCells,
      totalBet: totalBet,
    );
  }

  List<Point<int>> _pickZeusCells(List<List<GameSymbol>> grid) {
    final candidates = <Point<int>>[];
    for (var reel = 0; reel < Paylines.reels; reel++) {
      for (var row = 0; row < Paylines.rows; row++) {
        if (!grid[reel][row].isScatter) candidates.add(Point(reel, row));
      }
    }
    candidates.shuffle(_random);
    final take = 2 + _random.nextInt(3);
    return candidates.take(take).toList();
  }

  _Evaluation _evaluate(List<List<GameSymbol>> grid, int totalBet) {
    final lineBet = totalBet / Paylines.count;
    final wins = <LineWin>[];
    var lineCoins = 0.0;

    for (var i = 0; i < Paylines.lines.length; i++) {
      final win = _evaluateLine(grid, i, lineBet);
      if (win != null) {
        wins.add(win);
        lineCoins += win.coins;
      }
    }

    var fish = 0;
    var wheel = 0;
    for (var reel = 0; reel < Paylines.reels; reel++) {
      for (var row = 0; row < Paylines.rows; row++) {
        final s = grid[reel][row];
        if (s.kind == SymbolKind.fishScatter) fish++;
        if (s.kind == SymbolKind.wheelScatter) wheel++;
      }
    }

    var scatterCoins = 0.0;
    var trigger = BonusTrigger.none;
    if (fish >= 3) {
      scatterCoins += Symbols.fishScatterPay(fish) * totalBet;
      trigger = BonusTrigger.fishing;
    }
    if (wheel >= 3) {
      // Fishing takes priority when both hit; the wheel is queued afterwards.
      trigger = trigger == BonusTrigger.fishing
          ? BonusTrigger.fishing
          : BonusTrigger.wheel;
    }

    wins.sort((a, b) => b.coins.compareTo(a.coins));
    return _Evaluation(
      lineWins: wins,
      lineCoins: lineCoins,
      scatterCoins: scatterCoins,
      fishScatters: fish,
      wheelScatters: wheel,
      trigger: trigger,
    );
  }

  LineWin? _evaluateLine(
    List<List<GameSymbol>> grid,
    int lineIndex,
    double lineBet,
  ) {
    final rows = Paylines.lines[lineIndex];
    final first = grid[0][rows[0]];
    if (first.isScatter) return null;

    // Determine which symbol the line is paying: the first non-wild in the
    // run, or the wild itself when the whole run is wild.
    GameSymbol? target = first.isWild ? null : first;
    var count = 0;
    var wildCount = 0;
    final positions = <Point<int>>[];

    for (var reel = 0; reel < Paylines.reels; reel++) {
      final s = grid[reel][rows[reel]];
      if (s.isScatter) break;
      if (s.isWild) {
        wildCount++;
        positions.add(Point(reel, rows[reel]));
        count++;
        continue;
      }
      if (target == null) {
        target = s;
        positions.add(Point(reel, rows[reel]));
        count++;
        continue;
      }
      if (s.id == target.id) {
        positions.add(Point(reel, rows[reel]));
        count++;
        continue;
      }
      break;
    }

    if (count < 3) return null;
    final paySymbol = target ?? Symbols.wild;

    // An all-wild run also pays the wild line; take whichever is higher.
    var payUnits = paySymbol.payFor(count);
    var winner = paySymbol;
    if (wildCount >= 3) {
      final wildUnits = Symbols.wild.payFor(wildCount);
      if (wildUnits > paySymbol.payFor(count)) {
        payUnits = wildUnits;
        winner = Symbols.wild;
      }
    }
    if (payUnits <= 0) return null;

    return LineWin(
      lineIndex: lineIndex,
      symbol: winner,
      count: winner == Symbols.wild && wildCount > count ? wildCount : count,
      coins: payUnits * lineBet,
      positions: positions,
      wildCount: wildCount,
    );
  }
}

class _Evaluation {
  const _Evaluation({
    required this.lineWins,
    required this.lineCoins,
    required this.scatterCoins,
    required this.fishScatters,
    required this.wheelScatters,
    required this.trigger,
  });

  final List<LineWin> lineWins;
  final double lineCoins;
  final double scatterCoins;
  final int fishScatters;
  final int wheelScatters;
  final BonusTrigger trigger;
}
