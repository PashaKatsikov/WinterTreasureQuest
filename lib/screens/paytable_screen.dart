import 'package:flutter/material.dart';

import '../core/app_assets.dart';
import '../core/app_text.dart';
import '../core/formatting.dart';
import '../core/palette.dart';
import '../game/fishing_engine.dart';
import '../game/paylines.dart';
import '../game/symbols.dart';
import '../game/wheel_engine.dart';
import '../main.dart';
import '../widgets/frost_panel.dart';

class PaytableScreen extends StatelessWidget {
  const PaytableScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final game = GameScope.of(context);
    final lineBet = game.bet / Paylines.count;

    return Scaffold(
      body: FrostScaffold(
        title: 'Paytable',
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 28),
          children: [
            FrostPanel(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Values are per line bet. Your total bet of '
                      '${formatExact(game.bet)} is spread over '
                      '${Paylines.count} lines, so one line bet is '
                      '${lineBet.toStringAsFixed(lineBet % 1 == 0 ? 0 : 2)}.',
                      style: AppText.copy(12),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const SectionTitle('Special symbols'),
            const SizedBox(height: 10),
            _SpecialRow(
              symbol: Symbols.wild,
              title: 'JOKER WILD',
              art: Art.jokerFront,
              body: 'Lands on reels 2, 3 and 4 and stands in for any paying '
                  'symbol. Also pays on its own: '
                  '${Symbols.wild.pays.join(' / ')} for 3 / 4 / 5.',
            ),
            _SpecialRow(
              symbol: Symbols.fish,
              title: 'GOLDEN FISH - BONUS',
              body: '3 or more anywhere start the Ice Fishing Bonus with '
                  '${FishingEngine.castsPerBonus} casts. Scatter pay: '
                  '3 = 1x, 4 = 4x, 5 = 15x total bet.',
            ),
            _SpecialRow(
              symbol: Symbols.wheel,
              title: 'TREASURE WHEEL',
              body: '3 or more anywhere award '
                  '${WheelEngine.spinsFor(3)}-${WheelEngine.spinsFor(5)} wheel '
                  'spins for coin prizes and the four jackpots.',
            ),
            const SizedBox(height: 10),
            _ZeusRow(),
            const SizedBox(height: 18),
            const SectionTitle('Symbol pays'),
            const SizedBox(height: 8),
            Row(
              children: [
                const SizedBox(width: 62),
                Expanded(child: _head('3x')),
                Expanded(child: _head('4x')),
                Expanded(child: _head('5x')),
              ],
            ),
            const SizedBox(height: 4),
            for (final s in Symbols.paying.reversed)
              _PayRow(symbol: s, lineBet: lineBet),
            const SizedBox(height: 18),
            const SectionTitle('Jackpots'),
            const SizedBox(height: 10),
            for (final info in JackpotInfo.all)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: FrostPanel(
                  accent: info.tint,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Row(
                    children: [
                      Image.asset(info.badge, height: 46),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${info.label} JACKPOT',
                              style: AppText.title(15, color: info.tint),
                            ),
                            Text(
                              'Grows with every spin - won on the Treasure Wheel.',
                              style: AppText.copy(11),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        formatCoins(game.jackpot(info.tier)),
                        style: AppText.number(16),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 18),
            const SectionTitle('${Paylines.count} paylines'),
            const SizedBox(height: 10),
            const _PaylineGrid(),
            const SizedBox(height: 18),
            const SectionTitle('Rules'),
            const SizedBox(height: 8),
            FrostPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _rule('Wins pay from the leftmost reel to the right on a payline.'),
                  _rule('Only the highest win is paid on each payline.'),
                  _rule('Scatter symbols pay anywhere on the reels.'),
                  _rule('All wins are added to the balance at the end of a spin.'),
                  _rule('Malfunction voids all pays and plays.'),
                  _rule(
                    'This game is for entertainment only. Coins have no real '
                    'world value and cannot be exchanged for money or prizes.',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: Text(
                'Theoretical return to player: 94.3%',
                style: AppText.copy(11, color: Palette.textMuted),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _head(String text) => Text(
    text,
    textAlign: TextAlign.center,
    style: AppText.label(11, color: Palette.textMuted, spacing: 1.2),
  );

  Widget _rule(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 5, right: 8),
          child: Icon(Icons.ac_unit_rounded, size: 10, color: Palette.cyan),
        ),
        Expanded(child: Text(text, style: AppText.copy(11.5))),
      ],
    ),
  );
}

class _PayRow extends StatelessWidget {
  const _PayRow({required this.symbol, required this.lineBet});

  final GameSymbol symbol;
  final double lineBet;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: FrostPanel(
        accent: symbol.tint,
        glow: false,
        radius: 14,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          children: [
            SizedBox(
              width: 46,
              height: 46,
              child: Image.asset(symbol.asset, fit: BoxFit.contain),
            ),
            const SizedBox(width: 8),
            for (var i = 0; i < 3; i++)
              Expanded(
                child: Column(
                  children: [
                    Text(
                      '${symbol.pays[i]}',
                      style: AppText.number(
                        15,
                        color: i == 2 ? Palette.goldLight : Palette.frost,
                      ),
                    ),
                    Text(
                      formatCoins(symbol.pays[i] * lineBet),
                      style: AppText.copy(9.5, color: Palette.textMuted),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SpecialRow extends StatelessWidget {
  const _SpecialRow({
    required this.symbol,
    required this.title,
    required this.body,
    this.art,
  });

  final GameSymbol symbol;
  final String title;
  final String body;

  /// Optional bigger character art shown instead of the plain reel icon
  /// (e.g. the full Joker illustration rather than just his head).
  final String? art;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: FrostPanel(
        accent: symbol.tint,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (art == null)
              SizedBox(
                width: 58,
                height: 58,
                child: Image.asset(symbol.asset, fit: BoxFit.contain),
              )
            else
              SizedBox(height: 68, child: Image.asset(art!, fit: BoxFit.contain)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppText.title(14, color: symbol.tint)),
                  const SizedBox(height: 3),
                  Text(body, style: AppText.copy(11.5)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ZeusRow extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return FrostPanel(
      accent: Palette.goldLight,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(height: 68, child: Image.asset(Art.zeusFront, fit: BoxFit.contain)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('ZEUS STRIKE', style: AppText.title(14, color: Palette.goldLight)),
                const SizedBox(height: 3),
                Text(
                  'Zeus can hurl lightning at a losing spin, turning 2-4 random '
                  'symbols into wilds and re-evaluating every payline.',
                  style: AppText.copy(11.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PaylineGrid extends StatelessWidget {
  const _PaylineGrid();

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        childAspectRatio: 1.06,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
      ),
      itemCount: Paylines.count,
      itemBuilder: (context, index) => _PaylineChip(index: index),
    );
  }
}

class _PaylineChip extends StatelessWidget {
  const _PaylineChip({required this.index});

  final int index;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: Palette.panel.withValues(alpha: 0.85),
        border: Border.all(color: Palette.frame),
      ),
      child: Column(
        children: [
          Text(
            'LINE ${index + 1}',
            style: AppText.label(8, color: Palette.textMuted, spacing: 1),
          ),
          const SizedBox(height: 3),
          Expanded(
            child: CustomPaint(
              size: Size.infinite,
              painter: _MiniLinePainter(index: index),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniLinePainter extends CustomPainter {
  _MiniLinePainter({required this.index});

  final int index;

  @override
  void paint(Canvas canvas, Size size) {
    final rows = Paylines.lines[index];
    final cw = size.width / Paylines.reels;
    final ch = size.height / Paylines.rows;
    final dot = Paint()..color = Palette.frame.withValues(alpha: 0.9);
    for (var r = 0; r < Paylines.reels; r++) {
      for (var row = 0; row < Paylines.rows; row++) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(r * cw + 1, row * ch + 1, cw - 2, ch - 2),
            const Radius.circular(2),
          ),
          dot,
        );
      }
    }
    final color = Paylines.colorFor(index);
    final path = Path();
    for (var r = 0; r < Paylines.reels; r++) {
      final p = Offset(r * cw + cw / 2, rows[r] * ch + ch / 2);
      if (r == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(r * cw + 1, rows[r] * ch + 1, cw - 2, ch - 2),
          const Radius.circular(2),
        ),
        Paint()..color = color.withValues(alpha: 0.45),
      );
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_MiniLinePainter old) => old.index != index;
}
