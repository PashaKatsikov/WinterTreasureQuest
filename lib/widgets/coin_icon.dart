import 'dart:math';

import 'package:flutter/material.dart';

/// Hand-painted lightning coin. Painted rather than bitmapped so it stays
/// razor sharp from the 14px HUD chip up to the 120px reward burst.
class CoinIcon extends StatelessWidget {
  const CoinIcon({super.key, this.size = 20, this.shine = 0.0});

  final double size;

  /// 0..1 sweep position of the specular highlight.
  final double shine;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _CoinPainter(shine: shine)),
    );
  }
}

/// Coin with a slow rotating gleam, used for reward popups.
class AnimatedCoinIcon extends StatefulWidget {
  const AnimatedCoinIcon({super.key, this.size = 48});

  final double size;

  @override
  State<AnimatedCoinIcon> createState() => _AnimatedCoinIconState();
}

class _AnimatedCoinIconState extends State<AnimatedCoinIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, _) => CoinIcon(size: widget.size, shine: _c.value),
      ),
    );
  }
}

class _CoinPainter extends CustomPainter {
  _CoinPainter({required this.shine});

  final double shine;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final center = Offset(r, r);

    canvas.drawCircle(
      center,
      r,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.35, -0.45),
          radius: 1.05,
          colors: [Color(0xFFFFF6D0), Color(0xFFFFC738), Color(0xFFB86A05)],
          stops: [0.0, 0.55, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: r)),
    );

    canvas.drawCircle(
      center,
      r * 0.99,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(1.0, r * 0.09)
        ..color = const Color(0xFF8A4B00).withValues(alpha: 0.75),
    );

    canvas.drawCircle(
      center,
      r * 0.76,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(0.8, r * 0.07)
        ..color = const Color(0xFFFFE9A3).withValues(alpha: 0.9),
    );

    // Lightning bolt, matching the app icon's motif.
    final bolt = Path();
    final w = r * 2;
    void move(double fx, double fy) => bolt.moveTo(fx * w, fy * w);
    void line(double fx, double fy) => bolt.lineTo(fx * w, fy * w);
    move(0.565, 0.20);
    line(0.355, 0.545);
    line(0.485, 0.545);
    line(0.415, 0.805);
    line(0.655, 0.435);
    line(0.515, 0.435);
    line(0.605, 0.20);
    bolt.close();

    canvas.drawPath(
      bolt,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFFDF2), Color(0xFFFFDE7A)],
        ).createShader(Rect.fromCircle(center: center, radius: r)),
    );
    canvas.drawPath(
      bolt,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(0.6, r * 0.05)
        ..color = const Color(0xFF9A5A00).withValues(alpha: 0.6),
    );

    if (shine > 0) {
      final angle = shine * 2 * pi;
      final gleam = Offset(
        r + cos(angle) * r * 0.45,
        r + sin(angle) * r * 0.45,
      );
      canvas.save();
      canvas.clipPath(Path()..addOval(Rect.fromCircle(center: center, radius: r)));
      canvas.drawCircle(
        gleam,
        r * 0.42,
        Paint()
          ..shader = RadialGradient(
            colors: [
              Colors.white.withValues(alpha: 0.55),
              Colors.white.withValues(alpha: 0.0),
            ],
          ).createShader(Rect.fromCircle(center: gleam, radius: r * 0.42)),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_CoinPainter old) => old.shine != shine;
}
