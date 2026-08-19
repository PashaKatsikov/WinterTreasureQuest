import 'dart:async';
import 'dart:io';

import 'config/relay_config.dart';
import 'core/landing.dart';
import '../notifications/push_bridge.dart';
import 'wire/attribution_pulse.dart';
import 'wire/beacon_keystore.dart';
import 'wire/inline_beacon.dart';
import 'wire/pulse_probe.dart';
import 'wire/verdict_call.dart';

// ============================================================
// RELAY COORDINATOR — single entry point for the boot decision
// ============================================================
// One method: `decide(onProgress)` returns a `Landing` sealed
// type. The boot screen destructures via `switch (landing)` and
// only there decides which route to push. No routing logic lives
// anywhere else in the codebase.
//
// The decision pipeline branches on the persisted [RouteMemory]:
//
//   undecided (first launch)
//     ├─ no adapter / no DNS → OfflineLanding   (immediately)
//     ├─ verdict approved    → save portal → PortalLanding(url)
//     └─ verdict rejected    → save native → GameLanding
//
//   portal (was in the WebView — gray / non-organic)
//     ├─ no adapter / no DNS → OfflineLanding   (immediately;
//     │                        never skip this via a cached URL)
//     ├─ cold-tap URL        → PortalLanding(url, coldTap: true)
//     ├─ fresh cached URL    → PortalLanding(cachedUrl)
//     ├─ verdict approved    → PortalLanding(freshUrl)
//     ├─ verdict rejected but cache exists
//     │                      → PortalLanding(cachedUrl)
//     └─ otherwise           → OfflineLanding
//
//   native (was in the game — organic)
//     ├─ no adapter / no DNS → GameLanding      (never nowifi)
//     ├─ verdict approved    → save portal → PortalLanding(url)
//     └─ verdict rejected    → GameLanding
//
// Concurrent boots are de-duplicated — the coordinator caches the
// in-flight future so two synchronous `decide()` calls (e.g. the
// boot screen briefly building twice) do not fire two verdict
// POSTs. The cache clears on completion so a Retry from the
// offline stage re-runs the pipeline in full.
// ============================================================

class RelayCoordinator {
  RelayCoordinator({
    required this.keystore,
    required this.probe,
    required this.pulse,
    required this.verdict,
    required this.alerts,
  });

  final BeaconKeystore keystore;
  final PulseProbe probe;
  final AttributionPulse pulse;
  final VerdictCall verdict;
  final AlertChannel alerts;

  Future<Landing>? _inFlight;

  Future<Landing> decide({void Function(double)? onProgress}) {
    return _inFlight ??= _decide(onProgress ?? (_) {})
        .whenComplete(() => _inFlight = null);
  }

  Future<Landing> _decide(void Function(double) onProgress) async {
    if (!RelayConfig.credentialsReady) {
      onProgress(1);
      return const GameLanding();
    }

    alerts.onTokenChanged = _refreshOnTokenChange;

    final RouteMemory route = keystore.route;

    // Organic (white game) users never need a network on subsequent
    // launches and must never see the no-wifi screen.
    if (route == RouteMemory.native) {
      return _decideReturningGame(onProgress);
    }

    // First launch + gray (portal) users: no network → no-wifi
    // immediately, before any loading-bar fill or attribution wait.
    if (!await probe.hasAdapter() || !await probe.canDialOut()) {
      return const OfflineLanding(returnsToGame: false);
    }

    // ── Cold-boot push tap: correctness contract ────────────────
    // A URL previously stashed by an earlier session and never
    // consumed (e.g. the app was killed before boot() finished) must
    // NOT hijack THIS launch. So we (1) purge any stale pending URL,
    // (2) boot the alert channel — which awaits getInitialMessage()
    // and, if the launch intent carried a fresh notification, stashes
    // THIS session's URL, (3) consume whatever `alerts.boot()` just
    // wrote. This guarantees the routed URL always matches the
    // notification the user just tapped, never the previous one.
    await keystore.stashPendingUrl(null);
    try {
      await alerts.boot();
    } catch (_) {}
    final String? coldTapUrl = await InlineBeacon.consume(keystore);
    if (coldTapUrl != null && coldTapUrl.isNotEmpty) {
      await keystore.saveRoute(RouteMemory.portal);
      unawaited(_fireAndForget());
      onProgress(1);
      return PortalLanding(coldTapUrl, coldTap: true);
    }

    onProgress(0.15);
    return switch (route) {
      RouteMemory.undecided => _decideFirstLaunch(onProgress),
      RouteMemory.portal => _decideReturningPortal(onProgress),
      RouteMemory.native => _decideReturningGame(onProgress),
    };
  }

  Future<Landing> _decideFirstLaunch(void Function(double) onProgress) async {
    onProgress(0.3);
    try {
      await alerts.boot();
    } catch (_) {}
    onProgress(0.5);
    await pulse.start();
    await pulse.awaitSignals(
      installSeconds: RelayConfig.firstInstallAwaitSeconds,
    );
    onProgress(0.75);
    final Verdict answer = await _requestVerdict();
    onProgress(1);
    if (answer.hasDestination) {
      await keystore.saveRoute(RouteMemory.portal);
      return PortalLanding(answer.url!);
    }
    await keystore.saveRoute(RouteMemory.native);
    return const GameLanding();
  }

  Future<Landing> _decideReturningPortal(
    void Function(double) onProgress,
  ) async {
    final String? pending = await keystore.consumePendingUrl();
    if (pending != null && pending.isNotEmpty) {
      onProgress(1);
      return PortalLanding(pending);
    }
    final String? cached = await keystore.cachedDestination();
    if (cached != null && !keystore.cachedDestinationExpired) {
      onProgress(1);
      return PortalLanding(cached);
    }

    await Future.wait<void>(<Future<void>>[
      alerts.boot(),
      pulse.start(),
    ]);
    onProgress(0.6);
    await pulse.awaitSignals(
      installSeconds: RelayConfig.returningInstallAwaitSeconds,
    );
    final Verdict answer = await _requestVerdict();
    onProgress(1);
    if (answer.hasDestination) return PortalLanding(answer.url!);
    if (cached != null) return PortalLanding(cached);
    return const OfflineLanding(returnsToGame: false);
  }

  Future<Landing> _decideReturningGame(
    void Function(double) onProgress,
  ) async {
    // White-game users play offline. Only refresh the verdict when
    // a network is actually available — never route them to nowifi.
    if (!await probe.hasAdapter() || !await probe.canDialOut()) {
      onProgress(1);
      return const GameLanding();
    }
    await Future.wait<void>(<Future<void>>[
      alerts.boot(),
      pulse.start(),
    ]);
    onProgress(0.55);
    await pulse.awaitSignals(
      installSeconds: RelayConfig.returningInstallAwaitSeconds,
    );
    final Verdict answer = await _requestVerdict();
    onProgress(1);
    if (!answer.hasDestination) return const GameLanding();
    await keystore.saveRoute(RouteMemory.portal);
    return PortalLanding(answer.url!);
  }

  Future<Verdict> _requestVerdict({String? token}) async {
    final Map<String, dynamic> body = await pulse.compose(
      locale: Platform.localeName.replaceAll('-', '_'),
      pushToken: token ?? alerts.token,
    );
    return verdict.ask(body);
  }

  Future<void> _fireAndForget() async {
    try {
      await Future.wait<void>(<Future<void>>[
        alerts.boot(),
        pulse.start(),
      ]);
      await pulse.awaitSignals(
        installSeconds: RelayConfig.returningInstallAwaitSeconds,
      );
      await _requestVerdict();
    } catch (_) {}
  }

  Future<void> _refreshOnTokenChange(String token) async {
    try {
      await _requestVerdict(token: token);
    } catch (_) {}
  }
}
