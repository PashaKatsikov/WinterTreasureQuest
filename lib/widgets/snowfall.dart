import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Lightweight snow layer: one ticker, one custom painter, no per-flake widgets.
///
/// Flakes are drawn from a single pre-rendered soft dot through [Canvas.drawAtlas],
/// so the whole layer costs one draw call and no blur passes.
class Snowfall extends StatefulWidget {
  const Snowfall({
    super.key,
    this.count = 46,
    this.speed = 1.0,
    this.opacity = 0.75,
    this.drift = 1.0,
  });

  final int count;
  final double speed;
  final double opacity;
  final double drift;

  @override
  State<Snowfall> createState() => _SnowfallState();
}

class _SnowfallState extends State<Snowfall> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  late final List<_Flake> _flakes;
  double _time = 0;
  ui.Image? _sprite;

  @override
  void initState() {
    super.initState();
    final rnd = Random(7);
    _flakes = List.generate(widget.count, (_) => _Flake.random(rnd));
    _ticker = createTicker(_onTick)..start();
    _buildSprite();
  }

  void _onTick(Duration elapsed) {
    setState(() => _time = elapsed.inMicroseconds / 1e6);
  }

  /// Renders the reusable flake: a white core fading into a soft halo.
  Future<void> _buildSprite() async {
    const size = _spriteSize;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    const center = Offset(size / 2, size / 2);
    canvas.drawCircle(
      center,
      size / 2,
      Paint()
        ..shader = ui.Gradient.radial(center, size / 2, [
          const Color(0xFFFFFFFF),
          const Color(0xFFE6F5FF).withValues(alpha: 0.55),
          const Color(0x00E6F5FF),
        ], const [0.0, 0.34, 1.0]),
    );
    final image = await recorder.endRecording().toImage(size.toInt(), size.toInt());
    if (!mounted) {
      image.dispose();
      return;
    }
    setState(() => _sprite = image);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _sprite?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _SnowPainter(
            flakes: _flakes,
            sprite: _sprite,
            time: _time,
            speed: widget.speed,
            opacity: widget.opacity,
            drift: widget.drift,
          ),
          size: Size.infinite,
        ),
      ),
    );
  }
}

const double _spriteSize = 48;

class _Flake {
  _Flake({
    required this.x,
    required this.phase,
    required this.radius,
    required this.fallSpeed,
    required this.swayAmp,
    required this.swaySpeed,
    required this.alpha,
  });

  final double x;
  final double phase;
  final double radius;
  final double fallSpeed;
  final double swayAmp;
  final double swaySpeed;
  final double alpha;

  factory _Flake.random(Random r) => _Flake(
    x: r.nextDouble(),
    phase: r.nextDouble(),
    radius: 1.6 + r.nextDouble() * 3.4,
    fallSpeed: 0.028 + r.nextDouble() * 0.062,
    swayAmp: 6 + r.nextDouble() * 22,
    swaySpeed: 0.35 + r.nextDouble() * 0.9,
    alpha: 0.35 + r.nextDouble() * 0.65,
  );
}

class _SnowPainter extends CustomPainter {
  _SnowPainter({
    required this.flakes,
    required this.sprite,
    required this.time,
    required this.speed,
    required this.opacity,
    required this.drift,
  });

  final List<_Flake> flakes;
  final ui.Image? sprite;
  final double time;
  final double speed;
  final double opacity;
  final double drift;

  @override
  void paint(Canvas canvas, Size size) {
    final image = sprite;
    final transforms = <ui.RSTransform>[];
    final rects = <Rect>[];
    final colors = <Color>[];
    final fallback = image == null ? (Paint()..style = PaintingStyle.fill) : null;

    for (final f in flakes) {
      final progress = (f.phase + time * f.fallSpeed * speed) % 1.0;
      final y = progress * (size.height + 40) - 20;
      final sway = sin((time * f.swaySpeed + f.phase * 6.28)) * f.swayAmp * drift;
      final x = f.x * size.width + sway;
      // Fade in and out at the edges so flakes never pop.
      final edgeFade = (min(progress, 1 - progress) * 8).clamp(0.0, 1.0);
      final alpha = f.alpha * opacity * edgeFade;
      if (alpha <= 0.02) continue;

      if (image == null) {
        canvas.drawCircle(
          Offset(x, y),
          f.radius,
          fallback!..color = Colors.white.withValues(alpha: alpha),
        );
        continue;
      }
      final diameter = f.radius * 3.4;
      transforms.add(
        ui.RSTransform.fromComponents(
          rotation: 0,
          scale: diameter / _spriteSize,
          anchorX: _spriteSize / 2,
          anchorY: _spriteSize / 2,
          translateX: x,
          translateY: y,
        ),
      );
      rects.add(const Rect.fromLTWH(0, 0, _spriteSize, _spriteSize));
      colors.add(Colors.white.withValues(alpha: alpha));
    }

    if (image != null && transforms.isNotEmpty) {
      canvas.drawAtlas(
        image,
        transforms,
        rects,
        colors,
        BlendMode.modulate,
        null,
        Paint(),
      );
    }
  }

  @override
  bool shouldRepaint(_SnowPainter old) =>
      old.time != time || old.sprite != sprite;
}
