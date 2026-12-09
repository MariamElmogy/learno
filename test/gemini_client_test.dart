import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learno/core/error/exceptions.dart';
import 'package:learno/features/ai/data/ai_settings_store.dart';
import 'package:learno/features/ai/data/gemini_client.dart';
import 'package:learno/features/ai/data/model_catalog.dart';
import 'package:learno/features/ai/domain/ai_model.dart';

import 'helpers.dart';

void main() {
  late AiSettingsStore store;
  final now = DateTime.utc(2026, 10, 27, 12);

  const schema = {
    'type': 'OBJECT',
    'properties': {
      'ok': {'type': 'BOOLEAN'}
    },
  };
  const turns = [GeminiTurn.user('hi')];

  final first = ModelCatalog.builtIn[0].id;
  final second = ModelCatalog.builtIn[1].id;
  final third = ModelCatalog.builtIn[2].id;

  GeminiClient clientWith(FakeAdapter adapter) {
    final dio = Dio(BaseOptions(baseUrl: 'https://example.test'))
      ..httpClientAdapter = adapter;
    return GeminiClient(store: store, dio: dio, clock: () => now);
  }

  setUp(() async {
    store = AiSettingsStore(await freshBox());
    await store.setCustomKey('test-key');
    await store.setActiveModel(first);
  });

  test('uses the active model when it works', () async {
    final adapter = FakeAdapter((_) => geminiOk({'ok': true}));
    final client = clientWith(adapter);

    final json = await client.generateJson(turns: turns, schema: schema);

    expect(json, {'ok': true});
    expect(adapter.modelsCalled, [first]);
    expect(adapter.requests.single.headers['x-goog-api-key'], 'test-key');
  });

  test('daily limit: switches to the next model, tells the UI, rests the old one',
      () async {
    final adapter = FakeAdapter((o) =>
        o.path.contains(first) ? dailyQuotaError() : geminiOk({'ok': true}));
    final client = clientWith(adapter);
    final switches = <ModelSwitch>[];
    client.switches.listen(switches.add);

    final json = await client.generateJson(turns: turns, schema: schema);
    await Future<void>.delayed(Duration.zero);

    expect(json, {'ok': true});
    expect(adapter.modelsCalled, [first, second]);
    expect(store.activeModel, second);
    expect(switches.single.from.id, first);
    expect(switches.single.to.id, second);
    expect(switches.single.message, contains('daily free limit'));

    final rest = store.cooldownFor(first, now)!;
    expect(rest.kind, AiErrorKind.quota);
    expect(rest.perDay, isTrue);
    // Free limits reset at midnight Pacific = 08:00 UTC the next day.
    expect(rest.until.toUtc(), DateTime.utc(2026, 10, 28, 8));
  });

  test('skips models that are resting', () async {
    await store.setCooldown(
      second,
      ModelCooldown(
          until: now.add(const Duration(hours: 1)), kind: AiErrorKind.quota),
    );
    final adapter = FakeAdapter((o) =>
        o.path.contains(first) ? dailyQuotaError() : geminiOk({'ok': true}));

    await clientWith(adapter).generateJson(turns: turns, schema: schema);

    expect(adapter.modelsCalled, [first, third]);
    expect(store.activeModel, third);
  });

  test('auto-switch off: fails with a hint to use the menu', () async {
    await store.setAutoSwitch(false);
    final adapter = FakeAdapter((_) => dailyQuotaError());

    await expectLater(
      clientWith(adapter).generateJson(turns: turns, schema: schema),
      throwsA(isA<AiException>().having(
          (e) => e.message, 'message', contains('Pick another model'))),
    );
    expect(adapter.modelsCalled, [first]);
    expect(store.activeModel, first);
    expect(store.cooldownFor(first, now), isNotNull);
  });

  test('a rejected key does not switch models', () async {
    final adapter = FakeAdapter(
        (_) => googleError(403, 'PERMISSION_DENIED', 'Permission denied.'));

    await expectLater(
      clientWith(adapter).generateJson(turns: turns, schema: schema),
      throwsA(isA<AiException>()
          .having((e) => e.kind, 'kind', AiErrorKind.auth)),
    );
    expect(adapter.modelsCalled, [first]);
  });

  test('retries without thinking settings when a model rejects them',
      () async {
    final bodies = <Map>[];
    final adapter = FakeAdapter((o) {
      final body = o.data is String ? jsonDecode(o.data as String) : o.data;
      bodies.add(body as Map);
      final config = body['generationConfig'] as Map;
      return config.containsKey('thinkingConfig')
          ? googleError(400, 'INVALID_ARGUMENT', 'Thinking level is not supported.')
          : geminiOk({'ok': true});
    });

    await clientWith(adapter).generateJson(turns: turns, schema: schema);

    expect(adapter.modelsCalled, [first, first]);
    expect((bodies.last['generationConfig'] as Map).containsKey('thinkingConfig'),
        isFalse);
  });

  test('reads JSON wrapped in a code fence', () async {
    final adapter = FakeAdapter((_) => jsonBody({
          'candidates': [
            {
              'content': {
                'parts': [
                  {'text': '```json\n{"ok": true}\n```'}
                ]
              }
            }
          ]
        }));

    final json =
        await clientWith(adapter).generateJson(turns: turns, schema: schema);
    expect(json, {'ok': true});
  });

  test('gives up after a few models and explains', () async {
    final adapter = FakeAdapter((_) => dailyQuotaError());

    await expectLater(
      clientWith(adapter).generateJson(turns: turns, schema: schema),
      throwsA(isA<AiException>()
          .having((e) => e.message, 'message', contains('All the AI models'))),
    );
    expect(adapter.modelsCalled.length, GeminiClient.maxModelsPerRequest);
  });

  test('testModel clears a rest period on success', () async {
    await store.setCooldown(
      first,
      ModelCooldown(until: now.add(const Duration(hours: 3)), kind: AiErrorKind.busy),
    );
    final adapter = FakeAdapter((_) => geminiOk({'ok': true}));

    final check = await clientWith(adapter).testModel(first);

    expect(check.ok, isTrue);
    expect(store.cooldownFor(first, now), isNull);
  });

  test('filters Google\'s model list down to text models', () async {
    final adapter = FakeAdapter((_) => jsonBody({
          'models': [
            {
              'name': 'models/gemini-3.6-flash',
              'displayName': 'Gemini 3.6 Flash',
              'supportedGenerationMethods': ['generateContent'],
            },
            {
              'name': 'models/gemini-3.8-flash-tts',
              'supportedGenerationMethods': ['generateContent'],
            },
            {
              'name': 'models/text-embedding-004',
              'supportedGenerationMethods': ['embedContent'],
            },
          ]
        }));

    final models = await clientWith(adapter).fetchAvailableModels();
    expect(models.map((m) => m.id), ['gemini-3.6-flash']);
  });
}
