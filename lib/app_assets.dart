// ============================================================
// AppAssets — centralized asset paths for the relay (gray) screens
// ============================================================
// Only the gray-flow surfaces (boot / permission / offline) resolve
// their artwork through this file. The white game keeps its own
// `lib/core/app_assets.dart` (class `Art`) untouched.
//
// The `_extra` folder segment and the file names appear as literal
// paths in the compiled APK / AssetManifest — they are kept unique
// and free of mechanism-hinting words (loading / nowifi / relay).
// ============================================================

/// Centralized asset paths for the winter status scenes.
class AppAssets {
  AppAssets._();

  static const String _extra = 'assets/frost_scene';

  // Boot scene
  static const String verticalLoading = '$_extra/frost_intro_tall.webp';
  static const String horizontalLoading = '$_extra/frost_intro_wide.webp';

  // Offline scene
  static const String verticalNoWifi = '$_extra/frost_signal_tall.webp';
  static const String horizontalNoWifi = '$_extra/frost_signal_wide.webp';

  // Permission scene
  static const String verticalNotifications = '$_extra/frost_alert_tall.webp';
  static const String horizontalNotifications = '$_extra/frost_alert_wide.webp';

  /// Status images worth precaching before they are shown.
  static const List<String> all = <String>[
    verticalLoading,
    horizontalLoading,
    verticalNoWifi,
    horizontalNoWifi,
    verticalNotifications,
    horizontalNotifications,
  ];
}
