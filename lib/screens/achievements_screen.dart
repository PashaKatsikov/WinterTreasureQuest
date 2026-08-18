import 'dart:math';

import 'package:flutter/material.dart';

import '../core/app_text.dart';
import '../core/formatting.dart';
import '../core/palette.dart';
import '../game/progression.dart';
import '../main.dart';
import '../widgets/frost_panel.dart';
import '../widgets/game_button.dart';

class AchievementsScreen extends StatelessWidget {
  const AchievementsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final game = GameScope.of(context);
    final all = game.achievements;
    final claimable = all.where((a) => a.complete && !game.isClaimed(a.id)).length;
    final done = all.where((a) => game.isClaimed(a.id)).length;

    return Scaffold(
      body: FrostScaffold(
        title: 'Prizes',
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 28),
          children: [
            FrostPanel(
              accent: Palette.gold,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$done of ${all.length} collected',
                          style: AppText.title(15, color: Palette.goldLight),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          claimable > 0
                              ? '$claimable prize${claimable == 1 ? '' : 's'} ready to claim!'
                              : 'Keep spinning to unlock more.',
                          style: AppText.copy(11.5),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${(done / all.length * 100).round()}%',
                    style: AppText.number(24),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            for (final a in all) ...[
              _AchievementCard(
                achievement: a,
                claimed: game.isClaimed(a.id),
                onClaim: () => game.claimAchievement(a),
              ),
              const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    );
  }
}

class _AchievementCard extends StatelessWidget {
  const _AchievementCard({
    required this.achievement,
    required this.claimed,
    required this.onClaim,
  });

  final Achievement achievement;
  final bool claimed;
  final VoidCallback onClaim;

  @override
  Widget build(BuildContext context) {
    final ready = achievement.complete && !claimed;
    final accent = claimed
        ? Palette.win
        : (ready ? Palette.gold : Palette.cyan);

    return FrostPanel(
      accent: accent,
      glow: ready,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Opacity(
            opacity: achievement.complete ? 1 : 0.45,
            child: SizedBox(
              width: 52,
              height: 52,
              child: Image.asset(achievement.icon, fit: BoxFit.contain),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        achievement.title,
                        style: AppText.title(14.5, color: accent),
                      ),
                    ),
                    if (claimed)
                      const Icon(Icons.check_circle_rounded, size: 18, color: Palette.win),
                  ],
                ),
                const SizedBox(height: 2),
                Text(achievement.description, style: AppText.copy(11)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: SizedBox(
                          height: 6,
                          child: Stack(
                            children: [
                              Container(color: Palette.abyss.withValues(alpha: 0.8)),
                              FractionallySizedBox(
                                widthFactor: achievement.ratio,
                                heightFactor: 1,
                                alignment: Alignment.centerLeft,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [accent.withValues(alpha: 0.7), accent],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${_short(min(achievement.progress, achievement.target))}'
                      '/${_short(achievement.target)}',
                      style: AppText.label(9.5, color: Palette.textMuted, spacing: 0.4),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 86,
            child: claimed
                ? Text(
                    'CLAIMED',
                    textAlign: TextAlign.center,
                    style: AppText.label(10, color: Palette.win, spacing: 1),
                  )
                : GameButton(
                    label: ready ? '+${formatCoins(achievement.reward)}' : 'LOCKED',
                    kind: ready ? ButtonStyleKind.green : ButtonStyleKind.ghost,
                    height: 38,
                    fontSize: 12,
                    enabled: ready,
                    onPressed: ready ? onClaim : null,
                  ),
          ),
        ],
      ),
    );
  }

  String _short(num value) {
    if (value >= 1000) return formatCoins(value);
    return value is int ? '$value' : value.toStringAsFixed(value % 1 == 0 ? 0 : 1);
  }
}
