import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_assets.dart';
import '../core/app_text.dart';
import '../core/audio_manager.dart';
import '../core/formatting.dart';
import '../core/palette.dart';
import '../main.dart';
import '../widgets/coin_icon.dart';
import '../widgets/frost_panel.dart';
import '../widgets/game_button.dart';
import '../widgets/hud.dart';
import '../widgets/jackpot_meters.dart';
import '../widgets/snowfall.dart';
import 'achievements_screen.dart';
import 'how_to_play_screen.dart';
import 'paytable_screen.dart';
import 'settings_screen.dart';
import 'slot_screen.dart';
import 'stats_screen.dart';
import 'web_page_screen.dart';

class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key});

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> with TickerProviderStateMixin {
  late final AnimationController _float = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4200),
  )..repeat(reverse: true);

  Timer? _chestTimer;

  @override
  void initState() {
    super.initState();
    _chestTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _chestTimer?.cancel();
    _float.dispose();
    super.dispose();
  }

  void _open(Widget page) {
    AudioManager.instance.play(Sfx.menuOpen);
    Navigator.of(context).push(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 300),
        reverseTransitionDuration: const Duration(milliseconds: 240),
        pageBuilder: (_, _, _) => page,
        transitionsBuilder: (_, animation, _, child) => FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween(
              begin: const Offset(0, 0.03),
              end: Offset.zero,
            ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOut)),
            child: child,
          ),
        ),
      ),
    );
  }

  void _openChest() {
    final game = GameScope.read(context);
    final reward = game.openChest();
    if (reward <= 0) return;
    showDialog<void>(
      context: context,
      barrierColor: Palette.abyss.withValues(alpha: 0.8),
      builder: (_) => _ChestDialog(reward: reward, streak: game.chestStreak),
    );
  }

  @override
  Widget build(BuildContext context) {
    final game = GameScope.of(context);
    final size = MediaQuery.sizeOf(context);
    final compact = size.height < 700;

    return Scaffold(
      backgroundColor: Palette.abyss,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            Art.loadingPortrait,
            fit: BoxFit.cover,
            alignment: Alignment.topCenter,
            filterQuality: FilterQuality.medium,
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Palette.abyss.withValues(alpha: 0.35),
                  Palette.abyss.withValues(alpha: 0.62),
                  Palette.abyss.withValues(alpha: 0.96),
                ],
                stops: const [0.0, 0.45, 0.85],
              ),
            ),
          ),
          const Snowfall(count: 48, opacity: 0.7),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      CoinChip(coins: game.coins, fontSize: 16),
                      const Spacer(),
                      RoundIconButton(
                        icon: game.soundEnabled
                            ? Icons.volume_up_rounded
                            : Icons.volume_off_rounded,
                        size: 40,
                        active: game.soundEnabled,
                        onPressed: () => game.setSound(!game.soundEnabled),
                      ),
                      const SizedBox(width: 8),
                      RoundIconButton(
                        icon: Icons.settings_rounded,
                        size: 40,
                        onPressed: () => _open(const SettingsScreen()),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  LevelBar(
                    level: game.level,
                    progress: game.levelProgress,
                    width: double.infinity,
                  ),
                  const Spacer(flex: 3),
                  AnimatedBuilder(
                    animation: _float,
                    builder: (_, child) => Transform.translate(
                      offset: Offset(0, -6 + _float.value * 12),
                      child: child,
                    ),
                    child: Image.asset(
                      Art.logo,
                      width: size.width * (compact ? 0.62 : 0.74),
                      filterQuality: FilterQuality.medium,
                    ),
                  ),
                  const Spacer(flex: 2),
                  JackpotMeters(game: game, compact: compact),
                  const SizedBox(height: 14),
                  GameButton(
                    label: 'PLAY',
                    icon: Icons.play_arrow_rounded,
                    height: compact ? 58 : 66,
                    width: double.infinity,
                    fontSize: compact ? 24 : 27,
                    onPressed: () => _open(const SlotScreen()),
                  ),
                  const SizedBox(height: 10),
                  _ChestButton(
                    ready: game.chestReady,
                    remaining: game.chestRemaining,
                    reward: game.chestReward,
                    onPressed: game.chestReady ? _openChest : null,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: GameButton(
                          label: 'PRIZES',
                          icon: Icons.emoji_events_rounded,
                          kind: ButtonStyleKind.ghost,
                          height: 48,
                          fontSize: 14,
                          badge: game.claimableCount > 0
                              ? _NotificationDot(count: game.claimableCount)
                              : null,
                          onPressed: () => _open(const AchievementsScreen()),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: GameButton(
                          label: 'PAYS',
                          icon: Icons.table_chart_rounded,
                          kind: ButtonStyleKind.ghost,
                          height: 48,
                          fontSize: 14,
                          onPressed: () => _open(const PaytableScreen()),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: GameButton(
                          label: 'STATS',
                          icon: Icons.bar_chart_rounded,
                          kind: ButtonStyleKind.ghost,
                          height: 48,
                          fontSize: 14,
                          onPressed: () => _open(const StatsScreen()),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  GameButton(
                    label: 'HOW TO PLAY',
                    icon: Icons.help_outline_rounded,
                    kind: ButtonStyleKind.ice,
                    height: 46,
                    width: double.infinity,
                    fontSize: 15,
                    onPressed: () => _open(const HowToPlayScreen()),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    alignment: WrapAlignment.center,
                    children: [
                      _FooterLink(
                        label: 'Privacy Policy',
                        onTap: () => _open(
                          const WebPageScreen(
                            title: 'Privacy Policy',
                            url: 'https://wintertreasurequest.store/privacy-policy.html',
                          ),
                        ),
                      ),
                      Text('  ·  ', style: AppText.copy(11)),
                      _FooterLink(
                        label: 'Support',
                        onTap: () => _open(
                          const WebPageScreen(
                            title: 'Support',
                            url: 'https://wintertreasurequest.store/support.html',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChestButton extends StatelessWidget {
  const _ChestButton({
    required this.ready,
    required this.remaining,
    required this.reward,
    required this.onPressed,
  });

  final bool ready;
  final Duration remaining;
  final int reward;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return GameButton(
      label: ready
          ? 'FREE CHEST  +${formatCoins(reward)}'
          : 'NEXT CHEST IN ${formatDuration(remaining)}',
      icon: ready ? Icons.card_giftcard_rounded : Icons.lock_clock_rounded,
      kind: ready ? ButtonStyleKind.green : ButtonStyleKind.ghost,
      height: 50,
      width: double.infinity,
      fontSize: 16,
      enabled: ready,
      onPressed: onPressed,
    );
  }
}

class _NotificationDot extends StatelessWidget {
  const _NotificationDot({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: Palette.danger,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Palette.frost, width: 1.2),
      ),
      child: Text('$count', style: AppText.label(10, color: Colors.white, spacing: 0)),
    );
  }
}

class _FooterLink extends StatelessWidget {
  const _FooterLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Text(
          label,
          style: AppText.copy(11.5, color: Palette.ice).copyWith(
            decoration: TextDecoration.underline,
            decorationColor: Palette.ice.withValues(alpha: 0.5),
          ),
        ),
      ),
    );
  }
}

class _ChestDialog extends StatelessWidget {
  const _ChestDialog({required this.reward, required this.streak});

  final int reward;
  final int streak;

  @override
  Widget build(BuildContext context) {
    return FrostDialog(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const AnimatedCoinIcon(size: 76),
          const SizedBox(height: 14),
          Text('FREE CHEST OPENED', style: AppText.title(19, color: Palette.goldLight)),
          const SizedBox(height: 8),
          Text(
            '+${formatExact(reward)}',
            style: AppText.number(34).copyWith(
              shadows: AppText.glow(Palette.gold, blur: 18, opacity: 0.55),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Daily streak: $streak\nCome back in 4 hours for more.',
            textAlign: TextAlign.center,
            style: AppText.copy(12.5),
          ),
          const SizedBox(height: 16),
          GameButton(
            label: 'COLLECT',
            width: 180,
            height: 48,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}
