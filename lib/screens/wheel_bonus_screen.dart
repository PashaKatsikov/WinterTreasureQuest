import 'dart:math';

import 'package:flutter/material.dart';

import '../core/app_assets.dart';
import '../core/app_text.dart';
import '../core/audio_manager.dart';
import '../core/formatting.dart';
import '../core/haptics.dart';
import '../core/palette.dart';
import '../game/wheel_engine.dart';
import '../main.dart';
import '../widgets/coin_icon.dart';
import '../widgets/game_button.dart';
import '../widgets/jackpot_meters.dart';
import '../widgets/snowfall.dart';

/// Treasure Wheel bonus: spin for coin multipliers or one of four progressive
/// jackpots. Wedge geometry is measured from the artwork so the pointer always
/// lands inside the wedge whose prize was drawn.
class WheelBonusScreen extends StatefulWidget {
  const WheelBonusScreen({
    super.key,
    required this.scatters,
    required this.totalBet,
  });

  final int scatters;
  final int totalBet;

  @override
  State<WheelBonusScreen> createState() => _WheelBonusScreenState();
}

class _WheelBonusScreenState extends State<WheelBonusScreen>
    with TickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4200),
  );
  late final AnimationController _prize = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  );

  late int _spinsLeft;
  double _rotation = 0;
  double _from = 0;
  double _to = 0;
  bool _spinning = false;
  WheelResult? _result;
  int _lastAward = 0;
  int _total = 0;
  final List<String> _log = [];
  int _tickIndex = 0;

  @override
  void initState() {
    super.initState();
    _spinsLeft = WheelEngine.spinsFor(widget.scatters);
    _spin.addListener(_onTick);
    AudioManager.instance.play(Sfx.magic);
  }

  @override
  void dispose() {
    _spin.dispose();
    _prize.dispose();
    super.dispose();
  }

  void _onTick() {
    final eased = Curves.easeOutQuint.transform(_spin.value);
    final next = _from + (_to - _from) * eased;
    // One click per wedge that passes the pointer.
    final index = (next / (360 / WheelEngine.sectors.length)).floor();
    if (index != _tickIndex) {
      _tickIndex = index;
      if (_spin.value < 0.97) {
        AudioManager.instance.play(Sfx.click, volume: 0.18);
      }
    }
    setState(() => _rotation = next);
  }

  Future<void> _startSpin() async {
    if (_spinning || _spinsLeft <= 0) return;
    final game = GameScope.read(context);
    final result = game.wheel.spin();
    final rest = game.wheel.restRotationFor(result.sectorIndex);

    // Always turn at least five full revolutions before settling.
    final current = _rotation % 360;
    final delta = (rest - current + 360) % 360;
    setState(() {
      _spinning = true;
      _result = null;
      _from = _rotation;
      _to = _rotation + 360 * 5 + delta;
    });
    game.registerWheelSpin();
    AudioManager.instance.play(Sfx.cast, volume: 0.5);

    await _spin.forward(from: 0);
    if (!mounted) return;

    final sector = result.sector;
    var award = 0;
    if (sector.isJackpot) {
      award = game.claimJackpot(sector.jackpot!);
      _log.add('${JackpotInfo.of(sector.jackpot!).label} JACKPOT  +${formatCoins(award)}');
      AudioManager.instance.play(Sfx.victory);
      Haptics.heavy();
    } else {
      award = sector.coinMultiplier! * widget.totalBet;
      game.creditWin(award);
      _log.add('${sector.coinMultiplier}x total bet  +${formatCoins(award)}');
      AudioManager.instance.play(Sfx.reward);
      Haptics.medium();
    }

    setState(() {
      _spinning = false;
      _result = result;
      _lastAward = award;
      _total += award;
      _spinsLeft--;
      _rotation = _to % 360;
    });
    _prize.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final game = GameScope.of(context);
    final size = MediaQuery.sizeOf(context);
    final wheelSize = min(size.width * 0.94, size.height * 0.46);

    return Scaffold(
      backgroundColor: Palette.abyss,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(Art.bgGlow, fit: BoxFit.cover, filterQuality: FilterQuality.low),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                colors: [
                  Palette.deepBlue.withValues(alpha: 0.55),
                  Palette.abyss.withValues(alpha: 0.95),
                ],
              ),
            ),
          ),
          const Snowfall(count: 44, opacity: 0.75),
          SafeArea(
            child: Column(
              children: [
                const SizedBox(height: 6),
                Text(
                  'TREASURE WHEEL',
                  style: AppText.title(23, color: Palette.goldLight).copyWith(
                    letterSpacing: 2,
                    shadows: AppText.glow(Palette.gold, blur: 18, opacity: 0.6),
                  ),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: JackpotMeters(game: game),
                ),
                const Spacer(),
                SizedBox(
                  width: wheelSize,
                  height: wheelSize * 1.12,
                  child: _Wheel(rotation: _rotation, size: wheelSize),
                ),
                const SizedBox(height: 6),
                _ResultPanel(
                  result: _result,
                  award: _lastAward,
                  spinning: _spinning,
                  animation: _prize,
                  total: _total,
                  log: _log,
                ),
                const Spacer(),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: _spinsLeft > 0
                      ? GameButton(
                          label: _spinning
                              ? 'SPINNING...'
                              : 'SPIN THE WHEEL  ($_spinsLeft)',
                          icon: Icons.rotate_right_rounded,
                          width: double.infinity,
                          height: 62,
                          fontSize: 20,
                          enabled: !_spinning,
                          onPressed: _startSpin,
                        )
                      : GameButton(
                          label: 'COLLECT  ${formatExact(_total)}',
                          icon: Icons.check_rounded,
                          kind: ButtonStyleKind.green,
                          width: double.infinity,
                          height: 62,
                          fontSize: 20,
                          onPressed: () => Navigator.of(context).maybePop(),
                        ),
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Wheel extends StatelessWidget {
  const _Wheel({required this.rotation, required this.size});

  final double rotation;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.topCenter,
      children: [
        Positioned(
          top: size * 0.10,
          child: SizedBox(
            width: size,
            height: size,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Palette.cyan.withValues(alpha: 0.35),
                        blurRadius: 40,
                        spreadRadius: -8,
                      ),
                    ],
                  ),
                ),
                Transform.rotate(
                  angle: rotation * pi / 180,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Image.asset(
                        Art.wheelDisc,
                        width: size,
                        height: size,
                        filterQuality: FilterQuality.medium,
                      ),
                      CustomPaint(
                        size: Size.square(size),
                        painter: _LabelPainter(),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Image.asset(
          Art.wheelPointer,
          width: size * 0.19,
          filterQuality: FilterQuality.medium,
        ),
      ],
    );
  }
}

/// Draws each wedge's prize text running outward along its radius, which is the
/// only orientation that fits five-letter jackpot names in a 22 degree wedge.
class _LabelPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2;
    for (final sector in WheelEngine.sectors) {
      final angle = (sector.centerDeg - 90) * pi / 180;
      final isJackpot = sector.isJackpot;

      final painter = TextPainter(
        text: TextSpan(
          text: sector.label,
          style: TextStyle(
            fontFamily: AppText.display,
            fontWeight: FontWeight.w800,
            fontSize: isJackpot ? radius * 0.082 : radius * 0.105,
            height: 1.0,
            letterSpacing: isJackpot ? 0.4 : 0.0,
            color: isJackpot ? const Color(0xFF3B1C00) : const Color(0xFF05314F),
            shadows: [
              Shadow(
                color: Colors.white.withValues(alpha: 0.8),
                offset: const Offset(0, 1),
                blurRadius: 2,
              ),
            ],
          ),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout();

      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(angle);
      canvas.translate(radius * 0.60, 0);
      // Wedges on the left half would render mirrored, so flip them.
      if (cos(angle) < 0) canvas.rotate(pi);

      if (isJackpot) {
        final rect = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset.zero,
            width: painter.width + 14,
            height: painter.height + 7,
          ),
          const Radius.circular(9),
        );
        canvas.drawRRect(
          rect,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFFF4CC), Color(0xFFF0A81E)],
            ).createShader(rect.outerRect),
        );
        canvas.drawRRect(
          rect,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..color = const Color(0xFF8A4B00),
        );
      }
      painter.paint(canvas, Offset(-painter.width / 2, -painter.height / 2));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_LabelPainter oldDelegate) => false;
}

class _ResultPanel extends StatelessWidget {
  const _ResultPanel({
    required this.result,
    required this.award,
    required this.spinning,
    required this.animation,
    required this.total,
    required this.log,
  });

  final WheelResult? result;
  final int award;
  final bool spinning;
  final Animation<double> animation;
  final int total;
  final List<String> log;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 96,
      child: Center(
        child: spinning
            ? Text(
                'Good luck!',
                style: AppText.label(15, color: Palette.ice, spacing: 1.2),
              )
            : result == null
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Spin for coins or a jackpot',
                        style: AppText.label(14, color: Palette.ice),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'GRAND · MAJOR · MINOR · MINI',
                        style: AppText.label(10, color: Palette.textMuted, spacing: 1.4),
                      ),
                    ],
                  )
                : AnimatedBuilder(
                    animation: animation,
                    builder: (context, _) {
                      final t = Curves.easeOutBack.transform(animation.value);
                      return Transform.scale(
                        scale: 0.7 + t * 0.3,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (result!.sector.isJackpot)
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Image.asset(
                                    JackpotInfo.of(result!.sector.jackpot!).badge,
                                    height: 34,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '${JackpotInfo.of(result!.sector.jackpot!).label} JACKPOT',
                                    style: AppText.title(
                                      19,
                                      color: JackpotInfo.of(result!.sector.jackpot!).tint,
                                    ),
                                  ),
                                ],
                              )
                            else
                              Text(
                                '${result!.sector.coinMultiplier}x TOTAL BET',
                                style: AppText.title(18, color: Palette.frost),
                              ),
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const CoinIcon(size: 24),
                                const SizedBox(width: 8),
                                Text(
                                  '+${formatExact(award)}',
                                  style: AppText.number(26),
                                ),
                                if (total > award) ...[
                                  const SizedBox(width: 10),
                                  Text(
                                    '(total ${formatCoins(total)})',
                                    style: AppText.copy(11.5),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}
