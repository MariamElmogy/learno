// Real-device check of the natural voice: tap a speaker, the clip downloads
// once (spinner), plays to the end, and plays straight from the phone after.
//   flutter drive --driver=test_driver/integration_test.dart \
//     --target=integration_test/voice_flow_test.dart -d <device>
// Uses a few real AI voice requests.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:learno/app.dart';
import 'package:learno/core/di/injection.dart';
import 'package:learno/core/services/tts_service.dart';
import 'package:learno/features/ai/data/ai_settings_store.dart';
import 'package:learno/features/settings/presentation/settings_cubit.dart';
import 'package:path_provider/path_provider.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> settle(WidgetTester t, [int ms = 800]) async {
    for (var i = 0; i < ms ~/ 100; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<Duration> waitUntil(WidgetTester t, bool Function() done,
      {Duration timeout = const Duration(seconds: 40)}) async {
    final watch = Stopwatch()..start();
    while (!done()) {
      if (watch.elapsed > timeout) {
        await binding.takeScreenshot('zz_voice_timeout');
        throw TestFailure('Timed out after ${watch.elapsed}');
      }
      await t.pump(const Duration(milliseconds: 50));
    }
    return watch.elapsed;
  }

  Future<List<File>> clips() async {
    final dir = Directory('${(await getApplicationCacheDirectory()).path}/learno_voice');
    if (!await dir.exists()) return [];
    return dir.listSync().whereType<File>().where((f) => f.path.endsWith('.wav')).toList();
  }

  testWidgets('word speaker uses the natural British voice', (t) async {
    final logs = <String>[];
    final print = debugPrint;
    debugPrint = (m, {wrapWidth}) {
      logs.add(m ?? '');
      print(m, wrapWidth: wrapWidth);
    };
    addTearDown(() => debugPrint = print);

    await initDependencies();
    await t.pumpWidget(const LearnoApp());
    await settle(t, 1500);

    final settings = sl<SettingsCubit>().state;
    expect(settings.naturalVoice, isTrue);
    debugPrint('VOICE accent=${settings.accent.label}');
    final tts = sl<TtsService>();
    final before = (await clips()).length;

    // Look up a phrase and tap its speaker.
    final field = find.byType(TextField).first;
    await t.tap(field);
    await settle(t, 300);
    await t.enterText(field, 'break the ice');
    await settle(t, 300);
    await t.tap(find.byTooltip('Look up'));
    final lookup = Stopwatch()..start();
    while (find.text('Add to my words').evaluate().isEmpty) {
      if (lookup.elapsed > const Duration(seconds: 60)) {
        throw TestFailure('Lookup timed out');
      }
      await t.pump(const Duration(milliseconds: 200));
    }
    await settle(t, 800);

    final speaker = find.byTooltip('Listen (hold for slow)').first;
    await t.tap(speaker);
    await t.pump(const Duration(milliseconds: 120));
    expect(tts.preparing.value, isTrue, reason: 'first play downloads the clip');
    await binding.takeScreenshot('v1_preparing');

    final ready = await waitUntil(t, () => !tts.preparing.value);
    expect(tts.speaking.value, 'break the ice', reason: 'clip is playing');
    await t.pump(const Duration(milliseconds: 300));
    await binding.takeScreenshot('v2_playing');
    final played = await waitUntil(t, () => tts.speaking.value == null);
    debugPrint('VOICE first play: ready in ${ready.inMilliseconds} ms, '
        'played ${played.inMilliseconds} ms');

    final saved = await clips();
    expect(saved.length, before + 1, reason: 'clip saved on the phone');
    final newest = saved.reduce(
        (a, b) => a.statSync().modified.isAfter(b.statSync().modified) ? a : b);
    debugPrint('VOICE clip ${newest.path} ${newest.lengthSync()} bytes');
    expect(newest.lengthSync(), greaterThan(20000));

    // Second tap: straight from the saved file, no download.
    await t.tap(speaker);
    await t.pump(const Duration(milliseconds: 50));
    final again = await waitUntil(t, () => !tts.preparing.value);
    expect(again, lessThan(const Duration(seconds: 1)));
    await waitUntil(t, () => tts.speaking.value == null);
    expect((await clips()).length, saved.length);
    debugPrint('VOICE second play ready in ${again.inMilliseconds} ms');

    // Hold for slow: same clip, slower.
    await t.longPress(speaker);
    await waitUntil(t, () => tts.speaking.value == 'break the ice',
        timeout: const Duration(seconds: 2));
    final slow = await waitUntil(t, () => tts.speaking.value == null);
    debugPrint('VOICE slow play ${slow.inMilliseconds} ms');
    expect(slow, greaterThan(played * 1.15));

    expect(logs.where((l) =>
        l.contains('Natural voice unavailable') ||
        l.contains('natural clip failed')), isEmpty);
    debugPrint('VOICE resting models: '
        '${sl<AiSettingsStore>().activeCooldowns(DateTime.now()).keys.toList()}');

    // Settings → Voice section.
    await t.tap(find.byTooltip('Settings').first);
    await settle(t, 1200);
    await binding.takeScreenshot('v3_settings');
  });
}
