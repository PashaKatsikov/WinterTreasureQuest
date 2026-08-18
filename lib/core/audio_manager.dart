import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import 'app_assets.dart';

/// Small fixed pool of players so overlapping one-shots never cut each other
/// off and no player is ever created during gameplay.
class AudioManager {
  AudioManager._();

  static final AudioManager instance = AudioManager._();

  static const int _poolSize = 5;
  final List<AudioPlayer> _pool = [];
  final AudioPlayer _loop = AudioPlayer(playerId: 'wtq-loop');
  int _next = 0;
  bool _ready = false;

  bool soundEnabled = true;

  Future<void> init() async {
    if (_ready) return;
    try {
      AudioPlayer.global.setAudioContext(
        AudioContextConfig(
          focus: AudioContextConfigFocus.mixWithOthers,
          route: AudioContextConfigRoute.speaker,
        ).build(),
      );
      for (var i = 0; i < _poolSize; i++) {
        final p = AudioPlayer(playerId: 'wtq-$i');
        await p.setReleaseMode(ReleaseMode.stop);
        await p.setPlayerMode(PlayerMode.lowLatency);
        _pool.add(p);
      }
      await _loop.setReleaseMode(ReleaseMode.loop);
      // Pre-resolve every clip so the first playback has no disk latency.
      final cache = AudioCache.instance;
      for (final s in Sfx.all) {
        await cache.load(s);
      }
      _ready = true;
    } catch (e) {
      debugPrint('AudioManager init failed: $e');
    }
  }

  Future<void> play(String asset, {double volume = 1.0}) async {
    if (!soundEnabled || !_ready) return;
    try {
      final player = _pool[_next];
      _next = (_next + 1) % _pool.length;
      await player.stop();
      await player.setVolume(volume);
      await player.play(AssetSource(asset));
    } catch (e) {
      debugPrint('sfx failed ($asset): $e');
    }
  }

  Future<void> playLoop(String asset, {double volume = 0.5}) async {
    if (!soundEnabled || !_ready) return;
    try {
      await _loop.stop();
      await _loop.setVolume(volume);
      await _loop.play(AssetSource(asset));
    } catch (e) {
      debugPrint('loop failed ($asset): $e');
    }
  }

  Future<void> stopLoop() async {
    try {
      await _loop.stop();
    } catch (_) {}
  }

  Future<void> stopAll() async {
    await stopLoop();
    for (final p in _pool) {
      try {
        await p.stop();
      } catch (_) {}
    }
  }

  void click() => play(Sfx.click, volume: 0.7);
}
