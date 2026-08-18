import 'dart:math';

import 'package:flutter/foundation.dart';

import '../core/app_assets.dart';
import '../core/audio_manager.dart';
import '../core/haptics.dart';
import '../core/storage.dart';
import 'fishing_engine.dart';
import 'progression.dart';
import 'slot_engine.dart';
import 'symbols.dart';
import 'wheel_engine.dart';

/// Single source of truth for the player's wallet, settings, stats, jackpot
/// meters and progression. Screens listen to this and never keep their own
/// copy of persistent state.
class GameController extends ChangeNotifier {
  GameController();

  static const List<int> betLevels = [
    20, 40, 60, 100, 200, 400, 800, 1600, 3200, 6400, 12000, 20000,
  ];

  static const int startingCoins = 25000;
  static const int rescueGrant = 5000;
  static const Duration chestCooldown = Duration(hours: 4);

  final SlotEngine slots = SlotEngine();
  final FishingEngine fishing = FishingEngine();
  final WheelEngine wheel = WheelEngine();
  final Random _random = Random();

  int _coins = startingCoins;
  int _betIndex = 3;
  int _xp = 0;
  int _level = 1;

  bool _sound = true;
  bool _haptics = true;
  bool _turbo = false;

  int spins = 0;
  int totalWagered = 0;
  int totalWon = 0;
  int biggestWin = 0;
  double bestMultiplier = 0;
  int fishCaught = 0;
  int bonusRounds = 0;
  int wheelSpins = 0;
  int jackpotsWon = 0;
  int zeusStrikes = 0;

  final Map<JackpotTier, double> _jackpots = {
    JackpotTier.mini: JackpotInfo.mini.seed.toDouble(),
    JackpotTier.minor: JackpotInfo.minor.seed.toDouble(),
    JackpotTier.major: JackpotInfo.major.seed.toDouble(),
    JackpotTier.grand: JackpotInfo.grand.seed.toDouble(),
  };

  int _lastChestMs = 0;
  int _chestStreak = 0;
  final Set<String> _unlocked = {};
  bool _seenTutorial = false;

  /// Level-ups and achievement unlocks are queued so the UI can show them one
  /// at a time after the spin presentation finishes.
  final List<int> pendingLevelUps = [];
  final List<Achievement> pendingAchievements = [];

  int get coins => _coins;
  int get betIndex => _betIndex;
  int get bet => betLevels[_betIndex];
  int get xp => _xp;
  int get level => _level;
  String get rank => Progression.rankFor(_level);
  int get xpForNextLevel => Progression.xpForLevel(_level);
  double get levelProgress => (_xp / xpForNextLevel).clamp(0.0, 1.0);

  bool get soundEnabled => _sound;
  bool get hapticsEnabled => _haptics;
  bool get turboEnabled => _turbo;
  bool get seenTutorial => _seenTutorial;

  bool get canSpin => _coins >= bet;
  bool get needsRescue => _coins < betLevels.first;
  int get minBet => betLevels.first;

  double jackpot(JackpotTier tier) => _jackpots[tier] ?? 0;

  Future<void> load() async {
    final s = Storage.instance;
    _coins = s.getInt(Keys.coins, startingCoins);
    _betIndex = s.getInt(Keys.betIndex, 3).clamp(0, betLevels.length - 1);
    _xp = s.getInt(Keys.xp, 0);
    _level = max(1, s.getInt(Keys.level, 1));

    _sound = s.getBool(Keys.sound, true);
    _haptics = s.getBool(Keys.haptics, true);
    _turbo = s.getBool(Keys.turbo, false);
    AudioManager.instance.soundEnabled = _sound;
    Haptics.enabled = _haptics;

    spins = s.getInt(Keys.spins, 0);
    totalWagered = s.getInt(Keys.totalWagered, 0);
    totalWon = s.getInt(Keys.totalWon, 0);
    biggestWin = s.getInt(Keys.biggestWin, 0);
    bestMultiplier = s.getDouble(Keys.bestMultiplier, 0);
    fishCaught = s.getInt(Keys.fishCaught, 0);
    bonusRounds = s.getInt(Keys.bonusRounds, 0);
    wheelSpins = s.getInt(Keys.wheelSpins, 0);
    jackpotsWon = s.getInt(Keys.jackpotsWon, 0);
    zeusStrikes = s.getInt(Keys.zeusStrikes, 0);

    _jackpots[JackpotTier.mini] =
        s.getDouble(Keys.jackpotMini, JackpotInfo.mini.seed.toDouble());
    _jackpots[JackpotTier.minor] =
        s.getDouble(Keys.jackpotMinor, JackpotInfo.minor.seed.toDouble());
    _jackpots[JackpotTier.major] =
        s.getDouble(Keys.jackpotMajor, JackpotInfo.major.seed.toDouble());
    _jackpots[JackpotTier.grand] =
        s.getDouble(Keys.jackpotGrand, JackpotInfo.grand.seed.toDouble());

    _lastChestMs = s.getInt(Keys.lastChestMs, 0);
    _chestStreak = s.getInt(Keys.chestStreak, 0);
    _unlocked
      ..clear()
      ..addAll(s.getStringList(Keys.unlocked));
    _seenTutorial = s.getBool(Keys.seenTutorial, false);
    notifyListeners();
  }

  // ---------------------------------------------------------------- settings

  Future<void> setSound(bool value) async {
    _sound = value;
    AudioManager.instance.soundEnabled = value;
    if (!value) await AudioManager.instance.stopAll();
    await Storage.instance.setBool(Keys.sound, value);
    notifyListeners();
  }

  Future<void> setHaptics(bool value) async {
    _haptics = value;
    Haptics.enabled = value;
    await Storage.instance.setBool(Keys.haptics, value);
    notifyListeners();
  }

  Future<void> setTurbo(bool value) async {
    _turbo = value;
    await Storage.instance.setBool(Keys.turbo, value);
    notifyListeners();
  }

  Future<void> markTutorialSeen() async {
    _seenTutorial = true;
    await Storage.instance.setBool(Keys.seenTutorial, true);
  }

  // --------------------------------------------------------------------- bet

  void changeBet(int delta) {
    final next = (_betIndex + delta).clamp(0, betLevels.length - 1);
    if (next == _betIndex) return;
    _betIndex = next;
    Storage.instance.setInt(Keys.betIndex, next);
    notifyListeners();
  }

  void setMaxBet() {
    // Highest level the balance can still cover, so max bet is never a dead end.
    var target = betLevels.length - 1;
    while (target > 0 && betLevels[target] > _coins) {
      target--;
    }
    if (target == _betIndex) return;
    _betIndex = target;
    Storage.instance.setInt(Keys.betIndex, target);
    notifyListeners();
  }

  // ------------------------------------------------------------------ wallet

  void _addCoins(int amount) {
    _coins = max(0, _coins + amount);
    Storage.instance.setInt(Keys.coins, _coins);
  }

  void grantRescue() {
    _addCoins(rescueGrant);
    notifyListeners();
  }

  // -------------------------------------------------------------------- spin

  SpinOutcome? spin() {
    if (!canSpin) return null;
    final stake = bet;
    _addCoins(-stake);
    spins++;
    totalWagered += stake;

    for (final info in JackpotInfo.all) {
      _jackpots[info.tier] = (_jackpots[info.tier] ?? 0) + stake * info.contribution;
    }

    final outcome = slots.spin(totalBet: stake);
    if (outcome.zeusStruck) zeusStrikes++;

    _addXp(Progression.xpForBet(stake));
    _persistStats();
    notifyListeners();
    return outcome;
  }

  /// Credits a win and keeps the "biggest win" / "best multiplier" records.
  void creditWin(int amount, {double? multiplier}) {
    if (amount <= 0) return;
    _addCoins(amount);
    totalWon += amount;
    if (amount > biggestWin) biggestWin = amount;
    if (multiplier != null && multiplier > bestMultiplier) {
      bestMultiplier = multiplier;
    }
    _persistStats();
    _checkAchievements();
    notifyListeners();
  }

  void registerFishCaught(double multiplier) {
    fishCaught++;
    if (multiplier > bestMultiplier) bestMultiplier = multiplier;
    _persistStats();
    _checkAchievements();
    notifyListeners();
  }

  void registerBonusRound() {
    bonusRounds++;
    _persistStats();
    _checkAchievements();
    notifyListeners();
  }

  void registerWheelSpin() {
    wheelSpins++;
    _persistStats();
    _checkAchievements();
    notifyListeners();
  }

  /// Pays out a jackpot and reseeds its meter.
  int claimJackpot(JackpotTier tier) {
    final info = JackpotInfo.of(tier);
    final amount = (_jackpots[tier] ?? info.seed.toDouble()).round();
    _jackpots[tier] = info.seed.toDouble();
    jackpotsWon++;
    creditWin(amount);
    _persistStats();
    return amount;
  }

  void _addXp(int amount) {
    _xp += amount;
    while (_xp >= xpForNextLevel) {
      _xp -= xpForNextLevel;
      _level++;
      pendingLevelUps.add(_level);
      _addCoins(Progression.levelReward(_level));
    }
    Storage.instance.setInt(Keys.xp, _xp);
    Storage.instance.setInt(Keys.level, _level);
  }

  void _persistStats() {
    final s = Storage.instance;
    s.setInt(Keys.spins, spins);
    s.setInt(Keys.totalWagered, totalWagered);
    s.setInt(Keys.totalWon, totalWon);
    s.setInt(Keys.biggestWin, biggestWin);
    s.setDouble(Keys.bestMultiplier, bestMultiplier);
    s.setInt(Keys.fishCaught, fishCaught);
    s.setInt(Keys.bonusRounds, bonusRounds);
    s.setInt(Keys.wheelSpins, wheelSpins);
    s.setInt(Keys.jackpotsWon, jackpotsWon);
    s.setInt(Keys.zeusStrikes, zeusStrikes);
    s.setDouble(Keys.jackpotMini, _jackpots[JackpotTier.mini]!);
    s.setDouble(Keys.jackpotMinor, _jackpots[JackpotTier.minor]!);
    s.setDouble(Keys.jackpotMajor, _jackpots[JackpotTier.major]!);
    s.setDouble(Keys.jackpotGrand, _jackpots[JackpotTier.grand]!);
  }

  // ------------------------------------------------------------ daily chest

  Duration get chestRemaining {
    if (_lastChestMs == 0) return Duration.zero;
    final next = DateTime.fromMillisecondsSinceEpoch(_lastChestMs).add(chestCooldown);
    final left = next.difference(DateTime.now());
    return left.isNegative ? Duration.zero : left;
  }

  bool get chestReady => chestRemaining == Duration.zero;

  int get chestReward {
    final streakBonus = min(_chestStreak, 6) * 800;
    return 4000 + _level * 700 + streakBonus;
  }

  int get chestStreak => _chestStreak;

  int openChest() {
    if (!chestReady) return 0;
    final reward = chestReward;
    _chestStreak++;
    _lastChestMs = DateTime.now().millisecondsSinceEpoch;
    Storage.instance.setInt(Keys.lastChestMs, _lastChestMs);
    Storage.instance.setInt(Keys.chestStreak, _chestStreak);
    _addCoins(reward);
    AudioManager.instance.play(Sfx.chest);
    notifyListeners();
    return reward;
  }

  // ------------------------------------------------------------ achievements

  List<Achievement> get achievements => [
    Achievement(
      id: 'spins_100',
      title: 'Getting Warmed Up',
      description: 'Spin the reels 100 times.',
      reward: 5000,
      icon: Art.badgeMini,
      target: 100,
      progress: spins,
    ),
    Achievement(
      id: 'spins_1000',
      title: 'Ice Veteran',
      description: 'Spin the reels 1,000 times.',
      reward: 25000,
      icon: Art.badgeMinor,
      target: 1000,
      progress: spins,
    ),
    Achievement(
      id: 'bonus_1',
      title: 'First Cast',
      description: 'Trigger the Ice Fishing bonus.',
      reward: 4000,
      icon: Art.fishGold,
      target: 1,
      progress: bonusRounds,
    ),
    Achievement(
      id: 'bonus_25',
      title: 'Master Angler',
      description: 'Trigger the Ice Fishing bonus 25 times.',
      reward: 40000,
      icon: Art.fishIce,
      target: 25,
      progress: bonusRounds,
    ),
    Achievement(
      id: 'fish_50',
      title: 'Full Net',
      description: 'Land 50 fish in the bonus.',
      reward: 30000,
      icon: Art.fishFire,
      target: 50,
      progress: fishCaught,
    ),
    Achievement(
      id: 'mult_25',
      title: 'Deep Diver',
      description: 'Reel a fish to a 25x multiplier.',
      reward: 20000,
      icon: Art.gemPurple,
      target: 25,
      progress: bestMultiplier,
    ),
    Achievement(
      id: 'mult_100',
      title: 'Ember Legend',
      description: 'Reel a fish to a 100x multiplier.',
      reward: 100000,
      icon: Art.gemGold,
      target: 100,
      progress: bestMultiplier,
    ),
    Achievement(
      id: 'wheel_5',
      title: 'Wheel Spinner',
      description: 'Spin the Treasure Wheel 5 times.',
      reward: 12000,
      icon: Art.wheelDisc,
      target: 5,
      progress: wheelSpins,
    ),
    Achievement(
      id: 'jackpot_1',
      title: 'Jackpot!',
      description: 'Win any jackpot from the wheel.',
      reward: 25000,
      icon: Art.badgeMajor,
      target: 1,
      progress: jackpotsWon,
    ),
    Achievement(
      id: 'zeus_10',
      title: 'Storm Caller',
      description: 'Get 10 Zeus Strikes.',
      reward: 15000,
      icon: Art.zeusFront,
      target: 10,
      progress: zeusStrikes,
    ),
    Achievement(
      id: 'win_100k',
      title: 'Frozen Fortune',
      description: 'Land a single win of 100,000 coins.',
      reward: 50000,
      icon: Art.badgeGrand,
      target: 100000,
      progress: biggestWin,
    ),
    Achievement(
      id: 'level_10',
      title: 'Titan Reeler',
      description: 'Reach angler level 10.',
      reward: 35000,
      icon: Art.gemGold,
      target: 10,
      progress: level,
    ),
  ];

  bool isClaimed(String id) => _unlocked.contains(id);

  int get claimableCount =>
      achievements.where((a) => a.complete && !isClaimed(a.id)).length;

  bool claimAchievement(Achievement a) {
    if (!a.complete || _unlocked.contains(a.id)) return false;
    _unlocked.add(a.id);
    Storage.instance.setStringList(Keys.unlocked, _unlocked.toList());
    _addCoins(a.reward);
    AudioManager.instance.play(Sfx.reward);
    notifyListeners();
    return true;
  }

  void _checkAchievements() {
    for (final a in achievements) {
      if (a.complete && !_unlocked.contains(a.id)) {
        final already = pendingAchievements.any((p) => p.id == a.id);
        if (!already) pendingAchievements.add(a);
      }
    }
  }

  Achievement? takePendingAchievement() {
    if (pendingAchievements.isEmpty) return null;
    return pendingAchievements.removeAt(0);
  }

  int? takePendingLevelUp() {
    if (pendingLevelUps.isEmpty) return null;
    return pendingLevelUps.removeAt(0);
  }

  // ------------------------------------------------------------------- debug

  Future<void> resetProgress() async {
    await Storage.instance.clearProgress();
    _coins = startingCoins;
    _betIndex = 3;
    _xp = 0;
    _level = 1;
    spins = 0;
    totalWagered = 0;
    totalWon = 0;
    biggestWin = 0;
    bestMultiplier = 0;
    fishCaught = 0;
    bonusRounds = 0;
    wheelSpins = 0;
    jackpotsWon = 0;
    zeusStrikes = 0;
    _lastChestMs = 0;
    _chestStreak = 0;
    _unlocked.clear();
    pendingLevelUps.clear();
    pendingAchievements.clear();
    for (final info in JackpotInfo.all) {
      _jackpots[info.tier] = info.seed.toDouble();
    }
    _seenTutorial = false;
    notifyListeners();
  }

  /// Symbol used by the "near miss" teaser: picks a random premium symbol so
  /// anticipation reel highlights have something to point at.
  GameSymbol get teaseSymbol =>
      _random.nextBool() ? Symbols.fish : Symbols.wheel;
}
