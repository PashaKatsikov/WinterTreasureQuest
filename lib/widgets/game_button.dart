import 'package:flutter/material.dart';

import '../core/app_text.dart';
import '../core/audio_manager.dart';
import '../core/haptics.dart';
import '../core/palette.dart';

enum ButtonStyleKind { gold, ice, danger, green, ghost, ember }

/// Chunky arcade button: gradient face, dark bevel, press-down animation and
/// automatic click sound plus haptic tick.
class GameButton extends StatefulWidget {
  const GameButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.kind = ButtonStyleKind.gold,
    this.height = 56,
    this.width,
    this.fontSize = 18,
    this.enabled = true,
    this.silent = false,
    this.badge,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final ButtonStyleKind kind;
  final double height;
  final double? width;
  final double fontSize;
  final bool enabled;
  final bool silent;
  final Widget? badge;

  @override
  State<GameButton> createState() => _GameButtonState();
}

class _GameButtonState extends State<GameButton> {
  bool _down = false;

  bool get _active => widget.enabled && widget.onPressed != null;

  Gradient get _gradient => switch (widget.kind) {
    ButtonStyleKind.gold => Palette.goldGradient,
    ButtonStyleKind.ice => Palette.iceGradient,
    ButtonStyleKind.danger => Palette.dangerGradient,
    ButtonStyleKind.green => Palette.greenGradient,
    ButtonStyleKind.ghost => const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF1C3B6E), Color(0xFF0C1F3F)],
    ),
    ButtonStyleKind.ember => Palette.emberGradient,
  };

  Color get _textColor => switch (widget.kind) {
    ButtonStyleKind.gold => const Color(0xFF3B2100),
    ButtonStyleKind.ice => const Color(0xFF07304F),
    ButtonStyleKind.danger => Colors.white,
    ButtonStyleKind.green => const Color(0xFF063A1D),
    ButtonStyleKind.ghost => Palette.frost,
    ButtonStyleKind.ember => Palette.frost,
  };

  Color get _rim => switch (widget.kind) {
    ButtonStyleKind.gold => const Color(0xFF7A4400),
    ButtonStyleKind.ice => const Color(0xFF0A4F7D),
    ButtonStyleKind.danger => const Color(0xFF6E0B1A),
    ButtonStyleKind.green => const Color(0xFF0A5A2E),
    ButtonStyleKind.ghost => const Color(0xFF2E5B9C),
    ButtonStyleKind.ember => Palette.emberDeep,
  };

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(widget.height * 0.32);
    return Semantics(
      button: true,
      label: widget.label,
      child: GestureDetector(
        onTapDown: _active ? (_) => setState(() => _down = true) : null,
        onTapUp: _active ? (_) => setState(() => _down = false) : null,
        onTapCancel: _active ? () => setState(() => _down = false) : null,
        onTap: _active
            ? () {
                if (!widget.silent) AudioManager.instance.click();
                Haptics.tap();
                widget.onPressed!();
              }
            : null,
        child: AnimatedScale(
          scale: _down ? 0.955 : 1.0,
          duration: const Duration(milliseconds: 90),
          child: Opacity(
            opacity: _active ? 1 : 0.45,
            child: Container(
              width: widget.width,
              height: widget.height,
              decoration: BoxDecoration(
                borderRadius: radius,
                gradient: _gradient,
                border: Border.all(color: _rim, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: _rim.withValues(alpha: 0.65),
                    offset: Offset(0, _down ? 1 : 4),
                    blurRadius: _down ? 3 : 8,
                  ),
                  if (_active && widget.kind != ButtonStyleKind.ghost)
                    BoxShadow(
                      color: _gradient.colors[1].withValues(alpha: 0.35),
                      blurRadius: 16,
                      spreadRadius: -2,
                    ),
                ],
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned(
                    top: 3,
                    left: 8,
                    right: 8,
                    height: widget.height * 0.28,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(widget.height * 0.2),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.white.withValues(alpha: 0.45),
                            Colors.white.withValues(alpha: 0.0),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (widget.icon != null) ...[
                          Icon(widget.icon, size: widget.fontSize + 4, color: _textColor),
                          const SizedBox(width: 8),
                        ],
                        Flexible(
                          child: Text(
                            widget.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: AppText.title(widget.fontSize, color: _textColor),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (widget.badge != null)
                    Positioned(top: -2, right: -2, child: widget.badge!),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Circular icon button used for the HUD row (menu, info, sound, autoplay).
class RoundIconButton extends StatefulWidget {
  const RoundIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.size = 46,
    this.tint = Palette.cyan,
    this.active = false,
    this.badgeCount = 0,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final double size;
  final Color tint;
  final bool active;
  final int badgeCount;
  final String? tooltip;

  @override
  State<RoundIconButton> createState() => _RoundIconButtonState();
}

class _RoundIconButtonState extends State<RoundIconButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    return GestureDetector(
      onTapDown: enabled ? (_) => setState(() => _down = true) : null,
      onTapUp: enabled ? (_) => setState(() => _down = false) : null,
      onTapCancel: enabled ? () => setState(() => _down = false) : null,
      onTap: enabled
          ? () {
              AudioManager.instance.click();
              Haptics.tap();
              widget.onPressed!();
            }
          : null,
      child: AnimatedScale(
        scale: _down ? 0.92 : 1.0,
        duration: const Duration(milliseconds: 90),
        child: Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: widget.active
                  ? [widget.tint.withValues(alpha: 0.95), widget.tint.withValues(alpha: 0.45)]
                  : const [Color(0xFF1A3866), Color(0xFF0A1B38)],
            ),
            border: Border.all(
              color: widget.active ? Palette.frost : widget.tint.withValues(alpha: 0.55),
              width: 1.6,
            ),
            boxShadow: [
              BoxShadow(
                color: widget.tint.withValues(alpha: widget.active ? 0.55 : 0.22),
                blurRadius: widget.active ? 16 : 8,
              ),
            ],
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(
                widget.icon,
                size: widget.size * 0.5,
                color: widget.active ? const Color(0xFF06263F) : Palette.frost,
              ),
              if (widget.badgeCount > 0)
                Positioned(
                  top: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                      color: Palette.danger,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Palette.frost, width: 1),
                    ),
                    child: Text(
                      '${widget.badgeCount}',
                      style: AppText.label(9, color: Colors.white, spacing: 0),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
