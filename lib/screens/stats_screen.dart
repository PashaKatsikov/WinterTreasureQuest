import 'package:flutter/material.dart';

import '../core/app_text.dart';
import '../core/formatting.dart';
import '../core/palette.dart';
import '../game/progression.dart';
import '../main.dart';
import '../widgets/coin_icon.dart';
import '../widgets/frost_panel.dart';
import '../widgets/hud.dart';

class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final game = GameScope.of(context);
    final ratio = game.totalWagered == 0
        ? 0.0
        : game.totalWon / game.totalWagered * 100;

    return Scaffold(
      body: FrostScaffold(
        title: 'Statistics',
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            FrostPanel(
              accent: Palette.gold,
              child: Column(
                children: [
                  Row(
                    children: [
                      const CoinIcon(size: 34),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'BALANCE',
                              style: AppText.label(
                                9.5,
                                color: Palette.textMuted,
                                spacing: 1.4,
                              ),
                            ),
                            Text(formatExact(game.coins), style: AppText.number(26)),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            Progression.rankFor(game.level),
                            style: AppText.title(14, color: Palette.ice),
                          ),
                          Text(
                            'Level ${game.level}',
                            style: AppText.copy(11.5),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  LevelBar(
                    level: game.level,
                    progress: game.levelProgress,
                    width: double.infinity,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${formatExact(game.xp)} / ${formatExact(game.xpForNextLevel)} XP',
                    style: AppText.copy(10.5),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const SectionTitle('Reels'),
            const SizedBox(height: 10),
            _Grid(
              items: [
                _Item('Spins played', formatExact(game.spins), Icons.autorenew_rounded),
                _Item('Total wagered', formatCoins(game.totalWagered), Icons.savings_rounded),
                _Item('Total won', formatCoins(game.totalWon), Icons.trending_up_rounded),
                _Item(
                  'Return so far',
                  '${ratio.toStringAsFixed(1)}%',
                  Icons.percent_rounded,
                ),
                _Item('Biggest win', formatCoins(game.biggestWin), Icons.star_rounded),
                _Item('Zeus strikes', formatExact(game.zeusStrikes), Icons.bolt_rounded),
              ],
            ),
            const SizedBox(height: 18),
            const SectionTitle('Bonuses'),
            const SizedBox(height: 10),
            _Grid(
              items: [
                _Item('Bonus rounds', formatExact(game.bonusRounds), Icons.sailing_rounded),
                _Item('Fish landed', formatExact(game.fishCaught), Icons.set_meal_rounded),
                _Item(
                  'Best multiplier',
                  game.bestMultiplier > 0
                      ? formatMultiplier(game.bestMultiplier)
                      : '-',
                  Icons.rocket_launch_rounded,
                ),
                _Item('Wheel spins', formatExact(game.wheelSpins), Icons.rotate_right_rounded),
                _Item('Jackpots won', formatExact(game.jackpotsWon), Icons.emoji_events_rounded),
                _Item('Free chests', formatExact(game.chestStreak), Icons.card_giftcard_rounded),
              ],
            ),
            const SizedBox(height: 18),
            FrostPanel(
              child: Text(
                'Statistics are stored on this device only and are never sent '
                'anywhere. The game plays completely offline.',
                textAlign: TextAlign.center,
                style: AppText.copy(11.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Item {
  const _Item(this.label, this.value, this.icon);

  final String label;
  final String value;
  final IconData icon;
}

class _Grid extends StatelessWidget {
  const _Grid({required this.items});

  final List<_Item> items;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        childAspectRatio: 2.25,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
      ),
      itemCount: items.length,
      itemBuilder: (context, i) {
        final item = items[i];
        return FrostPanel(
          glow: false,
          radius: 14,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              Icon(item.icon, size: 20, color: Palette.cyan),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      item.label.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.label(8.5, color: Palette.textMuted, spacing: 1),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(item.value, style: AppText.number(17)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
