import 'package:flutter/material.dart';

import '../core/app_text.dart';
import '../core/formatting.dart';
import '../core/palette.dart';
import '../game/game_controller.dart';
import '../game/wheel_engine.dart';

/// The four progressive meters that sit above the reels.
class JackpotMeters extends StatelessWidget {
  const JackpotMeters({super.key, required this.game, this.compact = false});

  final GameController game;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final info in JackpotInfo.all)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2.5),
              child: _Meter(
                info: info,
                value: game.jackpot(info.tier),
                compact: compact,
              ),
            ),
          ),
      ],
    );
  }
}

class _Meter extends StatelessWidget {
  const _Meter({required this.info, required this.value, required this.compact});

  final JackpotInfo info;
  final double value;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(vertical: compact ? 3 : 5, horizontal: 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(11),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            info.tint.withValues(alpha: 0.30),
            Palette.panel.withValues(alpha: 0.92),
          ],
        ),
        border: Border.all(color: info.tint.withValues(alpha: 0.55), width: 1.1),
        boxShadow: [
          BoxShadow(color: info.tint.withValues(alpha: 0.20), blurRadius: 9),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            info.label,
            maxLines: 1,
            style: AppText.label(
              compact ? 8 : 9,
              color: info.tint,
              spacing: 1.1,
            ),
          ),
          const SizedBox(height: 1),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              formatCoins(value),
              style: AppText.number(
                compact ? 12 : 14,
                color: Palette.goldLight,
              ).copyWith(shadows: AppText.glow(info.tint, blur: 8, opacity: 0.45)),
            ),
          ),
        ],
      ),
    );
  }
}
