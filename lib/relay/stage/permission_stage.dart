import 'package:flutter/material.dart';

import '../../app/relay_buttons.dart';
import '../../app_assets.dart';
import '../../notifications/push_bridge.dart';
import '../wire/beacon_keystore.dart';
import 'portal_stage.dart';

/// One-shot push opt-in promo shown before the portal (only when
/// `keystore.shouldInvitePermission` is true — first time, or after
/// the snooze window expired).
class PermissionStage extends StatefulWidget {
  const PermissionStage({
    super.key,
    required this.keystore,
    required this.alerts,
    required this.destinationUrl,
  });

  final BeaconKeystore keystore;
  final AlertChannel alerts;
  final String destinationUrl;

  @override
  State<PermissionStage> createState() => _PermissionStageState();
}

class _PermissionStageState extends State<PermissionStage> {
  // Skip re-invites the user after exactly 2 days 23 hours — a spec
  // set by the operator, deliberately different from
  // `RelayConfig.permissionSnoozeSeconds` (which drives other
  // cool-down policies).
  static const int _skipSnoozeSeconds =
      2 * 24 * 3600 + 23 * 3600; // 2d 23h = 255 600 s

  Future<void> _accept() async {
    // Retire the promo forever the moment Accept is pressed — the
    // system dialog's answer no longer matters. If the user later
    // denies at OS level they can re-enable notifications from the
    // app-info screen, but this promo will not resurface.
    await widget.keystore.markPromoDismissedForever();
    await widget.alerts.askPermission();
    if (mounted) _forward();
  }

  Future<void> _skip() async {
    final int untilUnix =
        DateTime.now().millisecondsSinceEpoch ~/ 1000 + _skipSnoozeSeconds;
    await widget.keystore.writePermissionSnoozeUntil(untilUnix);
    if (mounted) _forward();
  }

  void _forward() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => PortalStage(
          url: widget.destinationUrl,
          keystore: widget.keystore,
          alerts: widget.alerts,
        ),
      ),
    );
  }

  Widget _buildPortraitColumn(Size size) {
    final double w = size.width * 0.7;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        RelayPillButton(
          label: 'Accept',
          width: w,
          onTap: _accept,
        ),
        const SizedBox(height: 14),
        RelayPillButton(
          label: 'Skip',
          width: w,
          tone: RelayPillTone.ghost,
          onTap: _skip,
        ),
      ],
    );
  }

  Widget _buildLandscapeRow(Size size) {
    // Landscape base was 34 % of screen width. Shrink both buttons
    // 20 % (side-by-side breathing room) + a further 10 % per the
    // latest operator adjustment → final factor 0.34 * 0.8 * 0.9.
    final double w = size.width * 0.34 * 0.8 * 0.9;
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        RelayPillButton(
          label: 'Accept',
          compact: true,
          width: w * 1.05,
          onTap: _accept,
        ),
        const SizedBox(width: 18),
        RelayPillButton(
          label: 'Skip',
          compact: true,
          width: w,
          tone: RelayPillTone.ghost,
          onTap: _skip,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final Size size = MediaQuery.of(context).size;
    final bool landscape =
        MediaQuery.of(context).orientation == Orientation.landscape;
    final String bg = landscape
        ? AppAssets.horizontalNotifications
        : AppAssets.verticalNotifications;

    return Scaffold(
      backgroundColor: const Color(0xFF0E2238),
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Image.asset(bg,
              fit: BoxFit.cover, width: size.width, height: size.height),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.center,
                end: Alignment.bottomCenter,
                colors: <Color>[Colors.transparent, Color(0x88000000)],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: size.height * (landscape ? 0.06 : 0.08),
            // Wrap in `Center` so the button row/column is horizontally
            // centred against the WHOLE screen — the previous 8 % side
            // margins introduced by `Positioned(left:, right:)` were
            // asymmetric on notched landscape devices after cut-out
            // mode was enabled and pulled the row off-centre.
            child: Center(
              child: landscape
                  ? _buildLandscapeRow(size)
                  : _buildPortraitColumn(size),
            ),
          ),
        ],
      ),
    );
  }
}
