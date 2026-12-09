// ignore_for_file: avoid_print
// Calls the real Gemini API with Learno's prompts and prints the answers.
// Skipped by default; run with:
//   LEARNO_LIVE=1 flutter test test/live_ai_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:learno/features/ai/data/ai_settings_store.dart';
import 'package:learno/features/ai/data/gemini_client.dart';
import 'package:learno/features/conversation/data/conversation_ai_source.dart';
import 'package:learno/features/conversation/domain/chat_message.dart';
import 'package:learno/features/conversation/domain/scenario.dart';
import 'package:learno/features/quiz/data/quiz_ai_source.dart';
import 'package:learno/features/quiz/domain/quiz_builder.dart';
import 'package:learno/features/quiz/domain/quiz_question.dart';
import 'package:learno/features/vocabulary/data/word_ai_source.dart';
import 'package:learno/features/vocabulary/domain/word.dart';

import 'helpers.dart';

void main() {
  final live = Platform.environment['LEARNO_LIVE'] == '1';
  late GeminiClient client;

  setUpAll(() async {
    final store = AiSettingsStore(await freshBox());
    final model = Platform.environment['LEARNO_MODEL'];
    if (model != null) await store.setActiveModel(model);
    client = GeminiClient(store: store);
    client.switches.listen((s) => print('SWITCH: ${s.message}'));
  });

  void show(String label, Object? value) =>
      print('\n=== $label ===\n${const JsonEncoder.withIndent('  ').convert(value)}');

  final saved = <String, WordInfo>{};

  test('lookup', () async {
    final ai = WordAiSource(client);
    for (final q in ['exhausted', 'figure out', 'recieve', 'asdfghjk']) {
      final watch = Stopwatch()..start();
      final r = await ai.lookup(q);
      switch (r) {
        case LookupFound(:final info, :final correctedFrom):
          saved[info.text] = info;
          show('$q (${watch.elapsed.inMilliseconds}ms, corrected from: $correctedFrom)',
              info.toJson());
          expect(info.meaning, isNotEmpty);
          expect(info.examples.length, greaterThanOrEqualTo(2));
        case LookupNotFound(:final suggestions):
          show('$q NOT FOUND (${watch.elapsed.inMilliseconds}ms)', suggestions);
          expect(q, 'asdfghjk');
      }
    }
  }, skip: !live, timeout: const Timeout(Duration(minutes: 3)));

  test('quiz materials + grading', () async {
    final ai = QuizAiSource(client);
    final words = [
      for (final info in saved.values)
        Word(id: info.text, info: info, addedAt: DateTime.now(), review: ReviewState.fresh(DateTime.now())),
    ];
    final watch = Stopwatch()..start();
    final materials = await ai.materials(words);
    show('materials (${watch.elapsed.inMilliseconds}ms)', {
      for (final e in materials.entries)
        e.key: {
          'blank': e.value.blankSentence,
          'answer': e.value.answer,
          'distractors': e.value.distractors,
          'situation': e.value.situation,
          'sample': e.value.sampleAnswer,
          'wrongMeanings': e.value.wrongMeanings,
        }
    });
    expect(materials.length, words.length);

    final questions = QuizBuilder().build(words, all: words, materials: materials);
    for (final q in questions) {
      expect(q.prompt, isNotEmpty);
      if (q.kind == QuizKind.fillBlank) expect(q.prompt, contains(QuizBuilder.blank));
    }

    final exhausted = words.firstWhere((w) => w.text == 'exhausted');
    final q = QuizQuestion(
      word: exhausted,
      kind: QuizKind.write,
      prompt: materials['exhausted']!.situation,
    );
    for (final (answer, spoken) in [
      ('I am so exhausted after working twelve hours today.', false),
      ('yesterday I was very exhausted because I am work all day', true),
      ('The exhausted is on the table.', false),
    ]) {
      final f = await ai.grade(q, answer, spoken: spoken);
      show('grade: "$answer"', {
        'verdict': f.verdict.name,
        'feedback': f.feedback,
        'better': f.better,
      });
    }
  }, skip: !live, timeout: const Timeout(Duration(minutes: 3)));

  test('conversation', () async {
    final ai = ConversationAiSource(client);
    final scenario = Scenario.byId('coffee');
    final history = <ChatMessage>[];
    var reply = await ai.reply(scenario: scenario, history: history, studyWords: ['exhausted']);
    show('opener', {'reply': reply.reply, 'better': reply.better, 'suggestions': reply.suggestions});
    expect(reply.better, isEmpty);
    history
      ..add(ChatMessage.ai(reply.reply))
      ..add(const ChatMessage.learner('i want order one big coffee with milks please'));
    reply = await ai.reply(scenario: scenario, history: history, studyWords: ['exhausted']);
    show('after a mistake', {
      'reply': reply.reply,
      'better': reply.better,
      'why': reply.why,
      'suggestions': reply.suggestions,
    });
    expect(reply.better, isNotEmpty);
  }, skip: !live, timeout: const Timeout(Duration(minutes: 3)));
}
