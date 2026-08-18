import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/app_assets.dart';
import '../core/app_text.dart';
import '../core/audio_manager.dart';
import '../core/formatting.dart';
import '../core/haptics.dart';
import '../core/palette.dart';
import '../game/fishing_engine.dart';
import '../main.dart';
import '../widgets/coin_icon.dart';
import '../widgets/frost_panel.dart';
import '../widgets/game_button.dart';
import '../widgets/snowfall.dart';

enum CastState { ready, casting, reeling, cashed, snapped, landed, summary }

/// How "big" the current multiplier reads on an absolute 2x-150x scale,
/// independent of which fish is on the line. Drives every colour, glow and
/// particle ramp in the scene so the whole screen visibly heats up the closer
/// the number gets to the ceiling.
double _excitementFor(double multiplier) =>
    multiplier <= 1 ? 0.0 : (log(multiplier) / log(150)).clamp(0.0, 1.0);

/// Colour ramp shared by the readout, the line and the water fx: calm cyan for
/// modest multipliers, warming through gold and ember toward a white-hot
/// flare as the number approaches 150x.
Color _excitementColor(double excitement) {
  final c = excitement.clamp(0.0, 1.0);
  if (c < 0.35) return Color.lerp(Palette.cyan, Palette.gold, c / 0.35)!;
  if (c < 0.7) {
    return Color.lerp(Palette.gold, const Color(0xFFFF7A3D), (c - 0.35) / 0.35)!;
  }
  return Color.lerp(const Color(0xFFFF7A3D), const Color(0xFFFFF3D6), (c - 0.7) / 0.3)!;
}

/// The Ice Fishing crash bonus.
///
/// The final multiplier for each cast (anywhere from 2x up to 150x) is rolled
/// the instant the line is dropped, before the player sees a single number
/// climb. Cash out before the line snaps, or reel the fish all the way onto
/// the ice for the guaranteed maximum - and watch the scene get progressively
/// more spectacular as the multiplier climbs toward the ceiling.
class FishingBonusScreen extends StatefulWidget {
  const FishingBonusScreen({
    super.key,
    required this.scatters,
    required this.totalBet,
  });

  final int scatters;
  final int totalBet;

  @override
  State<FishingBonusScreen> createState() => _FishingBonusScreenState();
}

class _FishingBonusScreenState extends State<FishingBonusScreen>
    with TickerProviderStateMixin {
  late final Ticker _ticker;
  late final AnimationController _flash = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
  );
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  )..forward();
  late final AnimationController _spark = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
  );

  late int _stake;
  int _castIndex = 0;
  int _collected = 0;

  CastState _state = CastState.ready;
  FishingCast? _cast;

  /// Seconds actually spent holding the reel button - the multiplier only
  /// advances while this is running, so the player decides when to take on
  /// risk instead of the line snapping on its own.
  double _heldSeconds = 0;
  bool _holding = false;

  double _multiplier = 1.0;
  double _finalMultiplier = 1.0;
  double _autoTarget = 0;
  final List<_CastResult> _history = [];

  /// Multiplier thresholds that fire a little haptic/audio/visual sting on
  /// the way up, so the climb keeps building anticipation instead of just
  /// being a silently ticking number.
  static const List<double> _milestones = [5, 10, 25, 50, 100];
  int _milestoneIndex = 0;

  @override
  void initState() {
    super.initState();
    _stake = widget.totalBet * FishingEngine.stakeMultiplierFor(widget.scatters);
    _ticker = createTicker(_onTick)..start();
    AudioManager.instance.play(Sfx.magic);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _flash.dispose();
    _intro.dispose();
    _spark.dispose();
    super.dispose();
  }

  double get _clock => _ticker.isActive ? _elapsedSeconds : 0;
  double _elapsedSeconds = 0;

  void _onTick(Duration elapsed) {
    final now = elapsed.inMicroseconds / 1e6;
    // Clamped so a big gap (app briefly backgrounded, etc.) can't dump a
    // huge chunk of "held" time into the multiplier in one frame.
    final dt = (now - _elapsedSeconds).clamp(0.0, 0.08);
    _elapsedSeconds = now;

    if (_state != CastState.reeling || !_holding) {
      if (mounted) setState(() {});
      return;
    }

    final cast = _cast!;
    _heldSeconds += dt;
    final raw = FishingEngine.multiplierAt(cast.fish, _heldSeconds);

    while (_milestoneIndex < _milestones.length && raw >= _milestones[_milestoneIndex]) {
      _milestoneIndex++;
      Haptics.light();
      AudioManager.instance.play(Sfx.click, volume: 0.5);
      _spark.forward(from: 0);
    }

    if (raw >= cast.crashAt - 1e-9 && !cast.landed) {
      _snap();
      return;
    }
    if (raw >= cast.fish.cap - 1e-9) {
      _land();
      return;
    }
    if (_autoTarget > 1 && raw >= _autoTarget) {
      _cashOut();
      return;
    }
    setState(() {
      _multiplier = raw;
    });
  }

  void _setHolding(bool value) {
    if (_state != CastState.reeling) return;
    if (value == _holding) return;
    setState(() => _holding = value);
  }

  void _startCast() {
    final game = GameScope.read(context);
    setState(() {
      _cast = game.fishing.roll(stake: _stake);
      _state = CastState.casting;
      _multiplier = 1.0;
      _heldSeconds = 0;
      _holding = false;
      _milestoneIndex = 0;
    });
    AudioManager.instance.play(Sfx.cast);
    Haptics.medium();
    Future<void>.delayed(const Duration(milliseconds: 620), () {
      if (!mounted || _state != CastState.casting) return;
      setState(() => _state = CastState.reeling);
    });
  }

  void _cashOut() {
    if (_state != CastState.reeling) return;
    if (_multiplier <= 1.0001) return;
    final cast = _cast!;
    final payout = (cast.stake * _multiplier).round();
    setState(() {
      _state = CastState.cashed;
      _finalMultiplier = _multiplier;
      _holding = false;
    });
    _finishCast(payout, _multiplier, caught: true);
    AudioManager.instance.play(Sfx.catchFish);
    Haptics.heavy();
    _flash.forward(from: 0);
  }

  void _land() {
    final cast = _cast!;
    final payout = (cast.stake * cast.fish.cap).round();
    setState(() {
      _state = CastState.landed;
      _multiplier = cast.fish.cap;
      _finalMultiplier = cast.fish.cap;
      _holding = false;
    });
    _finishCast(payout, cast.fish.cap, caught: true);
    AudioManager.instance.play(Sfx.reward);
    Haptics.heavy();
    _flash.forward(from: 0);
  }

  void _snap() {
    final cast = _cast!;
    setState(() {
      _state = CastState.snapped;
      _multiplier = cast.crashAt;
      _finalMultiplier = cast.crashAt;
      _holding = false;
    });
    _finishCast(0, cast.crashAt, caught: false);
    AudioManager.instance.play(Sfx.defeat);
    Haptics.heavy();
  }

  void _finishCast(int payout, double multiplier, {required bool caught}) {
    final game = GameScope.read(context);
    _history.add(
      _CastResult(
        fish: _cast!.fish,
        multiplier: multiplier,
        payout: payout,
        caught: caught,
      ),
    );
    if (payout > 0) {
      _collected += payout;
      game.creditWin(payout, multiplier: multiplier);
    }
    if (caught) game.registerFishCaught(multiplier);
  }

  void _nextCast() {
    if (_castIndex + 1 >= FishingEngine.castsPerBonus) {
      setState(() => _state = CastState.summary);
      AudioManager.instance.play(_collected > 0 ? Sfx.victory : Sfx.menuClose);
      return;
    }
    setState(() {
      _castIndex++;
      _state = CastState.ready;
      _cast = null;
      _multiplier = 1.0;
      _heldSeconds = 0;
      _holding = false;
    });
  }

  void _adjustAuto(int direction) {
    const steps = [0.0, 1.5, 2.0, 3.0, 5.0, 8.0, 12.0, 20.0, 50.0];
    final current = steps.indexWhere((s) => (s - _autoTarget).abs() < 0.01);
    final index = (current < 0 ? 0 : current + direction).clamp(0, steps.length - 1);
    setState(() => _autoTarget = steps[index]);
  }

  // ----------------------------------------------------------------- render

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final compact = size.height < 720;
    final fish = _cast?.fish ?? FishType.gold;
    final tension = _state == CastState.reeling || _state == CastState.snapped
        ? FishingEngine.depthProgress(fish, _multiplier)
        : 0.0;
    final excitement = _excitementFor(_multiplier);

    return Scaffold(
      backgroundColor: const Color(0xFF03203C),
      body: Stack(
        fit: StackFit.expand,
        children: [
          _Scene(
            time: _clock,
            fish: fish,
            depth: _state == CastState.ready || _state == CastState.casting
                ? 0.0
                : FishingEngine.depthProgress(fish, _multiplier),
            state: _state,
            holding: _holding,
            snapFlash: _state == CastState.snapped ? 1.0 : 0.0,
            catchFlash: _flash.value,
            excitement: excitement,
            spark: _spark.value,
          ),
          // Snow only falls above the ice; the water has its own bubbles.
          const Positioned.fill(
            child: FractionallySizedBox(
              alignment: Alignment.topCenter,
              heightFactor: 0.38,
              child: ClipRect(child: Snowfall(count: 34, opacity: 0.8, speed: 1.1)),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                _Header(
                  cast: _castIndex + 1,
                  total: FishingEngine.castsPerBonus,
                  stake: _stake,
                  collected: _collected,
                  history: _history,
                ),
                const Spacer(flex: 3),
                _MultiplierReadout(
                  multiplier: _multiplier,
                  state: _state,
                  fish: fish,
                  tension: tension,
                  holding: _holding,
                  finalMultiplier: _finalMultiplier,
                  potential: (_stake * _multiplier).round(),
                  excitement: excitement,
                ),
                const Spacer(flex: 2),
                _Controls(
                  state: _state,
                  compact: compact,
                  multiplier: _multiplier,
                  stake: _stake,
                  autoTarget: _autoTarget,
                  holding: _holding,
                  onCast: _startCast,
                  onHoldChanged: _setHolding,
                  onCashOut: _cashOut,
                  onNext: _nextCast,
                  onAutoDown: () => _adjustAuto(-1),
                  onAutoUp: () => _adjustAuto(1),
                  onFinish: () => Navigator.of(context).maybePop(),
                  collected: _collected,
                ),
                const SizedBox(height: 10),
              ],
            ),
          ),
          if (_state == CastState.summary)
            Positioned.fill(
              child: _Summary(
                collected: _collected,
                stake: _stake,
                history: _history,
                onDone: () => Navigator.of(context).maybePop(),
              ),
            ),
          IgnorePointer(
            child: FadeTransition(
              opacity: Tween<double>(begin: 1, end: 0).animate(_intro),
              child: const ColoredBox(color: Palette.abyss),
            ),
          ),
        ],
      ),
    );
  }
}

class _CastResult {
  const _CastResult({
    required this.fish,
    required this.multiplier,
    required this.payout,
    required this.caught,
  });

  final FishType fish;
  final double multiplier;
  final int payout;
  final bool caught;
}

// ==================================================================== scene

/// Ice-hole scene: sky, ice shelf, water column, the fisherman and the fish on
/// the line. Everything except the sprites is painted.
class _Scene extends StatelessWidget {
  const _Scene({
    required this.time,
    required this.fish,
    required this.depth,
    required this.state,
    required this.holding,
    required this.snapFlash,
    required this.catchFlash,
    required this.excitement,
    required this.spark,
  });

  final double time;
  final FishType fish;
  final double depth;
  final CastState state;
  final bool holding;
  final double snapFlash;
  final double catchFlash;
  final double excitement;
  final double spark;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final h = constraints.maxHeight;
        final w = constraints.maxWidth;
        // The ice sits high so the readout and controls fall on dark water,
        // where the light type stays readable, but low enough that the
        // fisherman clears the header panel.
        final iceLine = h * 0.38;
        final bottom = h * 0.93;
        // Fish travels from the depths up to just below the hole.
        final fishY = bottom - (bottom - iceLine - 26) * depth;
        final fishSize = w * (0.34 + depth * 0.16);
        final sway = sin(time * 2.4) * (1 - depth) * 10;

        return Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _WaterPainter(
                  time: time,
                  iceLine: iceLine,
                  fish: fish,
                  depth: depth,
                  catchFlash: catchFlash,
                  excitement: excitement,
                  spark: spark,
                ),
              ),
            ),
            // Fishing line: rod tip down through the hole to the fish.
            Positioned.fill(
              child: CustomPaint(
                painter: _LinePainter(
                  from: Offset(w * 0.70, iceLine - h * 0.155),
                  hole: Offset(w * 0.45, iceLine),
                  to: Offset(w * 0.45 + sway, fishY),
                  snapped: state == CastState.snapped,
                  cast: state != CastState.ready,
                  tension: depth,
                  time: time,
                  excitement: excitement,
                ),
              ),
            ),
            Positioned(
              left: w * 0.45 + sway - fishSize / 2,
              top: fishY - fishSize * 0.36,
              width: fishSize,
              child: _FishSprite(
                fish: fish,
                state: state,
                time: time,
                depth: depth,
              ),
            ),
            Positioned(
              right: w * 0.01,
              top: iceLine - h * 0.195,
              height: h * 0.205,
              child: _Fisherman(state: state, holding: holding, time: time),
            ),
            if (snapFlash > 0)
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        colors: [
                          Palette.danger.withValues(alpha: 0.22),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _FishSprite extends StatelessWidget {
  const _FishSprite({
    required this.fish,
    required this.state,
    required this.time,
    required this.depth,
  });

  final FishType fish;
  final CastState state;
  final double time;
  final double depth;

  @override
  Widget build(BuildContext context) {
    if (state == CastState.ready || state == CastState.casting) {
      return const SizedBox.shrink();
    }
    final struggle = sin(time * 9) * (0.06 + depth * 0.10);
    final escaping = state == CastState.snapped;
    return Transform.rotate(
      angle: escaping ? 0.9 : -0.35 + struggle,
      child: Opacity(
        opacity: escaping ? 0.45 : 1,
        child: Image.asset(
          fish.asset,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.medium,
        ),
      ),
    );
  }
}

class _Fisherman extends StatelessWidget {
  const _Fisherman({required this.state, required this.holding, required this.time});

  final CastState state;
  final bool holding;
  final double time;

  @override
  Widget build(BuildContext context) {
    final lean = holding ? sin(time * 6) * 0.045 : 0.0;
    final drop = state == CastState.snapped ? 0.06 : 0.0;
    return Transform.rotate(
      angle: -0.04 + lean + drop,
      alignment: Alignment.bottomCenter,
      // The source art faces away from the hole; mirror it so the fisherman
      // faces the line and the fish he's reeling in.
      child: Transform(
        alignment: Alignment.center,
        transform: Matrix4.diagonal3Values(-1, 1, 1),
        child: Image.asset(
          Art.fishermanRod,
          fit: BoxFit.fitHeight,
          filterQuality: FilterQuality.medium,
        ),
      ),
    );
  }
}

class _WaterPainter extends CustomPainter {
  _WaterPainter({
    required this.time,
    required this.iceLine,
    required this.fish,
    required this.depth,
    required this.catchFlash,
    required this.excitement,
    required this.spark,
  });

  final double time;
  final double iceLine;
  final FishType fish;
  final double depth;
  final double catchFlash;

  /// 0-1 absolute reading of how big the current multiplier is (2x-150x).
  final double excitement;

  /// 0-1 envelope of the brief flare fired each time a milestone multiplier
  /// is crossed.
  final double spark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Polar night sky
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, iceLine),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF03091A), Color(0xFF082044), Color(0xFF11406F)],
        ).createShader(Rect.fromLTWH(0, 0, w, iceLine)),
    );

    // Aurora ribbons drifting above the ridge line.
    final aurora = Paint()
      ..blendMode = BlendMode.plus
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 26);
    for (var band = 0; band < 3; band++) {
      final phase = time * 0.12 + band * 0.7;
      final cy = iceLine * (0.22 + band * 0.16) + sin(phase) * h * 0.012;
      final path = Path()..moveTo(-w * 0.1, cy);
      for (var i = 0; i <= 6; i++) {
        final t = i / 6;
        path.lineTo(
          -w * 0.1 + w * 1.2 * t,
          cy + sin(phase + t * 4.2) * iceLine * 0.10,
        );
      }
      final auroraBase = band.isEven ? const Color(0xFF35E0B0) : const Color(0xFF4FA8FF);
      aurora
        ..color = Color.lerp(auroraBase, _excitementColor(excitement), excitement * 0.55)!
            .withValues(alpha: 0.16 + excitement * 0.30)
        ..style = PaintingStyle.stroke
        ..strokeWidth = iceLine * 0.11;
      canvas.drawPath(path, aurora);
    }

    // Distant mountains, snow-capped but kept dark so the sprites read.
    final ridge = Path()..moveTo(0, iceLine);
    ridge.lineTo(0, iceLine - h * 0.10);
    ridge.lineTo(w * 0.16, iceLine - h * 0.19);
    ridge.lineTo(w * 0.30, iceLine - h * 0.10);
    ridge.lineTo(w * 0.46, iceLine - h * 0.22);
    ridge.lineTo(w * 0.63, iceLine - h * 0.09);
    ridge.lineTo(w * 0.80, iceLine - h * 0.16);
    ridge.lineTo(w, iceLine - h * 0.07);
    ridge.lineTo(w, iceLine);
    ridge.close();
    canvas.drawPath(
      ridge,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF7EA0C6), Color(0xFF13273F)],
        ).createShader(Rect.fromLTWH(0, iceLine - h * 0.24, w, h * 0.24)),
    );

    // Water column, darker with depth
    canvas.drawRect(
      Rect.fromLTWH(0, iceLine, w, h - iceLine),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0E5480), Color(0xFF073454), Color(0xFF021524), Color(0xFF00080F)],
          stops: [0.0, 0.26, 0.68, 1.0],
        ).createShader(Rect.fromLTWH(0, iceLine, w, h - iceLine)),
    );

    // Light shafts through the hole
    final shaft = Path()
      ..moveTo(w * 0.37, iceLine)
      ..lineTo(w * 0.53, iceLine)
      ..lineTo(w * 0.68, h)
      ..lineTo(w * 0.22, h)
      ..close();
    canvas.drawPath(
      shaft,
      Paint()
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18)
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFFBFE8FF).withValues(alpha: 0.09),
            Colors.white.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTWH(0, iceLine, w, h - iceLine)),
    );

    // Ice shelf with the drilled hole
    final iceTop = iceLine - 14;
    final icePaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFE8F6FF), Color(0xFF9CC8E4), Color(0xFF3B7FB0)],
      ).createShader(Rect.fromLTWH(0, iceTop, w, 34));
    canvas.drawRect(Rect.fromLTWH(0, iceTop, w * 0.36, 30), icePaint);
    canvas.drawRect(Rect.fromLTWH(w * 0.54, iceTop, w * 0.46, 30), icePaint);
    // Hole rim
    canvas.drawOval(
      Rect.fromLTWH(w * 0.34, iceTop + 2, w * 0.22, 22),
      Paint()..color = const Color(0xFF04263F),
    );
    canvas.drawOval(
      Rect.fromLTWH(w * 0.34, iceTop, w * 0.22, 20),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = const Color(0xFFDFF2FF).withValues(alpha: 0.85),
    );

    // Rising bubbles
    final bubble = Paint()..color = Colors.white.withValues(alpha: 0.28);
    for (var i = 0; i < 22; i++) {
      final seed = i * 0.618;
      final speed = 0.10 + (seed % 0.4);
      final progress = ((time * speed) + seed) % 1.0;
      final y = h - progress * (h - iceLine);
      final x = w * ((seed * 3.7) % 1.0);
      final r = 1.4 + (seed % 1.0) * 3.2;
      bubble.color = Colors.white.withValues(alpha: 0.10 + 0.22 * (1 - progress));
      canvas.drawCircle(Offset(x, y), r, bubble);
    }

    // Fish aura: colour and brightness both climb with the multiplier, not
    // just the fish's own depth, so a huge number always reads as huge.
    if (depth > 0.02 || excitement > 0.02) {
      final auraColor = Color.lerp(fish.tint, _excitementColor(excitement), excitement)!;
      canvas.drawRect(
        Rect.fromLTWH(0, iceLine, w, h - iceLine),
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = RadialGradient(
            center: Alignment(0.0, 1 - depth * 1.6),
            radius: 0.8 + excitement * 0.3,
            colors: [
              auraColor.withValues(
                alpha: (0.10 + depth * 0.16 + catchFlash * 0.3 + excitement * 0.22).clamp(0.0, 0.95),
              ),
              Colors.transparent,
            ],
          ).createShader(Rect.fromLTWH(0, iceLine, w, h - iceLine)),
      );
    }

    // Embers that only ignite once the payout is genuinely getting big.
    if (excitement > 0.15) {
      final emberColor = _excitementColor(excitement);
      final emberCount = (excitement * 18).round();
      final emberPaint = Paint();
      for (var i = 0; i < emberCount; i++) {
        final seed = i * 0.37 + 4.1;
        final speed = 0.22 + (seed % 0.5);
        final prog = ((time * speed) + seed) % 1.0;
        final y = h - prog * (h - iceLine) * 0.92;
        final x = w * ((seed * 2.3) % 1.0);
        final r = 1.0 + (seed % 1.0) * 1.8;
        final twinkle = (sin(time * 6 + seed * 10) + 1) / 2;
        emberPaint.color = emberColor.withValues(
          alpha: (0.12 + 0.55 * twinkle) * excitement,
        );
        canvas.drawCircle(Offset(x, y), r, emberPaint);
      }
    }

    // Milestone flare: a brief whole-scene pulse each time a checkpoint
    // multiplier (5x, 10x, 25x...) is crossed.
    if (spark > 0.001) {
      final burst = sin(pi * spark.clamp(0.0, 1.0));
      canvas.drawRect(
        Rect.fromLTWH(0, iceLine, w, h - iceLine),
        Paint()
          ..blendMode = BlendMode.plus
          ..color = _excitementColor(excitement).withValues(alpha: burst * 0.4),
      );
    }
  }

  @override
  bool shouldRepaint(_WaterPainter old) =>
      old.time != time ||
      old.depth != depth ||
      old.catchFlash != catchFlash ||
      old.excitement != excitement ||
      old.spark != spark;
}

class _LinePainter extends CustomPainter {
  _LinePainter({
    required this.from,
    required this.hole,
    required this.to,
    required this.snapped,
    required this.cast,
    required this.tension,
    required this.time,
    required this.excitement,
  });

  final Offset from;
  final Offset hole;
  final Offset to;
  final bool snapped;
  final bool cast;
  final double tension;
  final double time;
  final double excitement;

  @override
  void paint(Canvas canvas, Size size) {
    if (!cast) return;
    final lineColor = _excitementColor(excitement);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8 + excitement * 1.4
      ..color = snapped
          ? Palette.danger.withValues(alpha: 0.8)
          : Color.lerp(Colors.white, lineColor, 0.35 + excitement * 0.5)!.withValues(alpha: 0.92);

    if (snapped) {
      // Two loose ends whipping away from the break point.
      final mid = Offset.lerp(hole, to, 0.4)!;
      canvas.drawLine(from, hole, paint);
      canvas.drawLine(hole, mid + Offset(sin(time * 20) * 14, 0), paint);
      return;
    }

    final path = Path()..moveTo(from.dx, from.dy);
    final wobble = sin(time * 8) * (1 - tension) * 4;
    path.quadraticBezierTo(
      (from.dx + hole.dx) / 2 + wobble,
      (from.dy + hole.dy) / 2,
      hole.dx,
      hole.dy,
    );
    path.lineTo(to.dx, to.dy);
    canvas.drawPath(path, paint);

    // Tension sparks near the rod tip when the fish is heavy.
    if (tension > 0.6) {
      canvas.drawCircle(
        from,
        3 + sin(time * 22) * 1.6,
        Paint()..color = lineColor.withValues(alpha: 0.7),
      );
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.to != to ||
      old.snapped != snapped ||
      old.time != time ||
      old.excitement != excitement;
}

// ==================================================================== chrome

class _Header extends StatelessWidget {
  const _Header({
    required this.cast,
    required this.total,
    required this.stake,
    required this.collected,
    required this.history,
  });

  final int cast;
  final int total;
  final int stake;
  final int collected;
  final List<_CastResult> history;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
      child: Column(
        children: [
          Text(
            'ICE FISHING BONUS',
            style: AppText.title(20, color: Palette.goldLight).copyWith(
              letterSpacing: 1.8,
              shadows: AppText.glow(Palette.gold, blur: 16, opacity: 0.6),
            ),
          ),
          const SizedBox(height: 6),
          FrostPanel(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            radius: 14,
            accent: Palette.cyan,
            child: Row(
              children: [
                _Stat(label: 'CAST', value: '$cast / $total'),
                _divider(),
                _Stat(label: 'STAKE', value: formatCoins(stake)),
                _divider(),
                _Stat(label: 'COLLECTED', value: formatCoins(collected), gold: true),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < total; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: _CastPip(
                    result: i < history.length ? history[i] : null,
                    active: i == cast - 1,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _divider() => Container(
    width: 1,
    height: 26,
    margin: const EdgeInsets.symmetric(horizontal: 8),
    color: Palette.cyan.withValues(alpha: 0.25),
  );
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, this.gold = false});

  final String label;
  final String value;
  final bool gold;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(label, style: AppText.label(8.5, color: Palette.textMuted, spacing: 1.2)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: AppText.number(15, color: gold ? Palette.goldLight : Palette.frost),
            ),
          ),
        ],
      ),
    );
  }
}

class _CastPip extends StatelessWidget {
  const _CastPip({required this.result, required this.active});

  final _CastResult? result;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final done = result != null;
    final good = result?.caught ?? false;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: done
            ? (good ? Palette.win : Palette.danger).withValues(alpha: 0.22)
            : Palette.panel.withValues(alpha: 0.7),
        border: Border.all(
          color: active
              ? Palette.gold
              : (done
                    ? (good ? Palette.win : Palette.danger).withValues(alpha: 0.7)
                    : Palette.cyan.withValues(alpha: 0.3)),
          width: active ? 1.6 : 1,
        ),
      ),
      child: Text(
        done ? formatMultiplier(result!.multiplier) : '--',
        style: AppText.label(
          10,
          color: done ? (good ? Palette.win : Palette.danger) : Palette.textMuted,
          spacing: 0.4,
        ),
      ),
    );
  }
}

class _MultiplierReadout extends StatelessWidget {
  const _MultiplierReadout({
    required this.multiplier,
    required this.state,
    required this.fish,
    required this.tension,
    required this.holding,
    required this.finalMultiplier,
    required this.potential,
    required this.excitement,
  });

  final double multiplier;
  final CastState state;
  final FishType fish;
  final double tension;
  final bool holding;
  final double finalMultiplier;
  final int potential;
  final double excitement;

  @override
  Widget build(BuildContext context) {
    final crashed = state == CastState.snapped;
    final won = state == CastState.cashed || state == CastState.landed;
    final color = crashed ? Palette.danger : _excitementColor(excitement);

    if (state == CastState.ready) {
      return _Scrim(
        child: Column(
          children: [
            Text(
              'DROP THE LINE',
              style: AppText.title(26, color: Palette.frost).copyWith(
                letterSpacing: 1.6,
                shadows: AppText.glow(Palette.cyan, blur: 18, opacity: 0.7),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Hold to reel, cash out before the line snaps',
              style: AppText.label(12.5, color: Palette.ice),
            ),
          ],
        ),
      );
    }

    return _Scrim(
      child: Column(
      children: [
        AnimatedScale(
          scale: won ? 1.12 : (1.0 + excitement * 0.06),
          duration: const Duration(milliseconds: 220),
          child: Text(
            formatMultiplier(multiplier),
            style: AppText.number(
              62,
              color: crashed ? Palette.danger : Palette.frost,
            ).copyWith(
              shadows: [
                Shadow(
                  color: color.withValues(alpha: 0.9),
                  blurRadius: 26 + excitement * 22,
                ),
                Shadow(
                  color: color.withValues(alpha: excitement * 0.6),
                  blurRadius: 46 + excitement * 30,
                ),
                const Shadow(color: Color(0xFF001126), offset: Offset(0, 3), blurRadius: 8),
              ],
            ),
          ),
        ),
        const SizedBox(height: 2),
        if (crashed)
          Text(
            'THE LINE SNAPPED!',
            style: AppText.title(19, color: Palette.danger).copyWith(letterSpacing: 1.4),
          )
        else if (won)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CoinIcon(size: 22),
              const SizedBox(width: 8),
              Text(
                '+${formatExact(potential)}',
                style: AppText.number(24, color: Palette.win),
              ),
            ],
          )
        else
          Column(
            children: [
              Text(
                holding
                    ? '${fish.name} on the line'
                    : (multiplier > 1
                          ? 'LINE PAUSED - hold to keep reeling'
                          : 'HOLD THE REEL BUTTON'),
                style: AppText.label(12.5, color: fish.tint),
              ),
              const SizedBox(height: 8),
              _TensionBar(tension: tension, color: color),
              const SizedBox(height: 6),
              Text(
                'Reel to ${formatMultiplier(fish.cap)} to land it',
                style: AppText.copy(11, color: Palette.textMuted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Soft dark halo that guarantees contrast for type drawn over the scene.
class _Scrim extends StatelessWidget {
  const _Scrim({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          radius: 0.75,
          colors: [
            Palette.abyss.withValues(alpha: 0.62),
            Palette.abyss.withValues(alpha: 0.0),
          ],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
        child: child,
      ),
    );
  }
}

class _TensionBar extends StatelessWidget {
  const _TensionBar({required this.tension, required this.color});

  final double tension;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 210,
      child: Column(
        children: [
          Text(
            'LINE TENSION',
            style: AppText.label(8.5, color: Palette.textMuted, spacing: 1.6),
          ),
          const SizedBox(height: 3),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 8,
              child: Stack(
                children: [
                  Container(color: Palette.abyss.withValues(alpha: 0.75)),
                  FractionallySizedBox(
                    widthFactor: tension.clamp(0.0, 1.0),
                    heightFactor: 1,
                    alignment: Alignment.centerLeft,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Palette.cyan, color, Palette.danger],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({
    required this.state,
    required this.compact,
    required this.multiplier,
    required this.stake,
    required this.autoTarget,
    required this.holding,
    required this.onCast,
    required this.onHoldChanged,
    required this.onCashOut,
    required this.onNext,
    required this.onAutoDown,
    required this.onAutoUp,
    required this.onFinish,
    required this.collected,
  });

  final CastState state;
  final bool compact;
  final double multiplier;
  final int stake;
  final double autoTarget;
  final bool holding;
  final VoidCallback onCast;
  final ValueChanged<bool> onHoldChanged;
  final VoidCallback onCashOut;
  final VoidCallback onNext;
  final VoidCallback onAutoDown;
  final VoidCallback onAutoUp;
  final VoidCallback onFinish;
  final int collected;

  @override
  Widget build(BuildContext context) {
    final height = compact ? 56.0 : 64.0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: switch (state) {
        CastState.ready => Column(
          children: [
            _AutoCashoutRow(
              target: autoTarget,
              onDown: onAutoDown,
              onUp: onAutoUp,
            ),
            const SizedBox(height: 10),
            GameButton(
              label: 'CAST THE LINE',
              icon: Icons.sailing_rounded,
              width: double.infinity,
              height: height,
              fontSize: 21,
              onPressed: onCast,
            ),
          ],
        ),
        CastState.casting => GameButton(
          label: 'CASTING...',
          width: double.infinity,
          height: height,
          fontSize: 19,
          kind: ButtonStyleKind.ghost,
          enabled: false,
          onPressed: () {},
        ),
        CastState.reeling => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ReelHoldButton(
              holding: holding,
              height: height,
              onHoldChanged: onHoldChanged,
            ),
            const SizedBox(height: 8),
            GameButton(
              label: multiplier > 1
                  ? 'CASH OUT  ${formatExact((stake * multiplier).round())}'
                  : 'CASH OUT',
              icon: Icons.download_rounded,
              kind: ButtonStyleKind.gold,
              width: double.infinity,
              height: height * 0.82,
              fontSize: 17,
              enabled: multiplier > 1.0001,
              onPressed: onCashOut,
            ),
          ],
        ),
        CastState.cashed || CastState.landed || CastState.snapped => GameButton(
          label: 'CONTINUE',
          icon: Icons.arrow_forward_rounded,
          kind: ButtonStyleKind.ice,
          width: double.infinity,
          height: height,
          fontSize: 20,
          onPressed: onNext,
        ),
        CastState.summary => const SizedBox.shrink(),
      },
    );
  }
}

/// Press-and-hold button that drives the reel: the multiplier only climbs
/// while this is held down, so the player - not a timer - decides when to
/// take on risk.
class _ReelHoldButton extends StatefulWidget {
  const _ReelHoldButton({
    required this.holding,
    required this.height,
    required this.onHoldChanged,
  });

  final bool holding;
  final double height;
  final ValueChanged<bool> onHoldChanged;

  @override
  State<_ReelHoldButton> createState() => _ReelHoldButtonState();
}

class _ReelHoldButtonState extends State<_ReelHoldButton> {
  void _set(bool value) {
    if (value == widget.holding) return;
    if (value) Haptics.tap();
    widget.onHoldChanged(value);
  }

  @override
  Widget build(BuildContext context) {
    final holding = widget.holding;
    return Semantics(
      button: true,
      label: 'Hold to reel',
      child: GestureDetector(
        onTapDown: (_) => _set(true),
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        child: AnimatedScale(
          scale: holding ? 0.965 : 1.0,
          duration: const Duration(milliseconds: 90),
          child: Container(
            width: double.infinity,
            height: widget.height,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.height * 0.32),
              gradient: holding ? Palette.greenGradient : Palette.iceGradient,
              border: Border.all(
                color: holding ? const Color(0xFF0A5A2E) : const Color(0xFF0A4F7D),
                width: 2,
              ),
              boxShadow: [
                BoxShadow(
                  color: (holding ? Palette.win : Palette.cyan).withValues(alpha: 0.55),
                  blurRadius: holding ? 22 : 10,
                  spreadRadius: holding ? 1 : -2,
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  holding ? Icons.pan_tool_rounded : Icons.back_hand_outlined,
                  color: Colors.white,
                  size: 24,
                ),
                const SizedBox(width: 10),
                Text(
                  holding ? 'REELING IN...' : 'HOLD TO REEL',
                  style: AppText.title(19, color: Colors.white),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AutoCashoutRow extends StatelessWidget {
  const _AutoCashoutRow({
    required this.target,
    required this.onDown,
    required this.onUp,
  });

  final double target;
  final VoidCallback onDown;
  final VoidCallback onUp;

  @override
  Widget build(BuildContext context) {
    return FrostPanel(
      radius: 14,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      accent: Palette.purple,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'AUTO CASH OUT',
                  style: AppText.label(9, color: Palette.textMuted, spacing: 1.2),
                ),
                Text(
                  target <= 1 ? 'OFF - manual' : 'at ${formatMultiplier(target)}',
                  style: AppText.number(15, color: Palette.frost),
                ),
              ],
            ),
          ),
          RoundIconButton(icon: Icons.remove_rounded, size: 34, onPressed: onDown),
          const SizedBox(width: 6),
          RoundIconButton(icon: Icons.add_rounded, size: 34, onPressed: onUp),
        ],
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.collected,
    required this.stake,
    required this.history,
    required this.onDone,
  });

  final int collected;
  final int stake;
  final List<_CastResult> history;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Palette.abyss.withValues(alpha: 0.9),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: FrostPanel(
            accent: Palette.gold,
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'BONUS COMPLETE',
                  style: AppText.title(22, color: Palette.goldLight).copyWith(
                    letterSpacing: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                for (final r in history)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Image.asset(r.fish.asset, height: 30),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            r.fish.name,
                            style: AppText.label(12, color: Palette.frost),
                          ),
                        ),
                        Text(
                          formatMultiplier(r.multiplier),
                          style: AppText.number(
                            14,
                            color: r.caught ? Palette.win : Palette.danger,
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 78,
                          child: Text(
                            r.caught ? '+${formatCoins(r.payout)}' : 'LOST',
                            textAlign: TextAlign.right,
                            style: AppText.number(
                              14,
                              color: r.caught ? Palette.goldLight : Palette.danger,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 12),
                const Divider(color: Palette.frame),
                const SizedBox(height: 8),
                Text('TOTAL WON', style: AppText.label(11, color: Palette.textMuted)),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const AnimatedCoinIcon(size: 32),
                    const SizedBox(width: 10),
                    Text(formatExact(collected), style: AppText.number(32)),
                  ],
                ),
                const SizedBox(height: 18),
                GameButton(
                  label: 'BACK TO REELS',
                  width: 230,
                  height: 52,
                  fontSize: 18,
                  onPressed: onDone,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
