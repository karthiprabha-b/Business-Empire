import 'package:audioplayers/audioplayers.dart';

class AudioService {
  AudioService._();
  static final AudioService instance = AudioService._();

  final AudioPlayer _sfxPlayer = AudioPlayer();
  bool soundEnabled = true;
  bool musicEnabled = true;
  double soundVolume = 0.8;

  Future<void> playSfx(String name) async {
    if (!soundEnabled) return;
    try {
      await _sfxPlayer.setVolume(soundVolume);
      await _sfxPlayer.play(AssetSource('audio/$name.wav'));
    } catch (_) {
      // Ignore audio errors on headless/unsupported devices
    }
  }
}
