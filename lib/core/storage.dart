import 'package:shared_preferences/shared_preferences.dart';

/// Thin typed wrapper over SharedPreferences. Everything the game persists
/// lives here so the save format is easy to audit.
class Storage {
  Storage._();

  static final Storage instance = Storage._();

  SharedPreferences? _prefs;

  Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  int getInt(String key, int fallback) => _prefs?.getInt(key) ?? fallback;
  double getDouble(String key, double fallback) => _prefs?.getDouble(key) ?? fallback;
  bool getBool(String key, bool fallback) => _prefs?.getBool(key) ?? fallback;
  List<String> getStringList(String key) => _prefs?.getStringList(key) ?? const [];

  Future<void> setInt(String key, int value) async => _prefs?.setInt(key, value);
  Future<void> setDouble(String key, double value) async => _prefs?.setDouble(key, value);
  Future<void> setBool(String key, bool value) async => _prefs?.setBool(key, value);
  Future<void> setStringList(String key, List<String> value) async =>
      _prefs?.setStringList(key, value);

  Future<void> clearProgress() async {
    final prefs = _prefs;
    if (prefs == null) return;
    for (final key in prefs.getKeys().toList()) {
      if (key.startsWith('wtq.')) await prefs.remove(key);
    }
  }
}

class Keys {
  Keys._();

  static const coins = 'wtq.coins';
  static const betIndex = 'wtq.betIndex';
  static const xp = 'wtq.xp';
  static const level = 'wtq.level';

  static const sound = 'wtq.sound';
  static const haptics = 'wtq.haptics';
  static const turbo = 'wtq.turbo';

  static const spins = 'wtq.stat.spins';
  static const totalWagered = 'wtq.stat.wagered';
  static const totalWon = 'wtq.stat.won';
  static const biggestWin = 'wtq.stat.biggestWin';
  static const bestMultiplier = 'wtq.stat.bestMultiplier';
  static const fishCaught = 'wtq.stat.fishCaught';
  static const bonusRounds = 'wtq.stat.bonusRounds';
  static const wheelSpins = 'wtq.stat.wheelSpins';
  static const jackpotsWon = 'wtq.stat.jackpotsWon';
  static const zeusStrikes = 'wtq.stat.zeusStrikes';

  static const jackpotMini = 'wtq.jackpot.mini';
  static const jackpotMinor = 'wtq.jackpot.minor';
  static const jackpotMajor = 'wtq.jackpot.major';
  static const jackpotGrand = 'wtq.jackpot.grand';

  static const lastChestMs = 'wtq.chest.lastMs';
  static const chestStreak = 'wtq.chest.streak';
  static const unlocked = 'wtq.achievements';
  static const seenTutorial = 'wtq.seenTutorial';
}
