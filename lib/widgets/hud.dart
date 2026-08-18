import 'package:flutter/material.dart';

import '../core/app_text.dart';
import '../core/formatting.dart';
import '../core/palette.dart';
import '../game/progression.dart';
import 'coin_icon.dart';

/// Balance pill. The value tweens so credits visibly roll up after a win.
class CoinChip extends StatelessWidget {
  const CoinChip({
    super.key,
    required this.coins,
    this.fontSize = 17,
    this.onTap,
    this.showPlus = false,
  });

  final int coins;
  final double fontSize;
  final VoidCallback? onTap;
  final bool showPlus;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.fromLTRB(8, 5, showPlus ? 5 : 12, 5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF14315E), Color(0xFF071427)],
          ),
          border: Border.all(color: Palette.gold.withValues(alpha: 0.6), width: 1.4),
          boxShadow: [
            BoxShadow(color: Palette.gold.withValues(alpha: 0.18), blurRadius: 12),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CoinIcon(size: fontSize + 6),
            const SizedBox(width: 7),
            AnimatedCounter(
              value: coins,
              builder: (value) => Text(
                formatCoins(value),
                style: AppText.number(fontSize),
              ),
            ),
            if (showPlus) ...[
              const SizedBox(width: 6),
              Container(
                width: fontSize + 7,
                height: fontSize + 7,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: Palette.greenGradient,
                  border: Border.all(color: const Color(0xFF0A5A2E), width: 1.2),
                ),
                child: Icon(
                  Icons.add_rounded,
                  size: fontSize,
                  color: const Color(0xFF063A1D),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Rolls an integer up (or down) towards its latest value.
class AnimatedCounter extends ImplicitlyAnimatedWidget {
  const AnimatedCounter({
    super.key,
    required this.value,
    required this.builder,
    super.duration = const Duration(milliseconds: 650),
    super.curve = Curves.easeOutCubic,
  });

  final int value;
  final Widget Function(int value) builder;

  @override
  ImplicitlyAnimatedWidgetState<AnimatedCounter> createState() =>
      _AnimatedCounterState();
}

class _AnimatedCounterState extends AnimatedWidgetBaseState<AnimatedCounter> {
  IntTween? _tween;

  @override
  void forEachTween(TweenVisitor<dynamic> visitor) {
    _tween = visitor(_tween, widget.value, (v) => IntTween(begin: v as int))
        as IntTween?;
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(_tween?.evaluate(animation) ?? widget.value);
}

/// Angler level, rank name and XP bar.
class LevelBar extends StatelessWidget {
  const LevelBar({
    super.key,
    required this.level,
    required this.progress,
    this.width = 190,
    this.compact = false,
  });

  final int level;
  final double progress;
  final double width;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  gradient: Palette.iceGradient,
                ),
                child: Text(
                  'LV $level',
                  style: AppText.label(
                    compact ? 9 : 10,
                    color: const Color(0xFF06263F),
                    spacing: 0.8,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  Progression.rankFor(level),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.label(
                    compact ? 9.5 : 11,
                    color: Palette.ice,
                    spacing: 0.6,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: compact ? 5 : 7,
              child: Stack(
                children: [
                  Container(color: Palette.abyss.withValues(alpha: 0.8)),
                  AnimatedFractionallySizedBox(
                    duration: const Duration(milliseconds: 450),
                    widthFactor: progress.clamp(0.0, 1.0),
                    heightFactor: 1,
                    alignment: Alignment.centerLeft,
                    child: const DecoratedBox(
                      decoration: BoxDecoration(gradient: Palette.goldGradient),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AnimatedFractionallySizedBox extends ImplicitlyAnimatedWidget {
  const AnimatedFractionallySizedBox({
    super.key,
    required this.widthFactor,
    required this.heightFactor,
    required this.alignment,
    required this.child,
    required super.duration,
  });

  final double widthFactor;
  final double heightFactor;
  final Alignment alignment;
  final Widget child;

  @override
  ImplicitlyAnimatedWidgetState<AnimatedFractionallySizedBox> createState() =>
      _AnimatedFractionallySizedBoxState();
}

class _AnimatedFractionallySizedBoxState
    extends AnimatedWidgetBaseState<AnimatedFractionallySizedBox> {
  Tween<double>? _width;

  @override
  void forEachTween(TweenVisitor<dynamic> visitor) {
    _width = visitor(_width, widget.widthFactor, (v) => Tween<double>(begin: v as double))
        as Tween<double>?;
  }

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      widthFactor: (_width?.evaluate(animation) ?? widget.widthFactor).clamp(0.0, 1.0),
      heightFactor: widget.heightFactor,
      alignment: widget.alignment,
      child: widget.child,
    );
  }
}
