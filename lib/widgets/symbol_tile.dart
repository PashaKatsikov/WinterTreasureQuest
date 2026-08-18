import 'package:flutter/material.dart';

import '../core/palette.dart';
import '../game/symbols.dart';

/// One reel cell. [highlight] drives the win pulse, [dim] fades cells that are
/// not part of the current winning line.
class SymbolTile extends StatelessWidget {
  const SymbolTile({
    super.key,
    required this.symbol,
    this.highlight = 0,
    this.dim = false,
    this.electrified = 0,
  });

  final GameSymbol symbol;

  /// 0..1 pulse amount for winning cells.
  final double highlight;
  final bool dim;

  /// 0..1 Zeus Strike flash for cells the lightning turned wild.
  final double electrified;

  @override
  Widget build(BuildContext context) {
    final glow = symbol.tint;
    final scale = 1.0 + highlight * 0.14 + electrified * 0.1;

    return LayoutBuilder(
      builder: (context, constraints) {
        final side = constraints.biggest.shortestSide;
        return Center(
          child: Transform.scale(
            scale: scale,
            child: SizedBox(
              width: constraints.maxWidth,
              height: constraints.maxHeight,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // A radial gradient instead of a BoxShadow: same soft halo,
                  // but no per-cell blur pass while the win pulse animates.
                  if (highlight > 0.02 || electrified > 0.02)
                    DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            (electrified > 0.02 ? Palette.goldLight : glow).withValues(
                              alpha: 0.5 * (highlight + electrified).clamp(0, 1),
                            ),
                            (electrified > 0.02 ? Palette.goldLight : glow)
                                .withValues(alpha: 0.0),
                          ],
                          stops: const [0.15, 1.0],
                        ),
                      ),
                    ),
                  Opacity(
                    opacity: dim ? 0.28 : 1.0,
                    child: Padding(
                      padding: EdgeInsets.all(side * 0.045),
                      child: Transform.scale(
                        scale: symbol.scale,
                        child: Image.asset(
                          symbol.asset,
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.medium,
                        ),
                      ),
                    ),
                  ),
                  if (symbol.isScatter && !dim)
                    Positioned(
                      bottom: side * 0.06,
                      child: _ScatterTag(
                        label: symbol.kind == SymbolKind.fishScatter ? 'BONUS' : 'WHEEL',
                        tint: symbol.tint,
                        width: side * 0.7,
                      ),
                    ),
                  if (symbol.isWild && !dim)
                    Positioned(
                      bottom: side * 0.06,
                      child: _ScatterTag(
                        label: 'WILD',
                        tint: Palette.frost,
                        width: side * 0.62,
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ScatterTag extends StatelessWidget {
  const _ScatterTag({required this.label, required this.tint, required this.width});

  final String label;
  final Color tint;
  final double width;

  @override
  Widget build(BuildContext context) {
    final fontSize = (width * 0.185).clamp(6.5, 11.0);
    return Container(
      width: width,
      padding: EdgeInsets.symmetric(vertical: width * 0.035),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(width),
        color: const Color(0xE6030C1C),
        border: Border.all(color: tint.withValues(alpha: 0.85), width: 1),
        boxShadow: [
          BoxShadow(color: tint.withValues(alpha: 0.35), blurRadius: width * 0.14),
        ],
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily: 'Nunito',
          fontWeight: FontWeight.w800,
          fontSize: fontSize,
          height: 1.15,
          letterSpacing: 0.9,
          color: tint,
        ),
      ),
    );
  }
}
