import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/app_assets.dart';
import '../core/app_text.dart';
import '../core/audio_manager.dart';
import '../core/formatting.dart';
import '../core/haptics.dart';
import '../core/palette.dart';
import '../game/game_controller.dart';
import '../game/paylines.dart';
import '../game/progression.dart';
import '../game/slot_engine.dart';
import '../game/symbols.dart';
import '../main.dart';
import '../widgets/frost_panel.dart';
import '../widgets/game_button.dart';
import '../widgets/hud.dart';
import '../widgets/jackpot_meters.dart';
import '../widgets/payline_overlay.dart';
import '../widgets/reel_column.dart';
import '../widgets/spin_button.dart';
import '../widgets/win_banner.dart';
import 'fishing_bonus_screen.dart';
import 'how_to_play_screen.dart';
import 'paytable_screen.dart';
import 'settings_screen.dart';
import 'wheel_bonus_screen.dart';

enum SpinPhase { idle, spinning, presenting }

class SlotScreen extends StatefulWidget {
  const SlotScreen({super.key});

  @override
  State<SlotScreen> createState() => _SlotScreenState();
}

class _SlotScreenState extends State<SlotScreen> with TickerProviderStateMixin {
  final Random _random = Random();

  /// Milliseconds elapsed in the current spin. Kept out of [setState] so the
  /// reels can repaint at 60fps without rebuilding the surrounding HUD.
  final ValueNotifier<double> _clock = ValueNotifier<double>(0);
  late final Ticker _ticker = createTicker(_onTick);

  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );
  late final AnimationController _zeus = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  List<List<GameSymbol>> _strips = [];
  List<int> _targets = List.filled(Paylines.reels, 0);
  List<int> _stopMs = List.filled(Paylines.reels, 0);
  List<bool> _stopped = List.filled(Paylines.reels, true);
  Set<int> _anticipationReels = {};
  double _elapsedMs = 0;
  double _spinTotalMs = 0;

  /// Scatters visible on the settled grid, shown by the bonus tracker. Updated
  /// only once the reels stop so it never spoils the pending result.
  int _settledFish = 0;
  int _settledWheel = 0;

  SpinPhase _phase = SpinPhase.idle;
  SpinOutcome? _outcome;
  LineWin? _shownLine;
  int _shownLineIndex = 0;
  Timer? _lineTimer;
  Timer? _presentTimer;

  int _winDisplayed = 0;
  String _message = 'Line up 3 or more from the left to win';
  WinTier _bannerTier = WinTier.none;
  int _bannerAmount = 0;

  int _autoRemaining = 0;
  bool _autoInfinite = false;
  bool _busyWithBonus = false;

  @override
  void initState() {
    super.initState();
    _buildIdleGrid();
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShowTutorial());
  }

  @override
  void dispose() {
    _lineTimer?.cancel();
    _presentTimer?.cancel();
    _ticker.dispose();
    _clock.dispose();
    _pulse.dispose();
    _zeus.dispose();
    super.dispose();
  }

  Future<void> _maybeShowTutorial() async {
    final game = GameScope.read(context);
    if (game.seenTutorial) return;
    await game.markTutorialSeen();
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const HowToPlayScreen(firstRun: true)),
    );
  }

  void _buildIdleGrid() {
    final game = GameScope.read(context);
    final grid = game.slots.generateGrid();
    _strips = [
      for (var reel = 0; reel < Paylines.reels; reel++)
        buildStrip(finals: grid[reel], fillerCount: 0, random: _random),
    ];
    _targets = List.filled(Paylines.reels, 0);
    _stopMs = List.filled(Paylines.reels, 0);
    _clock.value = 0;
    _settledFish = _countScatters(grid, SymbolKind.fishScatter, Paylines.reels);
    _settledWheel = _countScatters(grid, SymbolKind.wheelScatter, Paylines.reels);
  }

  // ------------------------------------------------------------------- spin

  void _pressSpin() {
    if (_busyWithBonus) return;
    if (_phase == SpinPhase.spinning) {
      _quickStop();
      return;
    }
    if (_autoRemaining > 0 || _autoInfinite) {
      _stopAutoplay();
      return;
    }
    _startSpin();
  }

  void _quickStop() {
    // Pull every pending reel forward instead of waiting out the stagger.
    if (_stopMs.reduce(max) - _elapsedMs <= 220) return;
    _stopMs = [
      for (var reel = 0; reel < Paylines.reels; reel++)
        min(_stopMs[reel].toDouble(), _elapsedMs + 130 + reel * 55).round(),
    ];
    _spinTotalMs = _stopMs.reduce(max) + 120;
    Haptics.light();
  }

  void _startSpin() {
    final game = GameScope.read(context);
    if (!game.canSpin) {
      _stopAutoplay();
      if (game.needsRescue) {
        _showRescueDialog();
      } else {
        setState(() => _message = 'Not enough coins for this bet - lower it');
      }
      return;
    }

    _lineTimer?.cancel();
    _presentTimer?.cancel();

    final outcome = game.spin();
    if (outcome == null) return;

    // Anticipation: two scatters on the first three reels slows the rest down.
    final leadFish = _countScatters(outcome.grid, SymbolKind.fishScatter, 3);
    final leadWheel = _countScatters(outcome.grid, SymbolKind.wheelScatter, 3);
    final anticipate = leadFish >= 2 || leadWheel >= 2;

    final turbo = game.turboEnabled;
    final base = turbo
        ? <int>[300, 360, 420, 480, 540]
        : <int>[820, 990, 1160, 1330, 1500];
    if (anticipate) {
      base[3] += turbo ? 320 : 750;
      base[4] += turbo ? 700 : 1500;
    }

    setState(() {
      _outcome = outcome;
      _shownLine = null;
      _shownLineIndex = 0;
      _bannerTier = WinTier.none;
      _winDisplayed = 0;
      _phase = SpinPhase.spinning;
      _anticipationReels = anticipate ? {3, 4} : {};
      _stopMs = base;
      _stopped = List.filled(Paylines.reels, false);
      _message = anticipate ? 'Bonus symbols incoming...' : 'Good luck!';
      _strips = [
        for (var reel = 0; reel < Paylines.reels; reel++)
          buildStrip(
            finals: outcome.grid[reel],
            fillerCount: 14 + reel * 3 + (anticipate && reel >= 3 ? 14 : 0),
            random: _random,
          ),
      ];
      _targets = [
        for (var reel = 0; reel < Paylines.reels; reel++)
          14 + reel * 3 + (anticipate && reel >= 3 ? 14 : 0),
      ];
    });

    _pulse.stop();
    _elapsedMs = 0;
    _clock.value = 0;
    _spinTotalMs = base.reduce(max) + 160;
    _ticker.stop();
    _ticker.start();
    AudioManager.instance.play(Sfx.cast, volume: 0.35);
  }

  int _countScatters(List<List<GameSymbol>> grid, SymbolKind kind, int reels) {
    var n = 0;
    for (var reel = 0; reel < reels; reel++) {
      for (final s in grid[reel]) {
        if (s.kind == kind) n++;
      }
    }
    return n;
  }

  void _onTick(Duration elapsed) {
    _elapsedMs = elapsed.inMicroseconds / 1000.0;
    for (var reel = 0; reel < Paylines.reels; reel++) {
      if (!_stopped[reel] && _elapsedMs >= _stopMs[reel]) {
        _stopped[reel] = true;
        AudioManager.instance.play(Sfx.click, volume: 0.28);
        Haptics.light();
      }
    }
    if (_elapsedMs >= _spinTotalMs) {
      _elapsedMs = _spinTotalMs;
      _ticker.stop();
      _clock.value = _elapsedMs;
      _onReelsStopped();
      return;
    }
    _clock.value = _elapsedMs;
  }

  Future<void> _onReelsStopped() async {
    final outcome = _outcome;
    if (outcome == null || !mounted) return;
    final game = GameScope.read(context);

    if (outcome.zeusStruck) {
      _zeus.forward(from: 0);
      AudioManager.instance.play(Sfx.magic);
      Haptics.heavy();
      setState(() => _message = 'ZEUS STRIKE! Wilds unleashed');
      await Future<void>.delayed(const Duration(milliseconds: 700));
      if (!mounted) return;
    }

    final tier = tierFor(outcome.winMultiplier);
    final total = outcome.baseCoins.round();

    setState(() {
      _phase = SpinPhase.presenting;
      _winDisplayed = total;
      _settledFish = outcome.fishScatters;
      _settledWheel = outcome.wheelScatters;
    });

    if (total > 0) {
      game.creditWin(total);
      _pulse.repeat(reverse: true);
      Haptics.medium();
      AudioManager.instance.play(
        Sfx.victory,
        volume: tier.index >= WinTier.big.index ? 1.0 : 0.55,
      );
      setState(() => _message = _winMessage(outcome, tier));
      _startLineCycle(outcome);
    } else {
      setState(() => _message = 'No win - spin again');
    }

    if (tier.index >= WinTier.big.index) {
      setState(() {
        _bannerTier = tier;
        _bannerAmount = total;
      });
      return; // The banner's collect action resumes the flow.
    }

    _scheduleAfterPresentation(outcome);
  }

  String _winMessage(SpinOutcome outcome, WinTier tier) {
    if (outcome.trigger == BonusTrigger.fishing) {
      return 'ICE FISHING BONUS! ${outcome.fishScatters} golden fish';
    }
    if (outcome.trigger == BonusTrigger.wheel) {
      return 'TREASURE WHEEL! ${outcome.wheelScatters} wheels';
    }
    final lines = outcome.lineWins.length;
    return switch (tier) {
      WinTier.epic => 'EPIC! ${formatCoins(outcome.baseCoins)} coins',
      WinTier.mega => 'MEGA WIN on $lines line${lines == 1 ? '' : 's'}',
      WinTier.big => 'BIG WIN on $lines line${lines == 1 ? '' : 's'}',
      _ => 'Win on $lines line${lines == 1 ? '' : 's'}',
    };
  }

  void _startLineCycle(SpinOutcome outcome) {
    if (outcome.lineWins.isEmpty) return;
    _lineTimer?.cancel();
    // Show every paying line in turn, best first.
    _lineTimer = Timer.periodic(const Duration(milliseconds: 1050), (t) {
      if (!mounted) return;
      setState(() {
        _shownLine = outcome.lineWins[_shownLineIndex % outcome.lineWins.length];
        _shownLineIndex++;
      });
    });
    setState(() {
      _shownLine = outcome.lineWins.first;
      _shownLineIndex = 1;
    });
  }

  void _scheduleAfterPresentation(SpinOutcome outcome) {
    final hold = outcome.hasWin
        ? Duration(milliseconds: GameScope.read(context).turboEnabled ? 500 : 900)
        : const Duration(milliseconds: 220);
    _presentTimer?.cancel();
    _presentTimer = Timer(hold, () => _afterPresentation(outcome));
  }

  Future<void> _afterPresentation(SpinOutcome outcome) async {
    if (!mounted) return;
    _lineTimer?.cancel();
    _pulse.stop();
    setState(() {
      _shownLine = null;
      _phase = SpinPhase.idle;
    });

    if (outcome.trigger != BonusTrigger.none) {
      // Bonus rounds are hands-on, so autoplay always yields to the player.
      _stopAutoplay(silent: true);
      await _runBonuses(outcome);
      if (!mounted) return;
    }

    await _flushRewards();
    if (!mounted) return;

    if (_autoInfinite || _autoRemaining > 0) _advanceAutoplay();
  }

  Future<void> _runBonuses(SpinOutcome outcome) async {
    setState(() => _busyWithBonus = true);
    final game = GameScope.read(context);

    if (outcome.fishScatters >= 3) {
      game.registerBonusRound();
      await Navigator.of(context).push<void>(
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 520),
          pageBuilder: (_, _, _) =>
              FishingBonusScreen(scatters: outcome.fishScatters, totalBet: outcome.totalBet),
          transitionsBuilder: (_, animation, _, child) =>
              FadeTransition(opacity: animation, child: child),
        ),
      );
    }
    if (mounted && outcome.wheelScatters >= 3) {
      await Navigator.of(context).push<void>(
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 520),
          pageBuilder: (_, _, _) =>
              WheelBonusScreen(scatters: outcome.wheelScatters, totalBet: outcome.totalBet),
          transitionsBuilder: (_, animation, _, child) =>
              FadeTransition(opacity: animation, child: child),
        ),
      );
    }
    if (mounted) setState(() => _busyWithBonus = false);
  }

  /// Shows any level-up / achievement popups queued during the spin.
  Future<void> _flushRewards() async {
    final game = GameScope.read(context);
    final navigator = Navigator.of(context);
    while (mounted) {
      final level = game.takePendingLevelUp();
      if (level == null) break;
      await _showReward(navigator, _LevelUpDialog(level: level));
    }
    while (mounted) {
      final achievement = game.takePendingAchievement();
      if (achievement == null) break;
      if (game.isClaimed(achievement.id)) continue;
      await _showReward(navigator, _AchievementDialog(achievement: achievement));
    }
  }

  Future<void> _showReward(NavigatorState navigator, Widget dialog) {
    return navigator.push<void>(
      DialogRoute<void>(
        context: navigator.context,
        barrierColor: Palette.abyss.withValues(alpha: 0.82),
        builder: (_) => dialog,
      ),
    );
  }

  // -------------------------------------------------------------- autoplay

  void _stopAutoplay({bool silent = false}) {
    if (_autoRemaining == 0 && !_autoInfinite) return;
    setState(() {
      _autoRemaining = 0;
      _autoInfinite = false;
      if (!silent) _message = 'Autoplay stopped';
    });
  }

  /// Consumes one queued autoplay spin and schedules it.
  void _advanceAutoplay({bool immediate = false}) {
    final game = GameScope.read(context);
    if (!game.canSpin) {
      _stopAutoplay();
      if (game.needsRescue) _showRescueDialog();
      return;
    }
    if (!_autoInfinite) {
      if (_autoRemaining <= 0) return;
      setState(() => _autoRemaining--);
    }
    if (immediate) {
      _startSpin();
      return;
    }
    Timer(Duration(milliseconds: game.turboEnabled ? 140 : 280), () {
      if (mounted && _phase == SpinPhase.idle && !_busyWithBonus) _startSpin();
    });
  }

  void _openAutoplaySheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _AutoplaySheet(
        onPick: (count) {
          Navigator.of(context).pop();
          setState(() {
            _autoInfinite = count == -1;
            _autoRemaining = count == -1 ? 0 : count;
          });
          if (_phase == SpinPhase.idle) _advanceAutoplay(immediate: true);
        },
      ),
    );
  }

  void _showRescueDialog() {
    final game = GameScope.read(context);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Palette.abyss.withValues(alpha: 0.85),
      builder: (_) => _RescueDialog(
        amount: GameController.rescueGrant,
        onClaim: () {
          game.grantRescue();
          Navigator.of(context).pop();
        },
      ),
    );
  }

  // ----------------------------------------------------------------- layout

  @override
  Widget build(BuildContext context) {
    final game = GameScope.of(context);
    final size = MediaQuery.sizeOf(context);
    final compact = size.height < 720;

    return Scaffold(
      backgroundColor: const Color(0xFF0A0206),
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            Art.bgDeepRed,
            fit: BoxFit.cover,
            repeat: ImageRepeat.repeat,
            filterQuality: FilterQuality.low,
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xCC1A0509), Color(0x99100307), Color(0xEE0A0206)],
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                _TopBar(game: game, compact: compact),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
                  child: JackpotMeters(game: game, compact: compact),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Column(
                      children: [
                        Expanded(
                          flex: 6,
                          child: _Marquee(spinning: _phase == SpinPhase.spinning),
                        ),
                        _WinDisplay(amount: _winDisplayed, message: _message),
                        const SizedBox(height: 8),
                        _ReelFrame(
                          strips: _strips,
                          targets: _targets,
                          stopMs: _stopMs,
                          clock: _clock,
                          zeus: _zeus,
                          outcome: _outcome,
                          shownLine: _shownLine,
                          pulse: _pulse,
                          anticipation: _anticipationReels,
                          settled: _phase != SpinPhase.spinning,
                        ),
                        SizedBox(height: compact ? 6 : 10),
                        _BonusTracker(
                          fish: _settledFish,
                          wheel: _settledWheel,
                          compact: compact,
                        ),
                        const Spacer(flex: 2),
                      ],
                    ),
                  ),
                ),
                _ControlBar(
                  game: game,
                  phase: _phase,
                  autoRemaining: _autoInfinite
                      ? null
                      : (_autoRemaining > 0 ? _autoRemaining : null),
                  autoInfinite: _autoInfinite,
                  busy: _busyWithBonus,
                  onSpin: _pressSpin,
                  onAuto: (_autoRemaining > 0 || _autoInfinite)
                      ? _stopAutoplay
                      : _openAutoplaySheet,
                  compact: compact,
                ),
              ],
            ),
          ),
          if (_bannerTier != WinTier.none)
            Positioned.fill(
              child: WinBanner(
                tier: _bannerTier,
                amount: _bannerAmount,
                onDone: () {
                  final outcome = _outcome;
                  setState(() => _bannerTier = WinTier.none);
                  AudioManager.instance.play(Sfx.reward);
                  if (outcome != null) _scheduleAfterPresentation(outcome);
                },
              ),
            ),
        ],
      ),
    );
  }
}

// ============================================================ sub-widgets

class _TopBar extends StatelessWidget {
  const _TopBar({required this.game, required this.compact});

  final GameController game;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 0),
      child: Row(
        children: [
          RoundIconButton(
            icon: Icons.home_rounded,
            size: compact ? 38 : 42,
            tint: Palette.ember,
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CoinChip(coins: game.coins, fontSize: compact ? 15 : 16),
                const SizedBox(height: 3),
                LevelBar(
                  level: game.level,
                  progress: game.levelProgress,
                  width: double.infinity,
                  compact: true,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          RoundIconButton(
            icon: Icons.table_chart_rounded,
            size: compact ? 38 : 42,
            tint: Palette.ember,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const PaytableScreen()),
            ),
          ),
          const SizedBox(width: 6),
          RoundIconButton(
            icon: Icons.settings_rounded,
            size: compact ? 38 : 42,
            tint: Palette.ember,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
    );
  }
}

/// Branding panel above the reels: the Joker and Zeus peek in from behind
/// the cabinet on either side of the logo, heads and shoulders only.
class _Marquee extends StatelessWidget {
  const _Marquee({required this.spinning});

  final bool spinning;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxHeight < 50) return const SizedBox.shrink();
        final logoHeight = box.maxHeight.clamp(50.0, 220.0);
        // Zeus's robe is the widest of the two, so it sets the shared height
        // cap that keeps both mascots inside their side of the marquee.
        const jokerAspect = 398 / 1000;
        const zeusAspect = 561 / 1000;
        final widthBudget = box.maxWidth * 0.29;
        final maxPeekByWidth =
            widthBudget * _PeekingMascot.visibleFraction / zeusAspect;
        final peekHeight = min((box.maxHeight * 0.74).clamp(34.0, 150.0), maxPeekByWidth);
        return SizedBox(
          width: box.maxWidth,
          height: box.maxHeight,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned(
                left: 0,
                bottom: 0,
                child: _PeekingMascot(
                  asset: Art.jokerFront,
                  aspect: jokerAspect,
                  peekHeight: peekHeight,
                  fadeFromRight: false,
                  tiltAngle: 0.16,
                ),
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: _PeekingMascot(
                  asset: Art.zeusFront,
                  aspect: zeusAspect,
                  peekHeight: peekHeight,
                  fadeFromRight: true,
                  tiltAngle: -0.16,
                ),
              ),
              IgnorePointer(
                child: Opacity(
                  opacity: spinning ? 0.55 : 0.3,
                  child: Container(
                    width: logoHeight * 1.9,
                    height: logoHeight * 1.05,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          Palette.ember.withValues(alpha: 0.5),
                          Palette.ember.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Image.asset(Art.logo, height: logoHeight, fit: BoxFit.contain),
            ],
          ),
        );
      },
    );
  }
}

/// A cropped head-and-shoulders slice of a character, as if peeking up from
/// behind the reel cabinet rather than standing full height beside it. Fades
/// into the aurora glow on its outer edge so it reads as part of the scene.
///
/// The full art is rendered at its natural size and then only the top
/// [visibleFraction] of it is left on screen: an [OverflowBox] lets the
/// image grow past the small visible window and a [ClipRect] cuts the rest.
class _PeekingMascot extends StatelessWidget {
  const _PeekingMascot({
    required this.asset,
    required this.aspect,
    required this.peekHeight,
    required this.fadeFromRight,
    this.tiltAngle = 0,
  });

  final String asset;

  /// Natural width / height of the source art, so the crop keeps its shape.
  final double aspect;
  final double peekHeight;
  final bool fadeFromRight;

  /// Small lean in radians, pivoting at the base so the head tips toward
  /// the logo as if craning round the side of the cabinet.
  final double tiltAngle;

  static const double visibleFraction = 0.4;

  @override
  Widget build(BuildContext context) {
    final renderHeight = peekHeight / visibleFraction;
    final renderWidth = renderHeight * aspect;
    // The window itself must stay an upright, fixed rectangle so the crop
    // never swings outside the marquee (e.g. onto the win banner below).
    // Only the artwork inside is rotated, pivoting on the line where it
    // "disappears" behind the cabinet (the bottom edge of this window) so
    // just the head leans in while the shoulders stay put.
    final pivot = Alignment(0, -1 + 2 * visibleFraction);
    return IgnorePointer(
      child: SizedBox(
        width: renderWidth,
        height: peekHeight,
        child: ClipRect(
          child: OverflowBox(
            minWidth: renderWidth,
            maxWidth: renderWidth,
            minHeight: renderHeight,
            maxHeight: renderHeight,
            alignment: Alignment.topCenter,
            child: Transform.rotate(
              angle: tiltAngle,
              alignment: pivot,
              child: ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (rect) => LinearGradient(
                  begin: fadeFromRight ? Alignment.centerRight : Alignment.centerLeft,
                  end: fadeFromRight ? Alignment.centerLeft : Alignment.centerRight,
                  colors: const [Colors.transparent, Colors.white, Colors.white],
                  stops: const [0.0, 0.32, 1.0],
                ).createShader(rect),
                child: Opacity(
                  opacity: 0.95,
                  child: Image.asset(
                    asset,
                    width: renderWidth,
                    height: renderHeight,
                    fit: BoxFit.fill,
                    filterQuality: FilterQuality.medium,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Reminds the player what unlocks each bonus and lights up when scatters land.
class _BonusTracker extends StatelessWidget {
  const _BonusTracker({
    required this.fish,
    required this.wheel,
    required this.compact,
  });

  final int fish;
  final int wheel;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _BonusChip(
            asset: Symbols.fish.asset,
            label: 'ICE FISHING',
            landed: fish,
            tint: Palette.gold,
            compact: compact,
          ),
        ),
        SizedBox(width: compact ? 6 : 10),
        Expanded(
          child: _BonusChip(
            asset: Symbols.wheel.asset,
            label: 'TREASURE WHEEL',
            landed: wheel,
            tint: Palette.frost,
            compact: compact,
          ),
        ),
      ],
    );
  }
}

class _BonusChip extends StatelessWidget {
  const _BonusChip({
    required this.asset,
    required this.label,
    required this.landed,
    required this.tint,
    required this.compact,
  });

  final String asset;
  final String label;
  final int landed;
  final Color tint;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final hot = landed >= 2;
    final size = compact ? 26.0 : 30.0;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      padding: EdgeInsets.symmetric(horizontal: 8, vertical: compact ? 4 : 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: Palette.abyss.withValues(alpha: hot ? 0.72 : 0.45),
        border: Border.all(color: tint.withValues(alpha: hot ? 0.85 : 0.22), width: 1.2),
        boxShadow: hot
            ? [BoxShadow(color: tint.withValues(alpha: 0.3), blurRadius: 14)]
            : null,
      ),
      child: Row(
        children: [
          Image.asset(asset, height: size, width: size, fit: BoxFit.contain),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.label(9.5, color: Palette.ice, spacing: 0.8),
                ),
                Text(
                  landed >= 3 ? 'TRIGGERED!' : '$landed of 3 on screen',
                  style: AppText.label(
                    10,
                    color: hot ? tint : Palette.textMuted,
                    spacing: 0.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WinDisplay extends StatelessWidget {
  const _WinDisplay({required this.amount, required this.message});

  final int amount;
  final String message;

  @override
  Widget build(BuildContext context) {
    final won = amount > 0;
    return Column(
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(
              colors: won
                  ? [const Color(0xCC3A2A05), const Color(0xCC1A1203)]
                  : [const Color(0x995A1018), const Color(0x99220309)],
            ),
            border: Border.all(
              color: (won ? Palette.gold : Palette.ember)
                  .withValues(alpha: won ? 0.8 : 0.28),
              width: 1.4,
            ),
            boxShadow: won
                ? [BoxShadow(color: Palette.gold.withValues(alpha: 0.28), blurRadius: 18)]
                : null,
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      'WIN',
                      style: AppText.label(12, color: Palette.textMuted, spacing: 2),
                    ),
                  ),
                  const SizedBox(width: 10),
                  AnimatedCounter(
                    value: amount,
                    builder: (value) => Text(
                      formatExact(value),
                      style: AppText.number(
                        26,
                        color: won ? Palette.goldLight : Palette.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(
                height: 17,
                child: Text(
                  message,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.label(11.5, color: Palette.ice, spacing: 0.7),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ReelFrame extends StatelessWidget {
  const _ReelFrame({
    required this.strips,
    required this.targets,
    required this.stopMs,
    required this.clock,
    required this.zeus,
    required this.outcome,
    required this.shownLine,
    required this.pulse,
    required this.anticipation,
    required this.settled,
  });

  final List<List<GameSymbol>> strips;
  final List<int> targets;
  final List<int> stopMs;
  final ValueNotifier<double> clock;
  final AnimationController zeus;
  final SpinOutcome? outcome;
  final LineWin? shownLine;
  final AnimationController pulse;
  final Set<int> anticipation;
  final bool settled;

  static const double _gap = 3;

  /// Linear 0..1 timeline of one reel's spin.
  double _reelT(int reel) {
    if (strips.isEmpty) return 1;
    final stop = stopMs[reel].toDouble();
    if (stop <= 0) return 1;
    return (clock.value / stop).clamp(0.0, 1.0);
  }

  /// Fraction of the strip scrolled. Constant speed for most of the spin, then
  /// a short decelerating tail that overshoots the stop and springs back.
  static double _reelCurve(double t) {
    const knee = 0.78;
    const cruise = 0.86;
    if (t <= knee) return t * cruise / knee;
    final u = (t - knee) / (1 - knee);
    const c = 1.2;
    final p = u - 1;
    final back = p * p * ((c + 1) * p + c) + 1;
    return cruise + (1 - cruise) * back;
  }

  /// 0..1 velocity used for motion blur: flat while cruising, then ramps down.
  static double _reelSpeed(double t) {
    const knee = 0.78;
    if (t >= 1) return 0;
    if (t <= knee) return 1;
    return 1 - (t - knee) / (1 - knee);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final frameWidth = constraints.maxWidth;
        const border = 7.0;
        final inner = frameWidth - border * 2;
        final reelWidth = (inner - _gap * (Paylines.reels - 1)) / Paylines.reels;
        final cellHeight = reelWidth;
        final innerHeight = cellHeight * Paylines.rows;

        final winning = outcome?.winningCells ?? const {};
        final shown = shownLine?.positions.toSet();
        final zeusCells = outcome?.zeusCells.toSet() ?? const {};

        // The cabinet chrome is built once outside the animated subtree; only
        // the reel stack repaints per frame, inside its own layer.
        return Container(
          width: frameWidth,
          padding: const EdgeInsets.all(border),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: Palette.emberGradient,
            border: Border.all(color: Palette.gold.withValues(alpha: 0.55), width: 1.6),
            boxShadow: [
              BoxShadow(
                color: Palette.ember.withValues(alpha: 0.22),
                blurRadius: 26,
                spreadRadius: -6,
              ),
              const BoxShadow(color: Color(0xAA000916), offset: Offset(0, 8), blurRadius: 18),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: inner,
              height: innerHeight,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Image.asset(
                      Art.bgFelt,
                      fit: BoxFit.cover,
                      repeat: ImageRepeat.repeat,
                      filterQuality: FilterQuality.low,
                    ),
                  ),
                  Positioned.fill(
                    child: ColoredBox(color: const Color(0xFF150307).withValues(alpha: 0.55)),
                  ),
                  Positioned.fill(
                    child: RepaintBoundary(
                      child: AnimatedBuilder(
                        animation: Listenable.merge([clock, pulse, zeus]),
                        builder: (context, _) {
                          final pulseValue = pulse.value;
                          return Stack(
                            children: [
                              for (var reel = 0; reel < Paylines.reels; reel++)
                                Positioned(
                                  left: reel * (reelWidth + _gap),
                                  width: reelWidth,
                                  top: 0,
                                  height: innerHeight,
                                  child: ReelColumn(
                                    strip: strips.isEmpty ? const [] : strips[reel],
                                    targetIndex: targets[reel],
                                    progress: _reelCurve(_reelT(reel)),
                                    speed: _reelSpeed(_reelT(reel)),
                                    settled: _reelT(reel) >= 1,
                                    cellHeight: cellHeight,
                                    anticipating: anticipation.contains(reel) &&
                                        _reelT(reel) < 1,
                                    highlights: [
                                      for (var row = 0; row < Paylines.rows; row++)
                                        _highlightFor(
                                          reel,
                                          row,
                                          winning,
                                          shown,
                                          pulseValue,
                                        ),
                                    ],
                                    dimmed: [
                                      for (var row = 0; row < Paylines.rows; row++)
                                        shown != null &&
                                            !shown.contains(Point(reel, row)),
                                    ],
                                    electrified: [
                                      for (var row = 0; row < Paylines.rows; row++)
                                        zeusCells.contains(Point(reel, row))
                                            ? (1 - zeus.value).clamp(0.0, 1.0)
                                            : 0.0,
                                    ],
                                  ),
                                ),
                              if (settled && shownLine != null)
                                Positioned.fill(
                                  child: PaylineOverlay(
                                    win: shownLine,
                                    pulse: pulseValue,
                                    reelWidth: reelWidth,
                                    cellHeight: cellHeight,
                                    gap: _gap,
                                  ),
                                ),
                              if (zeus.isAnimating)
                                Positioned.fill(
                                  child: IgnorePointer(
                                    child: Opacity(
                                      opacity: (1 - zeus.value) * 0.55,
                                      child: const DecoratedBox(
                                        decoration: BoxDecoration(
                                          gradient: RadialGradient(
                                            colors: [
                                              Color(0xFFFFF3C4),
                                              Color(0x00FFF3C4),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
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

  double _highlightFor(
    int reel,
    int row,
    Set<Point<int>> winning,
    Set<Point<int>>? shown,
    double pulse,
  ) {
    if (!settled) return 0;
    final cell = Point(reel, row);
    if (shown != null) {
      return shown.contains(cell) ? 0.35 + pulse * 0.65 : 0.0;
    }
    return winning.contains(cell) ? 0.25 + pulse * 0.45 : 0.0;
  }
}

class _ControlBar extends StatelessWidget {
  const _ControlBar({
    required this.game,
    required this.phase,
    required this.autoRemaining,
    required this.autoInfinite,
    required this.busy,
    required this.onSpin,
    required this.onAuto,
    required this.compact,
  });

  final GameController game;
  final SpinPhase phase;
  final int? autoRemaining;
  final bool autoInfinite;
  final bool busy;
  final VoidCallback onSpin;
  final VoidCallback onAuto;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final spinning = phase == SpinPhase.spinning;
    final autoActive = autoRemaining != null || autoInfinite;
    final spinSize = compact ? 80.0 : 100.0;

    return Container(
      padding: EdgeInsets.fromLTRB(10, compact ? 4 : 8, 10, compact ? 4 : 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFF0A0206).withValues(alpha: 0.0),
            const Color(0xFF0A0206).withValues(alpha: 0.75),
          ],
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: _BetSelector(
              bet: game.bet,
              canDecrease: game.betIndex > 0 && !spinning,
              canIncrease:
                  game.betIndex < GameController.betLevels.length - 1 && !spinning,
              onDecrease: () => game.changeBet(-1),
              onIncrease: () => game.changeBet(1),
              onMax: spinning ? null : game.setMaxBet,
              compact: compact,
            ),
          ),
          SpinButton(
            size: spinSize,
            spinning: spinning,
            enabled: !busy,
            autoRemaining: autoRemaining,
            onPressed: onSpin,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                GameButton(
                  label: autoActive ? 'STOP' : 'AUTO',
                  icon: autoActive ? Icons.pause_rounded : Icons.all_inclusive_rounded,
                  kind: autoActive ? ButtonStyleKind.danger : ButtonStyleKind.ember,
                  height: compact ? 36 : 40,
                  width: compact ? 96 : 104,
                  fontSize: 13,
                  enabled: !busy,
                  onPressed: onAuto,
                ),
                const SizedBox(height: 6),
                GameButton(
                  label: game.turboEnabled ? 'TURBO ON' : 'TURBO',
                  icon: Icons.bolt_rounded,
                  kind: game.turboEnabled ? ButtonStyleKind.gold : ButtonStyleKind.ghost,
                  height: compact ? 36 : 40,
                  width: compact ? 96 : 104,
                  fontSize: 12,
                  onPressed: () => game.setTurbo(!game.turboEnabled),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BetSelector extends StatelessWidget {
  const _BetSelector({
    required this.bet,
    required this.canDecrease,
    required this.canIncrease,
    required this.onDecrease,
    required this.onIncrease,
    required this.onMax,
    required this.compact,
  });

  final int bet;
  final bool canDecrease;
  final bool canIncrease;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;
  final VoidCallback? onMax;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: Palette.panel.withValues(alpha: 0.9),
            border: Border.all(color: Palette.ember.withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              _Step(icon: Icons.remove_rounded, enabled: canDecrease, onTap: onDecrease),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      'TOTAL BET',
                      style: AppText.label(8, color: Palette.textMuted, spacing: 1),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        formatExact(bet),
                        style: AppText.number(compact ? 15 : 17),
                      ),
                    ),
                  ],
                ),
              ),
              _Step(icon: Icons.add_rounded, enabled: canIncrease, onTap: onIncrease),
            ],
          ),
        ),
        const SizedBox(height: 6),
        GameButton(
          label: 'MAX BET',
          kind: ButtonStyleKind.ghost,
          height: compact ? 36 : 40,
          width: compact ? 96 : 104,
          fontSize: 12,
          enabled: onMax != null,
          onPressed: onMax,
        ),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.icon, required this.enabled, required this.onTap});

  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: enabled
          ? () {
              AudioManager.instance.click();
              Haptics.tap();
              onTap();
            }
          : null,
      child: Opacity(
        opacity: enabled ? 1 : 0.35,
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: Palette.dangerGradient,
            border: Border.all(color: Palette.emberDeep, width: 1.2),
          ),
          child: Icon(icon, size: 18, color: const Color(0xFFFFF3E6)),
        ),
      ),
    );
  }
}

class _AutoplaySheet extends StatelessWidget {
  const _AutoplaySheet({required this.onPick});

  final void Function(int count) onPick;

  @override
  Widget build(BuildContext context) {
    const options = [10, 25, 50, 100, -1];
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: FrostPanel(
          accent: Palette.ember,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SectionTitle('Autoplay'),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  for (final o in options)
                    GameButton(
                      label: o == -1 ? 'UNTIL STOPPED' : '$o SPINS',
                      kind: o == -1 ? ButtonStyleKind.gold : ButtonStyleKind.danger,
                      height: 46,
                      width: o == -1 ? 200 : 140,
                      fontSize: 14,
                      onPressed: () => onPick(o),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Autoplay stops automatically when a bonus is triggered\nor the balance runs low.',
                textAlign: TextAlign.center,
                style: AppText.copy(11.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RescueDialog extends StatelessWidget {
  const _RescueDialog({required this.amount, required this.onClaim});

  final int amount;
  final VoidCallback onClaim;

  @override
  Widget build(BuildContext context) {
    return FrostDialog(
      accent: Palette.win,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(Art.fishermanFront, height: 130),
          const SizedBox(height: 10),
          Text('OUT OF COINS', style: AppText.title(20, color: Palette.goldLight)),
          const SizedBox(height: 8),
          Text(
            'Here is a fresh stack so the fishing never stops.',
            textAlign: TextAlign.center,
            style: AppText.copy(12.5),
          ),
          const SizedBox(height: 12),
          Text('+${formatExact(amount)}', style: AppText.number(30)),
          const SizedBox(height: 16),
          GameButton(
            label: 'CLAIM COINS',
            kind: ButtonStyleKind.green,
            width: 210,
            height: 50,
            onPressed: onClaim,
          ),
        ],
      ),
    );
  }
}

class _LevelUpDialog extends StatelessWidget {
  const _LevelUpDialog({required this.level});

  final int level;

  @override
  Widget build(BuildContext context) {
    return FrostDialog(
      accent: Palette.ember,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(Art.badgeMinor, height: 110),
          const SizedBox(height: 10),
          Text('LEVEL UP!', style: AppText.title(24, color: Palette.goldLight)),
          const SizedBox(height: 6),
          Text(
            'Level $level - ${Progression.rankFor(level)}',
            style: AppText.label(14, color: Palette.frost),
          ),
          const SizedBox(height: 10),
          Text(
            '+${formatExact(Progression.levelReward(level))} bonus coins',
            style: AppText.number(20),
          ),
          const SizedBox(height: 16),
          GameButton(
            label: 'NICE',
            width: 170,
            height: 46,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}

class _AchievementDialog extends StatelessWidget {
  const _AchievementDialog({required this.achievement});

  final Achievement achievement;

  @override
  Widget build(BuildContext context) {
    return FrostDialog(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(achievement.icon, height: 100),
          const SizedBox(height: 10),
          Text('PRIZE UNLOCKED', style: AppText.title(18, color: Palette.goldLight)),
          const SizedBox(height: 6),
          Text(achievement.title, style: AppText.title(20)),
          const SizedBox(height: 6),
          Text(
            achievement.description,
            textAlign: TextAlign.center,
            style: AppText.copy(12),
          ),
          const SizedBox(height: 12),
          GameButton(
            label: 'CLAIM +${formatCoins(achievement.reward)}',
            kind: ButtonStyleKind.green,
            width: 220,
            height: 48,
            onPressed: () {
              GameScope.read(context).claimAchievement(achievement);
              Navigator.of(context).pop();
            },
          ),
        ],
      ),
    );
  }
}
