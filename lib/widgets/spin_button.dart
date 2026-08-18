import 'dart:math';

import 'package:flutter/material.dart';

import '../core/app_text.dart';
import '../core/audio_manager.dart';
import '../core/haptics.dart';
import '../core/palette.dart';

/// The big round spin control. Shows a rotating ring while the reels move and
/// turns into a stop button during autoplay.
class SpinButton extends StatefulWidget {
  const SpinButton({
    super.key,
    required this.size,
    required this.onPressed,
    required this.spinning,
    required this.enabled,
    this.autoRemaining,
  });

  final double size;
  final VoidCallback? onPressed;
  final bool spinning;
  final bool enabled;
  final int? autoRemaining;

  @override
  State<SpinButton> createState() => _SpinButtonState();
}

class _SpinButtonState extends State<SpinButton> with TickerProviderStateMixin {
  late final AnimationController _ring = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  late final AnimationController _idle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat(reverse: true);
  bool _down = false;

  @override
  void didUpdateWidget(SpinButton old) {
    super.didUpdateWidget(old);
    if (widget.spinning && !_ring.isAnimating) {
      _ring.repeat();
    } else if (!widget.spinning && _ring.isAnimating) {
      _ring.stop();
      _ring.value = 0;
    }
  }

  @override
  void dispose() {
    _ring.dispose();
    _idle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.enabled && widget.onPressed != null;
    final auto = widget.autoRemaining;
    return RepaintBoundary(
      child: _button(active, auto),
    );
  }

  Widget _button(bool active, int? auto) {
    return GestureDetector(
      onTapDown: active ? (_) => setState(() => _down = true) : null,
      onTapUp: active ? (_) => setState(() => _down = false) : null,
      onTapCancel: active ? () => setState(() => _down = false) : null,
      onTap: active
          ? () {
              AudioManager.instance.click();
              Haptics.medium();
              widget.onPressed!();
            }
          : null,
      child: AnimatedBuilder(
        animation: Listenable.merge([_ring, _idle]),
        builder: (context, _) {
          final breathe = widget.spinning ? 1.0 : 1 + _idle.value * 0.025;
          return Transform.scale(
            scale: (_down ? 0.94 : 1.0) * breathe,
            child: SizedBox(
              width: widget.size,
              height: widget.size,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CustomPaint(
                    size: Size.square(widget.size),
                    painter: _RingPainter(
                      turn: _ring.value,
                      spinning: widget.spinning,
                      active: active,
                    ),
                  ),
                  Container(
                    width: widget.size * 0.74,
                    height: widget.size * 0.74,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: widget.spinning
                          ? Palette.dangerGradient
                          : (active ? Palette.goldGradient : Palette.emberGradient),
                      boxShadow: [
                        BoxShadow(
                          color: (widget.spinning ? Palette.danger : Palette.gold)
                              .withValues(alpha: active ? 0.5 : 0.15),
                          blurRadius: 22,
                        ),
                      ],
                      border: Border.all(
                        color: widget.spinning
                            ? const Color(0xFF6E0B1A)
                            : const Color(0xFF7A4400),
                        width: 2,
                      ),
                    ),
                    child: Center(
                      child: Opacity(
                        opacity: active ? 1 : 0.5,
                        child: widget.spinning
                            ? Icon(
                                Icons.stop_rounded,
                                size: widget.size * 0.34,
                                color: Colors.white,
                              )
                            : Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.autorenew_rounded,
                                    size: widget.size * 0.28,
                                    color: const Color(0xFF3B2100),
                                  ),
                                  Text(
                                    auto != null ? '$auto' : 'SPIN',
                                    style: AppText.title(
                                      widget.size * 0.155,
                                      color: const Color(0xFF3B2100),
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.turn, required this.spinning, required this.active});

  final double turn;
  final bool spinning;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - 3;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..color = Palette.emberDeep.withValues(alpha: 0.7),
    );

    final sweepPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: 0,
        endAngle: 2 * pi,
        transform: GradientRotation(turn * 2 * pi),
        colors: [
          Palette.emberLight.withValues(alpha: 0.0),
          Palette.emberLight,
          Palette.goldLight,
          Palette.emberLight.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.35, 0.55, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius));

    if (spinning) {
      canvas.drawCircle(center, radius, sweepPaint);
    } else if (active) {
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..color = Palette.gold.withValues(alpha: 0.75),
      );
    }

    // Tick marks around the rim.
    final tick = Paint()
      ..strokeWidth = 2
      ..color = Palette.emberLight.withValues(alpha: 0.35);
    for (var i = 0; i < 24; i++) {
      final a = i / 24 * 2 * pi;
      final p1 = center + Offset(cos(a), sin(a)) * (radius - 8);
      final p2 = center + Offset(cos(a), sin(a)) * (radius - 4);
      canvas.drawLine(p1, p2, tick);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.turn != turn || old.spinning != spinning || old.active != active;
}
