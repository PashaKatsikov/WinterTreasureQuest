import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../core/app_assets.dart';
import '../core/app_text.dart';
import '../core/audio_manager.dart';
import '../core/orientation_service.dart';
import '../core/palette.dart';
import '../core/storage.dart';
import '../game/symbols.dart';
import '../main.dart';
import '../widgets/snowfall.dart';
import 'menu_screen.dart';

/// Boot screen. Renders the supplied portrait *and* landscape artwork, then
/// locks the device to portrait and boots straight into the menu once
/// everything is warmed up - no tap required.
class LoadingScreen extends StatefulWidget {
  const LoadingScreen({super.key});

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen> {
  double _progress = 0;
  bool _ready = false;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // Smooth visual progress independent of how fast the real work finishes.
    _tick = Timer.periodic(const Duration(milliseconds: 60), (_) {
      if (!mounted) return;
      setState(() {
        final target = _ready ? 1.0 : 0.92;
        _progress = min(target, _progress + (target - _progress) * 0.06 + 0.004);
      });
    });
    _boot();
  }

  Future<void> _boot() async {
    await Storage.instance.init();
    if (!mounted) return;
    await GameScope.read(context).load();
    await AudioManager.instance.init();
    if (!mounted) return;

    // Decode every image the game needs up front so the first spin and the
    // first bonus never hitch.
    final futures = <Future<void>>[];
    for (final path in [
      ...Art.preload,
      ...Symbols.all.map((s) => s.asset),
    ]) {
      futures.add(precacheImage(AssetImage(path), context));
    }
    await Future.wait(futures);
    // Keep the splash on screen long enough to read, even on a fast device.
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
    setState(() => _ready = true);
    // No manual "tap to start" - the game boots straight into the menu once
    // the progress bar visually reaches 100%.
    unawaited(_waitAndEnter());
  }

  Future<void> _waitAndEnter() async {
    while (mounted && _progress < 0.999) {
      await Future<void>.delayed(const Duration(milliseconds: 40));
    }
    if (!mounted) return;
    await _enter();
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _enter() async {
    await OrientationService.lockPortrait();
    if (!mounted) return;
    AudioManager.instance.play(Sfx.menuOpen);
    await Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (_, _, _) => const MenuScreen(),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isPortrait =
        MediaQuery.orientationOf(context) == Orientation.portrait;
    final size = MediaQuery.sizeOf(context);
    final short = size.shortestSide;

    return Scaffold(
      backgroundColor: Palette.abyss,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Both artworks are bundled; pick the one matching the device.
          Image.asset(
            isPortrait ? Art.loadingPortrait : Art.loadingLandscape,
            fit: BoxFit.cover,
            filterQuality: FilterQuality.medium,
          ),
          const Snowfall(count: 60, speed: 1.15, opacity: 0.85),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.transparent,
                  Palette.abyss.withValues(alpha: 0.35),
                  Palette.abyss.withValues(alpha: 0.9),
                ],
                stops: const [0.45, 0.72, 1.0],
              ),
            ),
          ),
          // Fixed padding instead of SafeArea: the loading art already fills
          // the whole display and system insets shifted the bar off-center.
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: short * 0.09,
              vertical: 18,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                _ProgressBar(
                  progress: _progress,
                  width: isPortrait ? size.width * 0.8 : size.width * 0.5,
                ),
                const SizedBox(height: 12),
                _LoadingLabel(style: AppText.label(13, color: Palette.ice, spacing: 1.6)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "Loading" with three dots that pulse one after another. The dot slots stay
/// reserved at all times so the word never shifts as they fade in and out.
class _LoadingLabel extends StatefulWidget {
  const _LoadingLabel({required this.style});

  final TextStyle style;

  @override
  State<_LoadingLabel> createState() => _LoadingLabelState();
}

class _LoadingLabelState extends State<_LoadingLabel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  double _dotOpacity(double t, int index) {
    final phase = (t + index / 3) % 1.0;
    final bump = sin(pi * phase).clamp(0.0, 1.0);
    return 0.2 + 0.8 * bump * bump;
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Loading', style: widget.style),
        AnimatedBuilder(
          animation: _c,
          builder: (_, _) => Row(
            children: [
              for (var i = 0; i < 3; i++)
                Opacity(
                  opacity: _dotOpacity(_c.value, i),
                  child: Text('.', style: widget.style),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.progress, required this.width});

  final double progress;
  final double width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Column(
        children: [
          Container(
            height: 16,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              color: Palette.abyss.withValues(alpha: 0.75),
              border: Border.all(color: Palette.cyan.withValues(alpha: 0.55), width: 1.4),
              boxShadow: [
                BoxShadow(color: Palette.cyan.withValues(alpha: 0.22), blurRadius: 12),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(2.5),
              child: Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: progress.clamp(0.02, 1.0),
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      gradient: Palette.iceGradient,
                      boxShadow: [
                        BoxShadow(
                          color: Palette.cyan.withValues(alpha: 0.6),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${(progress * 100).round()}%',
            style: AppText.number(13, color: Palette.frost),
          ),
        ],
      ),
    );
  }
}
