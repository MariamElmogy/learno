import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../../features/settings/domain/accent.dart';
import 'natural_voice.dart';
import 'voice_picker.dart';

/// Reads words, examples and conversation replies aloud.
///
/// Uses the most natural voice available:
/// 1. a **natural AI voice** (Gemini — a real British or American speaker),
///    saved on the phone so each clip is downloaded once;
/// 2. the **best voice installed on the phone**, when the AI voice is off,
///    offline or out of free requests.
///
/// Failures are silent: audio never breaks study.
class TtsService {
  TtsService({
    required this._accent,
    required this._rate,
    required this._naturalOn,
    this._natural,
    FlutterTts? tts,
    AudioPlayer? player,
  })  : _ttsOverride = tts,
        _playerOverride = player;

  final Accent Function() _accent;

  /// flutter_tts rate from Settings; 0.5 is normal speed.
  final double Function() _rate;
  final bool Function() _naturalOn;
  final NaturalVoice? _natural;
  final FlutterTts? _ttsOverride;
  final AudioPlayer? _playerOverride;

  // Created on first use, so nothing audio-related runs until it's needed.
  late final FlutterTts _tts = _ttsOverride ?? FlutterTts();
  late final AudioPlayer _player = _setUpPlayer(_playerOverride ?? AudioPlayer());

  static const _normalRate = 0.5;
  static const _slowDeviceRate = 0.32;

  /// Slow replay of a natural clip. The player keeps the pitch, so it still
  /// sounds like the same person, just slower.
  static const _slowClipSpeed = 0.7;

  /// Longest a tap waits for a new natural clip before using the phone's
  /// voice. The download carries on and is saved for next time.
  static const _naturalWait = Duration(seconds: 8);

  /// What is being prepared or spoken right now (null when silent), so
  /// speaker buttons can show it.
  final ValueNotifier<String?> speaking = ValueNotifier(null);

  /// True while a natural clip is downloading for [speaking].
  final ValueNotifier<bool> preparing = ValueNotifier(false);

  /// Bumped on every request so a slow download can't play over a newer tap.
  int _generation = 0;
  /// What's making sound, so a late "finished" from a source that was
  /// already stopped can't clear the next request's state.
  _Source _source = _Source.none;
  bool _configured = false;
  Accent? _deviceAccent;
  List<dynamic>? _voices;

  /// Whether a natural AI voice can be used at all (there's an AI key).
  bool get hasNaturalVoice => _natural != null;

  /// When the AI voice's free requests are used up, the time they come back.
  DateTime? get naturalVoiceResetsAt => _natural?.limitResetsAt;

  Future<void> speak(String text, {bool slow = false}) async {
    final clean = text.trim();
    if (clean.isEmpty) return;
    final gen = ++_generation;
    await _stopPlayback();
    if (gen != _generation) return;
    _source = _Source.none;
    final accent = _accent();
    speaking.value = clean;

    final natural = _natural;
    if (natural != null && _naturalOn()) {
      preparing.value = true;
      String? path;
      try {
        path = await natural.clip(clean, accent).timeout(_naturalWait);
      } catch (e) {
        debugPrint('Natural voice unavailable, using the phone\'s voice: $e');
      }
      if (gen != _generation) return; // the learner tapped something else
      preparing.value = false;
      if (path != null && await _playClip(path, slow)) return;
    }

    if (gen != _generation) return;
    await _speakOnDevice(clean, accent, slow);
  }

  Future<void> stop() async {
    _generation++;
    await _stopPlayback();
    speaking.value = null;
    preparing.value = false;
  }

  /// Whether the phone has a high-quality voice for [accent], so Settings can
  /// suggest downloading one for when the AI voice isn't available.
  Future<bool> hasNaturalDeviceVoice(Accent accent) async {
    try {
      final score = VoicePicker.bestScore(await _loadVoices(), accent);
      return score != null && score >= VoicePicker.naturalThreshold;
    } catch (_) {
      return true; // don't nag when we can't tell
    }
  }

  // ---------------------------------------------------------------------------

  AudioPlayer _setUpPlayer(AudioPlayer player) {
    player.onPlayerComplete.listen((_) {
      if (_source == _Source.clip) _finished();
    });
    return player;
  }

  void _deviceDone() {
    if (_source == _Source.device) _finished();
  }

  void _finished() {
    _source = _Source.none;
    speaking.value = null;
    preparing.value = false;
  }

  Future<void> _stopPlayback() async {
    try {
      await _tts.stop();
    } catch (_) {}
    try {
      await _player.stop();
    } catch (_) {}
  }

  /// The learner's speed setting as a playback speed (0.5 → 1×).
  double get _clipSpeed => (_rate() / _normalRate).clamp(0.6, 1.3);

  Future<bool> _playClip(String path, bool slow) async {
    try {
      // Re-applied each time: the microphone changes the audio session, and
      // without this replies can come out of the earpiece on iPhone.
      await _player.setAudioContext(_audioContext);
      await _player.setPlaybackRate(slow ? _slowClipSpeed : _clipSpeed);
      _source = _Source.clip;
      await _player.play(DeviceFileSource(path));
      return true;
    } catch (e) {
      debugPrint('Playing the natural clip failed: $e');
      _source = _Source.none;
      return false;
    }
  }

  static final _audioContext = AudioContext(
    iOS: AudioContextIOS(
      category: AVAudioSessionCategory.playAndRecord,
      options: const {
        AVAudioSessionOptions.defaultToSpeaker,
        AVAudioSessionOptions.allowBluetooth,
        AVAudioSessionOptions.allowBluetoothA2DP,
      },
    ),
    android: const AudioContextAndroid(
      contentType: AndroidContentType.speech,
      usageType: AndroidUsageType.media,
      audioFocus: AndroidAudioFocus.gainTransientMayDuck,
    ),
  );

  Future<void> _speakOnDevice(String text, Accent accent, bool slow) async {
    try {
      await _prepareDeviceVoice(accent);
      await _tts.setSpeechRate(slow ? _slowDeviceRate : _rate());
      if (speaking.value != text) speaking.value = text;
      _source = _Source.device;
      await _tts.speak(text);
    } catch (e) {
      debugPrint('TTS failed: $e');
      _finished();
    }
  }

  Future<void> _prepareDeviceVoice(Accent accent) async {
    if (!_configured) {
      await _tts.setPitch(1.0);
      await _tts.awaitSpeakCompletion(false);
      if (!kIsWeb && Platform.isIOS) {
        // Play through the speaker (not the earpiece) even after the mic was
        // used for speaking practice.
        await _tts.setSharedInstance(true);
        await _tts.setIosAudioCategory(
          IosTextToSpeechAudioCategory.playAndRecord,
          [
            IosTextToSpeechAudioCategoryOptions.defaultToSpeaker,
            IosTextToSpeechAudioCategoryOptions.allowBluetooth,
            IosTextToSpeechAudioCategoryOptions.allowBluetoothA2DP,
          ],
          IosTextToSpeechAudioMode.spokenAudio,
        );
      }
      _tts.setCompletionHandler(_deviceDone);
      _tts.setCancelHandler(_deviceDone);
      _tts.setErrorHandler((_) => _deviceDone());
      _configured = true;
    }
    if (_deviceAccent == accent) return;
    await _tts.setLanguage(accent.locale);
    final voice = VoicePicker.best(await _loadVoices(), accent);
    if (voice != null) await _tts.setVoice(voice);
    _deviceAccent = accent;
  }

  Future<List<dynamic>> _loadVoices() async {
    if (_voices != null) return _voices!;
    try {
      final raw = await _tts.getVoices;
      return _voices = raw is List ? raw : const [];
    } catch (_) {
      return const [];
    }
  }
}

enum _Source { none, device, clip }
