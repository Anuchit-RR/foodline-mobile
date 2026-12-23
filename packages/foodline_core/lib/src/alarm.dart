import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

/// The in-app alert tone. Loops until stopped when `loop` is true.
class Alarm {
  AudioPlayer? _player;
  bool _looping = false;

  Future<void> play({bool loop = false}) async {
    if (loop && _looping) return;
    try {
      final player = _player ??= AudioPlayer()..audioCache = AudioCache(prefix: '');
      _looping = loop;
      await player.stop();
      await player.setReleaseMode(loop ? ReleaseMode.loop : ReleaseMode.stop);
      await player.play(AssetSource('packages/foodline_core/assets/alert.wav'));
    } catch (e) {
      debugPrint('alarm failed: $e'); // no sound must never break the screen
    }
  }

  Future<void> stop() async {
    _looping = false;
    try {
      await _player?.stop();
    } catch (_) {}
  }
}
