import 'dart:math';

/// Angler ranks. Every level needs a bit more XP than the last; XP comes from
/// wagering, so progress tracks time spent rather than luck.
class Progression {
  Progression._();

  static const List<String> rankNames = [
    'Ice Rookie',
    'Frost Angler',
    'Hole Driller',
    'Bait Master',
    'Silver Hook',
    'Blizzard Caster',
    'Gem Hunter',
    'Deep Line Pro',
    'Glacier Champion',
    'Aurora Sage',
    'Titan Reeler',
    'Olympus Legend',
  ];

  static int xpForLevel(int level) => (120 * pow(level, 1.45)).round();

  static String rankFor(int level) {
    final index = ((level - 1) / 3).floor().clamp(0, rankNames.length - 1);
    return rankNames[index];
  }

  /// Coin reward granted when [level] is reached.
  static int levelReward(int level) => 1500 + level * 900;

  /// XP earned for wagering [bet] coins.
  static int xpForBet(int bet) => max(1, (bet / 12).round());
}

class Achievement {
  const Achievement({
    required this.id,
    required this.title,
    required this.description,
    required this.reward,
    required this.icon,
    required this.target,
    required this.progress,
  });

  final String id;
  final String title;
  final String description;
  final int reward;
  final String icon;
  final num target;

  /// Current value pulled from stats, used for the progress bar.
  final num progress;

  double get ratio => target == 0 ? 1 : (progress / target).clamp(0.0, 1.0);
  bool get complete => progress >= target;
}
