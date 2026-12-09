// End-to-end run through the real app with the real AI, saving screenshots.
//   flutter drive --driver=test_driver/integration_test.dart \
//     --target=integration_test/app_flow_test.dart -d <device>
// Screenshots land in build/screenshots/. Clears the app's saved words first.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:integration_test/integration_test.dart';
import 'package:learno/app.dart';
import 'package:learno/core/di/injection.dart';
import 'package:learno/features/progress/data/progress_repository.dart';
import 'package:learno/features/vocabulary/data/word_repository.dart';
import 'package:learno/features/vocabulary/presentation/cubit/words_cubit.dart';
import 'package:learno/features/progress/progress_cubit.dart';
import 'package:learno/features/quiz/presentation/cubit/quiz_cubit.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> waitFor(WidgetTester t, Finder f,
      {Duration timeout = const Duration(seconds: 90)}) async {
    final end = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(end)) {
      await t.pump(const Duration(milliseconds: 300));
      if (f.evaluate().isNotEmpty) return;
    }
    await binding.takeScreenshot('zz_timeout');
    throw TestFailure('Timed out waiting for $f');
  }

  Future<void> settle(WidgetTester t, [int ms = 800]) async {
    for (var i = 0; i < ms ~/ 100; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> shot(WidgetTester t, String name) async {
    await settle(t, 600);
    await binding.takeScreenshot(name);
  }

  Future<void> lookUp(WidgetTester t, String word) async {
    final field = find.byType(TextField).first;
    for (var attempt = 0; attempt < 3; attempt++) {
      await t.tap(field);
      await settle(t, 300);
      await t.enterText(field, word);
      await settle(t, 300);
      if (find.byTooltip('Look up').evaluate().isNotEmpty) break;
    }
    await t.tap(find.byTooltip('Look up'));
    await waitFor(t, find.text('Add to my words'));
    await settle(t, 600); // let the result card finish animating in
  }

  Future<void> tapVisible(WidgetTester t, Finder f) async {
    await t.scrollUntilVisible(f, 300, scrollable: find.byType(Scrollable).first);
    await settle(t, 300);
    await t.tap(f);
  }

  testWidgets('learn → words → quiz → speak → model menu', (t) async {
    await initDependencies();
    await Hive.box(WordRepository.wordsBox).clear();
    await Hive.box(ProgressRepository.boxName).clear();
    sl<WordsCubit>().refresh();
    sl<ProgressCubit>().refresh();

    await t.pumpWidget(const LearnoApp());
    await shot(t, '01_home');

    // --- Learn: look up and save three words ---------------------------------
    await lookUp(t, 'exhausted');
    await shot(t, '02_lookup');
    await t.drag(find.byType(ListView).first, const Offset(0, -500));
    await shot(t, '03_lookup_scrolled');
    await tapVisible(t, find.text('Add to my words'));
    await waitFor(t, find.text('In your words'));

    for (final w in ['figure out', 'awkward']) {
      await tapVisible(t, find.text('New word'));
      await settle(t);
      await lookUp(t, w);
      await tapVisible(t, find.text('Add to my words'));
      await waitFor(t, find.text('In your words'));
    }
    await tapVisible(t, find.text('New word'));
    await shot(t, '04_home_with_words');

    // --- My words ------------------------------------------------------------
    await t.tap(find.text('My words'));
    await shot(t, '05_my_words');

    // --- Quiz ----------------------------------------------------------------
    await t.tap(find.text('Quiz'));
    await shot(t, '06_quiz_overview');
    await t.tap(find.text('Start today\'s quiz'));
    await waitFor(t, find.text('1 / 3'));

    for (var i = 1; i <= 3; i++) {
      await shot(t, '07_q${i}_question');
      if (find.text('Type instead').evaluate().isNotEmpty) {
        await t.tap(find.text('Type instead'));
        await settle(t);
      }
      final field = find.byType(TextField);
      if (field.evaluate().isNotEmpty) {
        final word = ['exhausted', 'figure out', 'awkward'].firstWhere(
            (w) => find.textContaining('Use “$w”').evaluate().isNotEmpty);
        final sentence = switch (word) {
          'exhausted' => 'I was so exhausted after I work all day yesterday.',
          'figure out' => 'Can you help me figure out this new phone?',
          _ => 'It was awkward when I forgot my friend name.',
        };
        await t.enterText(field.first, sentence);
        await settle(t, 300);
        final check = find.text('Check my sentence');
        await t.ensureVisible(check);
        await t.tap(check);
      } else {
        // Multiple choice: pick the right answer.
        final q = (sl<QuizCubit>().state as QuizRunning).current;
        final option = find.text(q.options[q.answerIndex]).last;
        await t.ensureVisible(option);
        await t.tap(option);
      }
      final next = i == 3 ? find.text('See my results') : find.text('Next');
      await waitFor(t, next);
      await t.pump(const Duration(milliseconds: 300));
      await shot(t, '08_q${i}_answered');
      await t.tap(next);
      await settle(t);
    }
    await waitFor(t, find.text('Done'));
    await shot(t, '09_quiz_results');
    await t.tap(find.text('Done'));
    await settle(t);

    // --- Speak ---------------------------------------------------------------
    await t.tap(find.text('Speak'));
    await shot(t, '10_speak');
    await t.tap(find.text('Ordering coffee'));
    await waitFor(t, find.byIcon(Icons.lightbulb_outline_rounded));
    await shot(t, '11_chat_opening');
    await t.enterText(find.byType(TextField).last,
        'i want order one big coffee with milks please');
    await settle(t, 300);
    await t.tap(find.byIcon(Icons.send_rounded));
    await waitFor(t, find.text('More natural:'));
    await shot(t, '12_chat_correction');
    await t.pageBack();
    await settle(t);

    // --- Model menu ----------------------------------------------------------
    await t.tap(find.byIcon(Icons.auto_awesome_rounded).first);
    await shot(t, '13_model_menu');
    await t.tap(find.text('Manage models & key…'));
    await settle(t, 1200);
    await shot(t, '14_ai_models_page');
  }, timeout: const Timeout(Duration(minutes: 10)));
}
