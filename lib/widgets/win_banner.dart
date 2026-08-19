import 'dart:math';

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';

import '../core/app_text.dart';
import '../core/formatting.dart';
import '../core/palette.dart';
import '../game/slot_engine.dart';
import 'coin_icon.dart';

/// Celebration overlay for BIG / MEGA / EPIC wins with a coin-count roll-up.
class WinBanner extends StatefulWidget {
  const WinBanner({
    super.key,
    required this.tier,
    required this.amount,
    required this.onDone,
  });

  final WinTier tier;
  final int amount;
  final VoidCallback onDone;

  @override
  State<WinBanner> createState() => _WinBannerState();
}

class _WinBannerState extends State<WinBanner> with TickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );
  late final AnimationController _count = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: switch (widget.tier) {
      WinTier.epic => 3200,
      WinTier.mega => 2400,
      _ => 1700,
    }),
  );
  late final AnimationController _idle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat();

  late final ConfettiController _confetti = ConfettiController(
    duration: Duration(milliseconds: switch (widget.tier) {
      WinTier.epic => 2200,
      WinTier.mega => 1600,
      _ => 900,
    }),
  );

  @override
  void initState() {
    super.initState();
    _intro.forward();
    _count.forward();
    if (widget.tier == WinTier.big ||
        widget.tier == WinTier.mega ||
        widget.tier == WinTier.epic) {
      _confetti.play();
    }
  }

  @override
  void dispose() {
    _intro.dispose();
    _count.dispose();
    _idle.dispose();
    _confetti.dispose();
    super.dispose();
  }

  String get _title => switch (widget.tier) {
    WinTier.epic => 'EPIC WIN',
    WinTier.mega => 'MEGA WIN',
    WinTier.big => 'BIG WIN',
    _ => 'NICE WIN',
  };

  List<Color> get _titleColors => switch (widget.tier) {
    WinTier.epic => const [Color(0xFFFFF6D6), Color(0xFFFFC738), Color(0xFFFF7A3D)],
    WinTier.mega => const [Color(0xFFFFF6D6), Color(0xFFFFD75E), Color(0xFFE07A0C)],
    _ => const [Color(0xFFFFE3E6), Color(0xFFFF8FA3), Color(0xFFB0142A)],
  };

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        if (_count.isAnimating) {
          _count.forward(from: 0.94);
        } else {
          widget.onDone();
        }
      },
      child: Container(
        color: const Color(0xFF0A0206).withValues(alpha: 0.72),
        child: Stack(
          alignment: Alignment.center,
          children: [
            AnimatedBuilder(
              animation: _idle,
              builder: (_, _) => CustomPaint(
                painter: _RayPainter(
                  turn: _idle.value,
                  intensity: widget.tier == WinTier.epic ? 1.0 : 0.7,
                ),
                size: Size.infinite,
              ),
            ),
            Align(
              alignment: Alignment.topCenter,
              child: ConfettiWidget(
                confettiController: _confetti,
                blastDirection: pi / 2,
                blastDirectionality: BlastDirectionality.explosive,
                emissionFrequency: widget.tier == WinTier.epic ? 0.045 : 0.028,
                numberOfParticles: widget.tier == WinTier.epic ? 24 : 14,
                maxBlastForce: widget.tier == WinTier.epic ? 32 : 22,
                minBlastForce: 8,
                gravity: 0.28,
                shouldLoop: false,
                colors: const <Color>[
                  Color(0xFFFFD75E),
                  Color(0xFFFF7A3D),
                  Color(0xFF6EE1FF),
                  Color(0xFFFFF6D6),
                  Color(0xFFB0142A),
                ],
              ),
            ),
            AnimatedBuilder(
              animation: Listenable.merge([_intro, _count, _idle]),
              builder: (context, _) {
                final intro = Curves.easeOutBack.transform(_intro.value);
                final breathe = 1 + sin(_idle.value * pi * 2) * 0.02;
                final shown = (widget.amount * Curves.easeOutCubic.transform(_count.value))
                    .round();
                return Transform.scale(
                  scale: (0.6 + intro * 0.4) * breathe,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ShaderMask(
                        shaderCallback: (rect) => LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: _titleColors,
                        ).createShader(rect),
                        child: Text(
                          _title,
                          style: AppText.title(
                            widget.tier == WinTier.epic ? 54 : 46,
                            color: Colors.white,
                          ).copyWith(
                            letterSpacing: 2,
                            shadows: const [
                              Shadow(color: Color(0xFF001126), offset: Offset(0, 4), blurRadius: 10),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const AnimatedCoinIcon(size: 40),
                          const SizedBox(width: 12),
                          Text(
                            formatExact(shown),
                            style: AppText.number(42).copyWith(
                              shadows: AppText.glow(Palette.gold, blur: 22, opacity: 0.6),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Opacity(
                        opacity: _count.isCompleted ? 1 : 0.35,
                        child: Text(
                          'TAP TO COLLECT',
                          style: AppText.label(13, color: Palette.textMuted, spacing: 2),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _RayPainter extends CustomPainter {
  _RayPainter({required this.turn, required this.intensity});

  final double turn;
  final double intensity;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.44);
    final radius = size.longestSide * 0.75;
    const rays = 16;
    final paint = Paint()..blendMode = BlendMode.plus;
    for (var i = 0; i < rays; i++) {
      final a = (i / rays) * 2 * pi + turn * 2 * pi / rays;
      final sweep = 2 * pi / rays * 0.46;
      final path = Path()
        ..moveTo(center.dx, center.dy)
        ..arcTo(
          Rect.fromCircle(center: center, radius: radius),
          a - sweep / 2,
          sweep,
          false,
        )
        ..close();
      paint.shader = RadialGradient(
        colors: [
          Palette.gold.withValues(alpha: 0.0),
          Palette.gold.withValues(alpha: 0.12 * intensity),
          Palette.gold.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_RayPainter old) => old.turn != turn;
}
