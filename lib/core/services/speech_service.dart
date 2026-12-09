import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// On-device speech-to-text for speaking practice.
///
/// Everything fails softly: if the mic or permission isn't available, [init]
/// returns false and the UI offers typing instead.
class SpeechService {
  final SpeechToText _speech = SpeechToText();
  bool _available = false;

  /// True while the mic is open.
  final ValueNotifier<bool> listening = ValueNotifier(false);

  bool get available => _available;

  Future<bool> init() async {
    if (_available) return true;
    try {
      _available = await _speech.initialize(
        onError: (e) {
          debugPrint('Speech error: ${e.errorMsg}');
          listening.value = false;
        },
        onStatus: (status) {
          if (status == SpeechToText.listeningStatus) {
            listening.value = true;
          } else if (status == SpeechToText.notListeningStatus ||
              status == SpeechToText.doneStatus) {
            listening.value = false;
          }
        },
      );
    } catch (e) {
      debugPrint('Speech init failed: $e');
      _available = false;
    }
    return _available;
  }

  /// Listens until the learner pauses. [onResult] gets the words heard so
  /// far and whether this is the final result.
  Future<bool> listen({
    required void Function(String text, bool isFinal) onResult,
    String localeId = 'en_US',
  }) async {
    if (!await init()) return false;
    try {
      listening.value = true;
      await _speech.listen(
        onResult: (r) => onResult(r.recognizedWords, r.finalResult),
        listenOptions: SpeechListenOptions(
          partialResults: true,
          cancelOnError: true,
          listenMode: ListenMode.dictation,
          localeId: localeId,
          listenFor: const Duration(seconds: 45),
          pauseFor: const Duration(seconds: 3),
        ),
      );
      return true;
    } catch (e) {
      debugPrint('Speech listen failed: $e');
      listening.value = false;
      return false;
    }
  }

  Future<void> stop() async {
    try {
      await _speech.stop();
    } catch (_) {}
  }

  Future<void> cancel() async {
    try {
      await _speech.cancel();
    } catch (_) {}
    listening.value = false;
  }
}
