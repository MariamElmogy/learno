import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learno/core/services/natural_voice.dart';
import 'package:learno/features/ai/data/ai_settings_store.dart';
import 'package:learno/features/ai/data/gemini_client.dart';
import 'package:learno/features/ai/data/gemini_voice.dart';
import 'package:learno/features/ai/data/voice_catalog.dart';
import 'package:learno/features/ai/domain/ai_model.dart';
import 'package:learno/features/settings/data/settings_store.dart';
import 'package:learno/features/settings/domain/accent.dart';

import 'helpers.dart';

/// A Gemini speech reply carrying [audio].
ResponseBody audioOk(List<int> audio, {String mime = 'audio/wav'}) => jsonBody({
      'candidates': [
        {
          'content': {
            'parts': [
              {
                'inlineData': {'mimeType': mime, 'data': base64Encode(audio)}
              }
            ],
          },
        }
      ],
    });

final fakeWav = Uint8List.fromList([...ascii.encode('RIFF'), ...List.filled(40, 1)]);

void main() {
  final now = DateTime.utc(2026, 10, 27, 12);
  final ids = [for (final m in VoiceCatalog.models) m.id];

  group('request body', () {
    VoiceModel model(String id) =>
        VoiceCatalog.models.firstWhere((m) => m.id == id);

    test('British on a newer model: native British voice, text spoken as is',
        () {
      final body = VoiceCatalog.requestBody(
          model('gemini-3.8-flash-tts'), 'break the ice', Accent.uk);
      final speech = body['generationConfig']['speechConfig'] as Map;
      expect(speech['voiceConfig'], {'voice': VoiceCatalog.britishVoice});
      expect(speech.containsKey('languageCode'), isFalse);
      expect(body['contents'][0]['parts'][0]['text'], 'break the ice');
    });

    test('British on an older model: asks for the accent and sets en-GB', () {
      final body = VoiceCatalog.requestBody(
          model('gemini-2.5-flash-preview-tts'), 'break the ice', Accent.uk);
      final speech = body['generationConfig']['speechConfig'] as Map;
      expect(speech['languageCode'], 'en-GB');
      expect(speech['voiceConfig']['prebuiltVoiceConfig']['voiceName'],
          VoiceCatalog.generalVoice);
      expect(body['contents'][0]['parts'][0]['text'],
          'Say in a natural British accent: break the ice');
    });

    test('American: general voice with en-US, no lead-in', () {
      final body = VoiceCatalog.requestBody(
          model('gemini-3.8-flash-tts'), 'break the ice', Accent.us);
      final speech = body['generationConfig']['speechConfig'] as Map;
      expect(speech['languageCode'], 'en-US');
      expect(body['contents'][0]['parts'][0]['text'], 'break the ice');
    });
  });

  group('GeminiVoice', () {
    late AiSettingsStore store;

    GeminiVoice voiceWith(FakeAdapter adapter) {
      final dio = Dio(BaseOptions(baseUrl: 'https://example.test'))
        ..httpClientAdapter = adapter;
      final client = GeminiClient(store: store, dio: dio, clock: () => now);
      return GeminiVoice(client: client, store: store, clock: () => now);
    }

    setUp(() async {
      store = AiSettingsStore(await freshBox());
      await store.setCustomKey('test-key');
    });

    test('daily limit: next voice model takes over, the first one rests',
        () async {
      final adapter = FakeAdapter(
          (o) => o.path.contains(ids[0]) ? dailyQuotaError() : audioOk(fakeWav));
      final voice = voiceWith(adapter);

      final audio = await voice.synthesize('hello', Accent.uk);

      expect(audio, fakeWav);
      expect(adapter.modelsCalled, [ids[0], ids[1]]);
      final rest = store.cooldownFor(ids[0], now)!;
      expect(rest.perDay, isTrue);
      expect(rest.until, ModelCooldown.nextQuotaReset(now));

      // The next clip skips the resting model.
      await voice.synthesize('bye', Accent.uk);
      expect(adapter.modelsCalled.last, ids[1]);
    });

    test('raw PCM gets a WAV header at the right sample rate', () async {
      final pcm = List.filled(480, 7);
      final voice = voiceWith(FakeAdapter(
          (_) => audioOk(pcm, mime: 'audio/L16;codec=pcm;rate=16000')));

      final audio = await voice.synthesize('hello', Accent.uk);

      expect(ascii.decode(audio.sublist(0, 4)), 'RIFF');
      expect(audio.length, 44 + pcm.length);
      expect(ByteData.sublistView(audio).getUint32(24, Endian.little), 16000);
    });

    test('every model out of free requests: says so, and when it resets',
        () async {
      final voice = voiceWith(FakeAdapter((_) => dailyQuotaError()));

      final error = await voice
          .synthesize('hello', Accent.uk)
          .then<VoiceUnavailable?>((_) => null, onError: (Object e) => e as VoiceUnavailable);

      expect(error!.limitReached, isTrue);
      expect(error.until, ModelCooldown.nextQuotaReset(now));
      expect(voice.restingUntil(), ModelCooldown.nextQuotaReset(now));
    });

    test('no internet: fails without resting any model', () async {
      final voice = voiceWith(FakeAdapter((o) => throw DioException(
          requestOptions: o, type: DioExceptionType.connectionError)));

      await expectLater(
          voice.synthesize('hello', Accent.uk), throwsA(isA<VoiceUnavailable>()));
      for (final id in ids) {
        expect(store.cooldownFor(id, now), isNull);
      }
    });
  });

  group('NaturalVoice cache', () {
    late Directory dir;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('learno_voice_test');
    });
    tearDown(() => dir.delete(recursive: true));

    test('downloads a clip once, then plays the saved file', () async {
      final synth = _FakeSynth();
      final voice = NaturalVoice(synth, cacheDir: () async => dir);

      final a = await voice.clip('hello', Accent.uk);
      final b = await voice.clip('hello', Accent.uk);
      await voice.clip('hello', Accent.us); // another voice → another clip

      expect(a, b);
      expect(await File(a).readAsBytes(), fakeWav);
      expect(synth.calls, ['uk:hello', 'us:hello']);
    });

    test('taps during a download share it', () async {
      final gate = Completer<void>();
      final synth = _FakeSynth(gate: gate.future);
      final voice = NaturalVoice(synth, cacheDir: () async => dir);

      final first = voice.clip('hello', Accent.uk);
      await Future<void>.delayed(Duration.zero);
      final second = voice.clip('hello', Accent.uk);
      gate.complete();

      expect(await first, await second);
      expect(synth.calls, hasLength(1));
    });

    test('free requests used up: phone voice until the reset, no retries',
        () async {
      final reset = now.add(const Duration(hours: 5));
      final synth = _FakeSynth(
          error: VoiceUnavailable('limit', until: reset, limitReached: true));
      final voice = NaturalVoice(synth, cacheDir: () async => dir, clock: () => now);

      await expectLater(voice.clip('a', Accent.uk), throwsA(isA<VoiceUnavailable>()));
      await expectLater(voice.clip('b', Accent.uk), throwsA(isA<VoiceUnavailable>()));

      expect(synth.calls, ['uk:a']);
      expect(voice.limitResetsAt, reset);
    });
  });

  group('settings', () {
    test('settings saved before the natural voice move to British once',
        () async {
      final box = await freshBox();
      await box.put('app', {'accent': 'us', 'quizSize': 5});
      expect(SettingsStore(box).read().accent, Accent.uk);
      expect(SettingsStore(box).read().quizSize, 5);

      await box.put('app', {'accent': 'us', 'naturalVoice': true});
      expect(SettingsStore(box).read().accent, Accent.us);
    });
  });
}

class _FakeSynth implements SpeechSynthesizer {
  _FakeSynth({this.gate, this.error});

  final Future<void>? gate;
  final Object? error;
  final calls = <String>[];

  @override
  String voiceTag(Accent accent) => accent.name;

  @override
  Future<Uint8List> synthesize(String text, Accent accent) async {
    calls.add('${accent.name}:$text');
    if (gate != null) await gate;
    if (error != null) throw error!;
    return fakeWav;
  }
}
