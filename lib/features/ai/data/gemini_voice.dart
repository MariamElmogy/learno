import 'dart:convert';
import 'dart:typed_data';

import '../../../core/error/exceptions.dart';
import '../../../core/services/natural_voice.dart';
import '../../settings/domain/accent.dart';
import '../domain/ai_model.dart';
import 'ai_settings_store.dart';
import 'gemini_client.dart';
import 'voice_catalog.dart';

/// Gemini's speech models: they sound like a real person rather than a
/// classic text-to-speech engine, and use the same Google AI key.
///
/// Tries the models in [VoiceCatalog.models] order. A model that runs out of
/// free requests (or fails) rests, like the text models, so later taps skip
/// it until it's back.
class GeminiVoice implements SpeechSynthesizer {
  GeminiVoice({
    required this._client,
    required this._store,
    DateTime Function()? clock,
  }) : _now = clock ?? DateTime.now;

  final GeminiClient _client;
  final AiSettingsStore _store;
  final DateTime Function() _now;

  /// Longest one model may take before the next is tried.
  static const _timeout = Duration(seconds: 15);

  @override
  String voiceTag(Accent accent) => VoiceCatalog.voiceTag(accent);

  @override
  Future<Uint8List> synthesize(String text, Accent accent) async {
    if (!_client.hasKey) {
      throw VoiceUnavailable('No Google AI key.',
          until: _now().add(const Duration(minutes: 10)));
    }
    for (final model in VoiceCatalog.models) {
      if (_store.cooldownFor(model.id, _now()) != null) continue;
      try {
        final reply = await _client.generateRaw(
          model.id,
          VoiceCatalog.requestBody(model, text, accent),
          receiveTimeout: _timeout,
        );
        return audioFrom(reply);
      } on AiException catch (e) {
        // No internet or a bad key affects every model alike.
        if (e.kind == AiErrorKind.network || e.kind == AiErrorKind.auth) {
          throw VoiceUnavailable(e.message);
        }
        await _store.setCooldown(model.id, ModelCooldown.after(e, _now()));
      }
    }
    final until = restingUntil();
    throw VoiceUnavailable(
      'All voice models are resting.',
      until: until,
      limitReached: until != null && _allOutOfFreeRequests(),
    );
  }

  /// When every voice model is resting, the time the first one is back.
  DateTime? restingUntil() {
    final now = _now();
    DateTime? first;
    for (final model in VoiceCatalog.models) {
      final c = _store.cooldownFor(model.id, now);
      if (c == null) return null; // at least one is ready
      if (first == null || c.until.isBefore(first)) first = c.until;
    }
    return first;
  }

  bool _allOutOfFreeRequests() => VoiceCatalog.models.every(
      (m) => _store.cooldownFor(m.id, _now())?.kind == AiErrorKind.quota);

  /// Pulls the audio out of a reply. Newer models send a WAV file; older ones
  /// send raw PCM (`audio/L16; rate=24000`), which gets a WAV header.
  static Uint8List audioFrom(Map<String, dynamic> reply) {
    final candidates = reply['candidates'];
    final first = candidates is List && candidates.isNotEmpty
        ? candidates.first
        : null;
    final content = first is Map ? first['content'] : null;
    final parts = content is Map ? content['parts'] : null;
    if (parts is List) {
      for (final p in parts.whereType<Map>()) {
        final inline = p['inlineData'];
        if (inline is! Map || inline['data'] is! String) continue;
        final bytes = base64Decode(inline['data'] as String);
        if (bytes.isEmpty) continue;
        final isWav = bytes.length > 12 &&
            ascii.decode(bytes.sublist(0, 4), allowInvalid: true) == 'RIFF';
        if (isWav) return bytes;
        final mime = '${inline['mimeType'] ?? ''}'.toLowerCase();
        final rate = int.tryParse(
                RegExp(r'rate=(\d+)').firstMatch(mime)?.group(1) ?? '') ??
            24000;
        return pcmToWav(bytes, sampleRate: rate);
      }
    }
    throw const AiException('The voice sent no audio.',
        kind: AiErrorKind.badResponse);
  }
}
