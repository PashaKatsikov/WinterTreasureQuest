import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'boot/boot_screen.dart';
import 'core/app_text.dart';
import 'core/orientation_service.dart';
import 'core/palette.dart';
import 'game/game_controller.dart';
import 'relay/relay_coordinator.dart';
import 'relay/wire/alert_channel.dart';
import 'relay/wire/attribution_pulse.dart';
import 'relay/wire/beacon_keystore.dart';
import 'relay/wire/device_signature.dart';
import 'relay/wire/pulse_probe.dart';
import 'relay/wire/verdict_call.dart';

// ============================================================
// main.dart — bootstrap wiring
// ============================================================
// Order of operations (do NOT reorder without reading the docs):
//   1. WidgetsFlutterBinding — required before any plugin call.
//   2. Firebase + AppCheck   — wrapped in try/catch. The app compiles
//      and runs without google-services.json; failures here must NEVER
//      block startup (the coordinator falls back to the native game).
//   3. Orientations + status-bar chrome — the boot screen renders in
//      both orientations; the game locks to portrait once it loads.
//   4. DeviceSignature.prime — builds the forged User-Agent used by
//      both the HTTP client (RelayAgent) and the WebView.
//   5. BeaconKeystore.prime  — reads SharedPreferences into memory so
//      the coordinator's route decision is synchronous.
//   6. Assemble the pipeline and mount the app.
// ============================================================

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp();
    await FirebaseAppCheck.instance.activate(
      providerAndroid: kDebugMode
          ? const AndroidDebugProvider()
          : const AndroidPlayIntegrityProvider(),
    );
  } catch (_) {}

  // The loading screen supports both orientations; the game locks to
  // portrait once loading completes.
  await OrientationService.allowAll();
  await OrientationService.immersive();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ),
  );

  await DeviceSignature.prime();

  final BeaconKeystore keystore = BeaconKeystore();
  await keystore.prime();

  final PulseProbe probe = PulseProbe();
  final AttributionPulse pulse = AttributionPulse();
  final VerdictCall verdict = VerdictCall(keystore);
  final AlertChannel alerts = AlertChannel(keystore);

  final RelayCoordinator coordinator = RelayCoordinator(
    keystore: keystore,
    probe: probe,
    pulse: pulse,
    verdict: verdict,
    alerts: alerts,
  );

  runApp(WinterTreasureQuestApp(
    coordinator: coordinator,
    keystore: keystore,
    alerts: alerts,
  ));
}

class WinterTreasureQuestApp extends StatefulWidget {
  const WinterTreasureQuestApp({
    super.key,
    required this.coordinator,
    required this.keystore,
    required this.alerts,
  });

  final RelayCoordinator coordinator;
  final BeaconKeystore keystore;
  final AlertChannel alerts;

  @override
  State<WinterTreasureQuestApp> createState() => _WinterTreasureQuestAppState();
}

class _WinterTreasureQuestAppState extends State<WinterTreasureQuestApp> {
  final GameController _game = GameController();

  @override
  void dispose() {
    _game.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Winter Treasure Quest',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: Palette.abyss,
        fontFamily: AppText.body,
        colorScheme: const ColorScheme.dark(
          primary: Palette.cyan,
          secondary: Palette.gold,
          surface: Palette.panel,
        ),
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
      ),
      // GameScope sits above the Navigator so every pushed route can reach the
      // controller. Text never scales with the OS setting, which would
      // otherwise break the fixed reel layout.
      builder: (context, child) => GameScope(
        game: _game,
        child: MediaQuery.withNoTextScaling(child: child!),
      ),
      home: BootScreen(
        coordinator: widget.coordinator,
        keystore: widget.keystore,
        alerts: widget.alerts,
      ),
    );
  }
}

/// Inherited access to the single [GameController] instance.
class GameScope extends InheritedNotifier<GameController> {
  const GameScope({super.key, required GameController game, required super.child})
      : super(notifier: game);

  static GameController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<GameScope>();
    assert(scope != null, 'GameScope missing from the widget tree');
    return scope!.notifier!;
  }

  /// Reads the controller without subscribing to rebuilds.
  static GameController read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<GameScope>();
    assert(scope != null, 'GameScope missing from the widget tree');
    return scope!.notifier!;
  }
}
