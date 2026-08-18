import 'package:flutter/material.dart';

import '../game/paylines.dart';
import '../game/slot_engine.dart';

/// Draws the active payline as a glowing polyline through the winning cells.
class PaylineOverlay extends StatelessWidget {
  const PaylineOverlay({
    super.key,
    required this.win,
    required this.pulse,
    required this.reelWidth,
    required this.cellHeight,
    required this.gap,
  });

  final LineWin? win;
  final double pulse;
  final double reelWidth;
  final double cellHeight;
  final double gap;

  @override
  Widget build(BuildContext context) {
    if (win == null) return const SizedBox.shrink();
    return IgnorePointer(
      child: CustomPaint(
        painter: _PaylinePainter(
          win: win!,
          pulse: pulse,
          reelWidth: reelWidth,
          cellHeight: cellHeight,
          gap: gap,
        ),
        size: Size.infinite,
      ),
    );
  }
}

class _PaylinePainter extends CustomPainter {
  _PaylinePainter({
    required this.win,
    required this.pulse,
    required this.reelWidth,
    required this.cellHeight,
    required this.gap,
  });

  final LineWin win;
  final double pulse;
  final double reelWidth;
  final double cellHeight;
  final double gap;

  Offset _center(int reel, int row) => Offset(
    reel * (reelWidth + gap) + reelWidth / 2,
    row * cellHeight + cellHeight / 2,
  );

  @override
  void paint(Canvas canvas, Size size) {
    final rows = Paylines.lines[win.lineIndex];
    final color = Paylines.colorFor(win.lineIndex);
    final points = <Offset>[
      for (var reel = 0; reel < win.positions.length; reel++)
        _center(reel, rows[reel]),
    ];
    if (points.length < 2) return;

    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      path.lineTo(points[i].dx, points[i].dy);
    }

    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 9 + pulse * 4
        ..color = color.withValues(alpha: 0.22 + pulse * 0.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 3.4
        ..color = Color.lerp(color, Colors.white, 0.35 + pulse * 0.3)!,
    );

    // Frame the winning cells so it is obvious which symbols paid.
    final rectPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..color = Color.lerp(color, Colors.white, 0.2)!.withValues(alpha: 0.85);
    for (var reel = 0; reel < win.positions.length; reel++) {
      final c = _center(reel, rows[reel]);
      final inset = cellHeight * 0.06;
      final rect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: c,
          width: reelWidth - inset * 2,
          height: cellHeight - inset * 2,
        ),
        Radius.circular(cellHeight * 0.14),
      );
      canvas.drawRRect(rect, rectPaint);
    }
  }

  @override
  bool shouldRepaint(_PaylinePainter old) =>
      old.win != win || old.pulse != pulse;
}
