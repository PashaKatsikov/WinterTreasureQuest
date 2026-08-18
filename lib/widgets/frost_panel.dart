import 'package:flutter/material.dart';

import '../core/app_assets.dart';
import '../core/app_text.dart';
import '../core/palette.dart';
import 'snowfall.dart';

/// Icy glass panel used for every dialog, list row and HUD block.
class FrostPanel extends StatelessWidget {
  const FrostPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 20,
    this.accent = Palette.cyan,
    this.glow = true,
    this.opaque = false,
  });

  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final Color accent;
  final bool glow;
  final bool opaque;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: opaque
              ? const [Color(0xFF10254B), Color(0xFF071630)]
              : [
                  Palette.panelSoft.withValues(alpha: 0.92),
                  Palette.panel.withValues(alpha: 0.96),
                ],
        ),
        border: Border.all(color: accent.withValues(alpha: 0.42), width: 1.4),
        boxShadow: [
          if (glow)
            BoxShadow(
              color: accent.withValues(alpha: 0.18),
              blurRadius: 22,
              spreadRadius: -4,
            ),
          const BoxShadow(
            color: Color(0x88000B18),
            offset: Offset(0, 6),
            blurRadius: 14,
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Centred frosted card for modal routes.
///
/// The [Material] ancestor matters: without it every `Text` inside a dialog
/// route falls back to the framework's underlined debug style.
class FrostDialog extends StatelessWidget {
  const FrostDialog({
    super.key,
    required this.child,
    this.accent = Palette.gold,
    this.padding = const EdgeInsets.fromLTRB(22, 24, 22, 18),
    this.maxWidth = 400,
  });

  final Widget child;
  final Color accent;
  final EdgeInsets padding;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: SingleChildScrollView(
              child: FrostPanel(accent: accent, padding: padding, child: child),
            ),
          ),
        ),
      ),
    );
  }
}

/// Section heading with a gold rule on either side.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.size = 15});

  final String text;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: _rule(true)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            text.toUpperCase(),
            style: AppText.label(size, color: Palette.goldLight, spacing: 1.6),
          ),
        ),
        Expanded(child: _rule(false)),
      ],
    );
  }

  Widget _rule(bool leading) => Container(
    height: 1.4,
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: leading ? Alignment.centerLeft : Alignment.centerRight,
        end: leading ? Alignment.centerRight : Alignment.centerLeft,
        colors: [Palette.gold.withValues(alpha: 0.0), Palette.gold.withValues(alpha: 0.7)],
      ),
    ),
  );
}

/// Full-screen frosted scaffold shared by every menu page.
class FrostScaffold extends StatelessWidget {
  const FrostScaffold({
    super.key,
    required this.title,
    required this.child,
    this.actions = const [],
    this.onBack,
  });

  final String title;
  final Widget child;
  final List<Widget> actions;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          Art.bgDeep,
          fit: BoxFit.cover,
          repeat: ImageRepeat.repeat,
          filterQuality: FilterQuality.low,
        ),
        const DecoratedBox(decoration: BoxDecoration(gradient: Palette.skyGradient)),
        const Snowfall(count: 22, opacity: 0.32, speed: 0.65),
        _content(context),
      ],
    );
  }

  Widget _content(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
            child: Row(
              children: [
                _BackChip(onTap: onBack ?? () => Navigator.of(context).maybePop()),
                Expanded(
                  child: Text(
                    title.toUpperCase(),
                    textAlign: TextAlign.center,
                    style: AppText.title(
                      20,
                      color: Palette.goldLight,
                    ).copyWith(shadows: AppText.glow(Palette.gold, blur: 14, opacity: 0.5)),
                  ),
                ),
                SizedBox(
                  width: 44,
                  child: Row(mainAxisAlignment: MainAxisAlignment.end, children: actions),
                ),
              ],
            ),
          ),
          Container(
            height: 1,
            margin: const EdgeInsets.only(bottom: 4),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Palette.cyan.withValues(alpha: 0.0),
                  Palette.cyan.withValues(alpha: 0.35),
                  Palette.cyan.withValues(alpha: 0.0),
                ],
              ),
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _BackChip extends StatelessWidget {
  const _BackChip({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 40,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: Palette.panel.withValues(alpha: 0.85),
          border: Border.all(color: Palette.cyan.withValues(alpha: 0.4)),
        ),
        child: const Icon(Icons.chevron_left_rounded, color: Palette.frost, size: 28),
      ),
    );
  }
}
