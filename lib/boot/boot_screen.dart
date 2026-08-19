import 'package:flutter/material.dart';

import '../app/relay_theme.dart';
import '../app_assets.dart';
import '../core/app_assets.dart' as game_art;
import '../core/audio_manager.dart';
import '../core/orientation_service.dart';
import '../core/storage.dart';
import '../game/symbols.dart';
import '../main.dart';
import '../relay/core/landing.dart';
import '../relay/relay_coordinator.dart';
import '../relay/stage/offline_stage.dart';
import '../relay/stage/permission_stage.dart';
import '../relay/stage/portal_stage.dart';
import '../notifications/push_bridge.dart';
import '../relay/wire/beacon_keystore.dart';
import '../screens/menu_screen.dart';

// ============================================================
// BOOT SCREEN — the ONLY startup surface
// ============================================================
// One responsibility: show the loading art + progress bar while
// [RelayCoordinator.decide] resolves, then destructure the sealed
// `Landing` type and push exactly one route. This file contains
// zero routing logic beyond `switch (landing)`; everything else
// lives in `relay/`.
//
// On GameLanding this screen ALSO warms the white-game assets in place
// (storage, audio engine, symbol/art precache) so the user sees only
// ONE loading surface end-to-end instead of two. When warmup finishes
// we lock portrait and cross-fade straight into the menu. Portal /
// offline landings go to the relay stages.
// ============================================================

class BootScreen extends StatefulWidget {
  const BootScreen({
    super.key,
    required this.coordinator,
    required this.keystore,
    required this.alerts,
  });

  final RelayCoordinator coordinator;
  final BeaconKeystore keystore;
  final AlertChannel alerts;

  @override
  State<BootScreen> createState() => _BootScreenState();
}

class _BootScreenState extends State<BootScreen>
    with SingleTickerProviderStateMixin {
  static const Duration _dotsPeriod = Duration(milliseconds: 1200);

  // Progress bar budget: the coordinator's callback drives 0..0.45,
  // and the game warmup (only for GameLanding) fills 0.45..1.0.
  static const double _coordinatorSpan = 0.45;

  double _progress = 0.04;
  bool _landed = false;
  bool _warmingGame = false;
  late final AnimationController _dots;

  @override
  void initState() {
    super.initState();
    _dots = AnimationController(vsync: this, duration: _dotsPeriod)..repeat();
    _drive();
  }

  @override
  void dispose() {
    _dots.dispose();
    super.dispose();
  }

  Future<void> _drive() async {
    final Landing outcome =
        await widget.coordinator.decide(onProgress: _liftProgress);
    if (!mounted || _landed) return;
    _landed = true;

    // GameLanding runs the asset warmup in-place; its progress phases
    // end at 1.0 before pushing MenuScreen.
    if (outcome is GameLanding) {
      await _warmGameAndEnterMenu();
      return;
    }

    // Gray users without a network must land on the no-wifi screen
    // immediately. Filling the bar to 100 % first reads as "the app
    // is ready" and is misleading.
    if (outcome is OfflineLanding) {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => _buildOfflineLanding()),
      );
      return;
    }

    // Portal: fill the bar to 100 % (visibly) BEFORE pushing so the
    // user sees a completed load, then the destination.
    _warmingGame = true;
    await _animateProgressTo(1.0);
    if (!mounted) return;

    final Widget next = switch (outcome) {
      GameLanding() => const MenuScreen(),
      PortalLanding(url: final String url) => _buildPortalLanding(url: url),
      OfflineLanding() => _buildOfflineLanding(),
    };
    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => next),
    );
  }

  /// Fills the progress bar to 100 % and gives the user a moment to
  /// register the completion before the next route is pushed.
  ///
  /// The visual smoothing is handled by the AnimatedContainer inside
  /// [_ProgressTrack] (fixed duration matched here). We wait for the
  /// full animation window + a visible hold so completion is never
  /// clipped by an immediate `pushReplacement`.
  Future<void> _animateProgressTo(double target) async {
    if (!mounted) return;
    setState(() => _progress = target.clamp(0.0, 1.0));
    // AnimatedContainer duration (see _ProgressTrack) is 380 ms, plus
    // a deliberate 320 ms "look, it's full" hold before we navigate.
    await Future<void>.delayed(const Duration(milliseconds: 700));
  }

  Future<void> _warmGameAndEnterMenu() async {
    _warmingGame = true;
    await _setProgress(_coordinatorSpan);
    if (!mounted) return;

    await Storage.instance.init();
    if (!mounted) return;
    await _setProgress(0.55);
    if (!mounted) return;

    final game = GameScope.read(context);
    await game.load();
    if (!mounted) return;
    await _setProgress(0.72);
    if (!mounted) return;

    await AudioManager.instance.init();
    if (!mounted) return;
    await _setProgress(0.82);
    if (!mounted) return;

    final List<Future<void>> futures = <Future<void>>[];
    for (final String path in <String>[
      ...game_art.Art.preload,
      ...Symbols.all.map((s) => s.asset),
    ]) {
      futures.add(precacheImage(AssetImage(path), context));
    }
    await Future.wait(futures);
    if (!mounted) return;
    // Smoothly fill the last stretch so the bar visibly reaches 100 %
    // before the route swap.
    await _animateProgressTo(1.0);
    if (!mounted) return;

    await OrientationService.lockPortrait();
    if (!mounted) return;
    AudioManager.instance.play(game_art.Sfx.menuOpen);

    await Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (_, _, _) => const MenuScreen(),
        transitionsBuilder: (_, Animation<double> a, _, Widget child) =>
            FadeTransition(opacity: a, child: child),
      ),
    );
  }

  Future<void> _setProgress(double v) async {
    if (!mounted) return;
    setState(() => _progress = v.clamp(0.0, 1.0));
    // Yield a frame so the bar can animate its AnimatedContainer step.
    await Future<void>.delayed(const Duration(milliseconds: 16));
  }

  Widget _buildPortalLanding({required String url}) {
    if (widget.keystore.shouldInvitePermission) {
      return PermissionStage(
        keystore: widget.keystore,
        alerts: widget.alerts,
        destinationUrl: url,
      );
    }
    return PortalStage(
      url: url,
      keystore: widget.keystore,
      alerts: widget.alerts,
    );
  }

  Widget _buildOfflineLanding() {
    return OfflineStage(
      onRetryBuild: (_) => BootScreen(
        coordinator: widget.coordinator,
        keystore: widget.keystore,
        alerts: widget.alerts,
      ),
    );
  }

  void _liftProgress(double value) {
    if (!mounted || _warmingGame) return;
    setState(() =>
        _progress = value.clamp(0.0, 1.0) * _coordinatorSpan);
  }

  @override
  Widget build(BuildContext context) {
    final bool landscape =
        MediaQuery.of(context).orientation == Orientation.landscape;
    final String bg =
        landscape ? AppAssets.horizontalLoading : AppAssets.verticalLoading;

    return Scaffold(
      backgroundColor: const Color(0xFF0E2238),
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Image.asset(bg, fit: BoxFit.cover),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.center,
                end: Alignment.bottomCenter,
                colors: <Color>[Colors.transparent, Color(0x88000000)],
              ),
            ),
          ),
          // In landscape we disable the left/right safe insets so that a
          // camera cut-out on a device edge does not shift the progress
          // bar toward the middle. Top/bottom safe insets are still
          // respected to keep the label above the gesture area.
          SafeArea(
            left: !landscape,
            right: !landscape,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(34, 0, 34, 46),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: <Widget>[
                  AnimatedBuilder(
                    animation: _dots,
                    builder: (BuildContext context, _) {
                      final int n = (_dots.value * 4).floor() % 4;
                      return Text(
                        'Loading${'.' * n}',
                        style: RelayTheme.titleStyle(size: 24),
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  _ProgressTrack(value: _progress),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressTrack extends StatelessWidget {
  const _ProgressTrack({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        return Container(
          height: 20,
          decoration: BoxDecoration(
            color: const Color(0x55000000),
            borderRadius: BorderRadius.circular(12),
            border:
                Border.all(color: Colors.white.withValues(alpha: 0.8), width: 2),
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 380),
              curve: Curves.easeOutCubic,
              width: c.maxWidth * value.clamp(0.0, 1.0),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: <Color>[Color(0xFF63BEF8), Color(0xFF2E78C9)],
                ),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        );
      },
    );
  }
}
