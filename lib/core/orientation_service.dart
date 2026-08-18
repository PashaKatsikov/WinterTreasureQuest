import 'package:flutter/services.dart';

/// The game itself is portrait-only; the loading screen is the one place that
/// is allowed to render in landscape, so orientation is switched explicitly
/// rather than being locked once at startup.
class OrientationService {
  OrientationService._();

  static Future<void> allowAll() => SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  static Future<void> lockPortrait() => SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.portraitUp,
  ]);

  static Future<void> immersive() =>
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  static Future<void> showSystemBars() => SystemChrome.setEnabledSystemUIMode(
    SystemUiMode.manual,
    overlays: SystemUiOverlay.values,
  );
}
