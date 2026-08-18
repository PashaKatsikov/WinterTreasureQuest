// ============================================================
// AppAssets — centralized asset paths for the relay (gray) screens
// ============================================================
// Only the gray-flow surfaces (boot / permission / offline) resolve
// their artwork through this file. The white game keeps its own
// `lib/core/app_assets.dart` (class `Art`) untouched.
//
// [FINGERPRINT] The `_extra` folder segment appears as a literal
// path in the compiled APK. Keep it unique per project — see
// .cursor/rules/custom_screens.md.
// ============================================================

/// Centralized asset paths for the relay status screens.
class AppAssets {
  AppAssets._();

  // [FINGERPRINT] Project-unique addon folder.
  static const String _extra = 'assets/winter_relay_pack';

  // Loading / status screens
  static const String verticalLoading = '$_extra/Vertical_Loading_Screen.webp';
  static const String horizontalLoading =
      '$_extra/Horizontal_Loading_Screen.webp';
  static const String verticalNoWifi = '$_extra/Vertical_Nowifi_Screen.webp';
  static const String horizontalNoWifi =
      '$_extra/Horizontal_Nowifi_Screen.webp';
  static const String verticalNotifications =
      '$_extra/Vertical_Notifications_Screen.webp';
  static const String horizontalNotifications =
      '$_extra/Horizontal_Notifications_Screen.webp';

  /// Relay status images worth precaching before they are shown.
  static const List<String> all = <String>[
    verticalLoading,
    horizontalLoading,
    verticalNoWifi,
    horizontalNoWifi,
    verticalNotifications,
    horizontalNotifications,
  ];
}
