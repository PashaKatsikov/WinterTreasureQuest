import 'package:flutter/material.dart';

/// Visual variant for [RelayPillButton].
enum RelayPillTone {
  /// Primary CTA — saturated sky-blue gradient (Accept).
  primary,
  /// Secondary action — translucent white fill (Skip).
  ghost,
}

/// Shared button styling for the relay (gray) screens. Intentionally
/// distinct from the native game's wooden buttons: a frosted pill with
/// a press-scale reaction. Two tones — the primary CTA and a translucent
/// ghost variant used for Skip.
class RelayPillButton extends StatefulWidget {
  const RelayPillButton({
    super.key,
    required this.label,
    required this.onTap,
    this.compact = false,
    this.width,
    this.tone = RelayPillTone.primary,
  });

  final String label;
  final VoidCallback onTap;
  final bool compact;
  final double? width;
  final RelayPillTone tone;

  @override
  State<RelayPillButton> createState() => _RelayPillButtonState();
}

class _RelayPillButtonState extends State<RelayPillButton> {
  double _scale = 1.0;

  @override
  Widget build(BuildContext context) {
    final bool primary = widget.tone == RelayPillTone.primary;
    final Gradient fill = primary
        ? const LinearGradient(
            colors: <Color>[Color(0xFF63BEF8), Color(0xFF2E78C9)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          )
        : LinearGradient(
            colors: <Color>[
              Colors.white.withValues(alpha: 0.28),
              Colors.white.withValues(alpha: 0.12),
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          );
    final Color shadowColor = primary
        ? const Color(0xFF1B4F86).withValues(alpha: 0.55)
        : Colors.white.withValues(alpha: 0.18);

    return GestureDetector(
      onTapDown: (_) => setState(() => _scale = 0.95),
      onTapCancel: () => setState(() => _scale = 1.0),
      onTapUp: (_) {
        setState(() => _scale = 1.0);
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _scale,
        duration: const Duration(milliseconds: 90),
        child: Container(
          width: widget.width,
          padding: EdgeInsets.symmetric(
            horizontal: 28,
            vertical: widget.compact ? 12 : 17,
          ),
          decoration: BoxDecoration(
            gradient: fill,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: 0.7), width: 2),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: shadowColor,
                offset: const Offset(0, 5),
                blurRadius: 0,
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.25),
                offset: const Offset(0, 4),
                blurRadius: 10,
              ),
            ],
          ),
          child: Center(
            child: Text(
              widget.label,
              style: TextStyle(
                color: Colors.white,
                fontSize: widget.compact ? 16 : 19,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.4,
                shadows: const <Shadow>[
                  Shadow(color: Color(0x66000000), offset: Offset(0, 2), blurRadius: 3),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

