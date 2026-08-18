import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/app_text.dart';
import 'core/orientation_service.dart';
import 'core/palette.dart';
import 'game/game_controller.dart';
import 'screens/loading_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The loading screen supports both orientations; the game locks to portrait
  // once loading completes.
  await OrientationService.allowAll();
  await OrientationService.immersive();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const WinterTreasureQuestApp());
}

class WinterTreasureQuestApp extends StatefulWidget {
  const WinterTreasureQuestApp({super.key});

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
      home: const LoadingScreen(),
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
