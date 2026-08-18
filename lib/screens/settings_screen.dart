import 'package:flutter/material.dart';

import '../core/app_text.dart';
import '../core/audio_manager.dart';
import '../core/haptics.dart';
import '../core/palette.dart';
import '../main.dart';
import '../widgets/frost_panel.dart';
import '../widgets/game_button.dart';
import 'web_page_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  static const privacyUrl = 'https://wintertreasurequest.store/privacy-policy.html';
  static const supportUrl = 'https://wintertreasurequest.store/support.html';

  @override
  Widget build(BuildContext context) {
    final game = GameScope.of(context);

    return Scaffold(
      body: FrostScaffold(
        title: 'Settings',
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            const SectionTitle('Game'),
            const SizedBox(height: 10),
            FrostPanel(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: Column(
                children: [
                  _ToggleRow(
                    icon: Icons.volume_up_rounded,
                    title: 'Sound effects',
                    subtitle: 'Reel clicks, wins and bonus audio',
                    value: game.soundEnabled,
                    onChanged: (v) {
                      game.setSound(v);
                      if (v) AudioManager.instance.click();
                    },
                  ),
                  const _Divider(),
                  _ToggleRow(
                    icon: Icons.vibration_rounded,
                    title: 'Vibration',
                    subtitle: 'Haptic feedback on spins and wins',
                    value: game.hapticsEnabled,
                    onChanged: (v) {
                      game.setHaptics(v);
                      if (v) Haptics.medium();
                    },
                  ),
                  const _Divider(),
                  _ToggleRow(
                    icon: Icons.bolt_rounded,
                    title: 'Turbo spin',
                    subtitle: 'Much faster reels and shorter win animations',
                    value: game.turboEnabled,
                    onChanged: game.setTurbo,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const SectionTitle('Legal & help'),
            const SizedBox(height: 10),
            GameButton(
              label: 'PRIVACY POLICY',
              icon: Icons.privacy_tip_rounded,
              kind: ButtonStyleKind.ice,
              width: double.infinity,
              height: 52,
              fontSize: 16,
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const WebPageScreen(
                    title: 'Privacy Policy',
                    url: privacyUrl,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            GameButton(
              label: 'SUPPORT',
              icon: Icons.support_agent_rounded,
              kind: ButtonStyleKind.ice,
              width: double.infinity,
              height: 52,
              fontSize: 16,
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const WebPageScreen(
                    title: 'Support',
                    url: supportUrl,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            const SectionTitle('Progress'),
            const SizedBox(height: 10),
            FrostPanel(
              accent: Palette.danger,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Reset everything', style: AppText.title(15)),
                  const SizedBox(height: 4),
                  Text(
                    'Clears your balance, level, statistics, prizes and jackpot '
                    'meters, then restarts with a fresh bankroll.',
                    style: AppText.copy(11.5),
                  ),
                  const SizedBox(height: 12),
                  GameButton(
                    label: 'RESET PROGRESS',
                    icon: Icons.restart_alt_rounded,
                    kind: ButtonStyleKind.danger,
                    width: double.infinity,
                    height: 46,
                    fontSize: 15,
                    onPressed: () => _confirmReset(context),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Center(
              child: Column(
                children: [
                  Text(
                    'Winter Treasure Quest',
                    style: AppText.title(14, color: Palette.goldLight),
                  ),
                  const SizedBox(height: 3),
                  Text('Version 1.0.0', style: AppText.copy(11)),
                  const SizedBox(height: 8),
                  Text(
                    'This game is intended for an adult audience and is for\n'
                    'entertainment purposes only. It does not offer real money\n'
                    'gambling or an opportunity to win real money or prizes.\n'
                    'Practice or success at social casino gaming does not imply\n'
                    'future success at real money gambling.',
                    textAlign: TextAlign.center,
                    style: AppText.copy(10.5),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmReset(BuildContext context) {
    showDialog<void>(
      context: context,
      barrierColor: Palette.abyss.withValues(alpha: 0.85),
      builder: (dialogContext) => FrostDialog(
        accent: Palette.danger,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.warning_amber_rounded, size: 46, color: Palette.danger),
            const SizedBox(height: 10),
            Text('Are you sure?', style: AppText.title(19)),
            const SizedBox(height: 8),
            Text(
              'This cannot be undone.',
              textAlign: TextAlign.center,
              style: AppText.copy(12.5),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: GameButton(
                    label: 'CANCEL',
                    kind: ButtonStyleKind.ghost,
                    height: 46,
                    fontSize: 14,
                    onPressed: () => Navigator.of(dialogContext).pop(),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: GameButton(
                    label: 'RESET',
                    kind: ButtonStyleKind.danger,
                    height: 46,
                    fontSize: 14,
                    onPressed: () {
                      GameScope.read(context).resetProgress();
                      Navigator.of(dialogContext).pop();
                      Navigator.of(context).maybePop();
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: (value ? Palette.cyan : Palette.frame).withValues(alpha: 0.25),
                border: Border.all(
                  color: (value ? Palette.cyan : Palette.frame).withValues(alpha: 0.7),
                ),
              ),
              child: Icon(icon, size: 20, color: value ? Palette.cyan : Palette.textMuted),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppText.label(13.5)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: AppText.copy(11)),
                ],
              ),
            ),
            Switch(
              value: value,
              onChanged: onChanged,
              activeThumbColor: Palette.frost,
              activeTrackColor: Palette.iceDeep,
              inactiveThumbColor: Palette.textMuted,
              inactiveTrackColor: Palette.panel,
            ),
          ],
        ),
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) =>
      Divider(height: 1, color: Palette.frame.withValues(alpha: 0.6));
}
