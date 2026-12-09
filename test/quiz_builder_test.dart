import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:learno/features/quiz/data/quiz_ai_source.dart';
import 'package:learno/features/quiz/domain/quiz_builder.dart';
import 'package:learno/features/quiz/domain/quiz_question.dart';
import 'package:learno/features/vocabulary/domain/word.dart';

import 'helpers.dart';

void main() {
  final builder = QuizBuilder(random: Random(1));
  final now = DateTime(2026, 10, 27, 12);

  final words = [
    sampleWord('exhausted',
        meaning: 'Extremely tired.',
        examples: ['I\'m exhausted after that long shift.']),
    sampleWord('cozy',
        meaning: 'Warm and comfortable.', examples: ['This café is so cozy.']),
    sampleWord('figure out',
        meaning: 'To understand or solve something.',
        examples: ['I can\'t figure out this app.']),
    sampleWord('awkward',
        meaning: 'Uncomfortable or embarrassing.',
        examples: ['That silence was awkward.']),
  ];

  test('every quiz mixes reading, writing and speaking', () {
    expect(builder.kindsFor(4), [
      QuizKind.fillBlank,
      QuizKind.write,
      QuizKind.speak,
      QuizKind.meaning,
    ]);
  });

  test('picks due words, most overdue first', () {
    final later = sampleWord('later',
        review: ReviewState(dueAt: now.add(const Duration(days: 2))));
    final old = sampleWord('old',
        review: ReviewState(dueAt: now.subtract(const Duration(days: 3))));
    final recent = sampleWord('recent',
        review: ReviewState(dueAt: now.subtract(const Duration(hours: 1))));
    final picked = builder.pickDue([later, recent, old], now, 8);
    expect(picked.map((w) => w.text), ['old', 'recent']);
  });

  test('offline quiz builds gaps from saved examples', () {
    final questions = builder.build(words, all: words);
    final blank = questions.firstWhere((q) => q.kind == QuizKind.fillBlank);

    expect(blank.prompt, contains(QuizBuilder.blank));
    expect(blank.options.length, 4);
    expect(blank.options.toSet().length, 4);
    expect(blank.fullSentence, isNot(contains(QuizBuilder.blank)));
    expect(blank.options[blank.answerIndex].toLowerCase(),
        isIn(['exhausted', 'cozy', 'figure out', 'awkward']));
  });

  test('uses AI material when it is valid', () {
    final ai = {
      for (final w in words)
        w.text: QuizMaterial(
          word: w.text,
          blankSentence: 'My friend said it was ___ today.',
          answer: w.text,
          distractors: const ['purple', 'quickly', 'banana'],
          situation: 'Tell me about ${w.text}.',
          sampleAnswer: 'Sample ${w.text}.',
          wrongMeanings: const ['Wrong one.', 'Wrong two.', 'Wrong three.'],
        ),
    };
    final questions = builder.build(words, all: words, materials: ai);

    final blank = questions.firstWhere((q) => q.kind == QuizKind.fillBlank);
    expect(blank.prompt, 'My friend said it was ____ today.');
    expect(blank.options, containsAll(['purple', 'quickly', 'banana']));

    final write = questions.firstWhere((q) => q.kind == QuizKind.write);
    expect(write.prompt, startsWith('Tell me about'));
    expect(write.sampleAnswer, startsWith('Sample'));

    final meaning = questions.firstWhere((q) => q.kind == QuizKind.meaning);
    expect(meaning.options, contains('Wrong one.'));
    expect(meaning.options[meaning.answerIndex], meaning.word.info.meaning);
  });

  test('falls back when AI material has no blank', () {
    final bad = {
      'exhausted': const QuizMaterial(
        word: 'exhausted',
        blankSentence: 'No gap here.',
        answer: 'exhausted',
        distractors: ['a', 'b', 'c'],
      ),
    };
    final one = [words.first];
    final q = builder.build(one, all: words, materials: bad).single;
    expect(q.kind, QuizKind.fillBlank);
    expect(q.prompt, 'I\'m ____ after that long shift.');
  });

  test('works with a single saved word', () {
    final one = [words.first];
    final q = builder.build(one, all: one).single;
    expect(q.options.length, 4);
    expect(q.options.toSet().length, 4);
  });

  test('offline grading checks the word was used', () {
    final q = QuizQuestion(
      word: words.first,
      kind: QuizKind.write,
      prompt: 'How was work?',
      sampleAnswer: 'I\'m exhausted.',
    );
    expect(QuizAiSource.offlineGrade(q, 'I am totally exhausted today').verdict,
        Verdict.almost);
    expect(QuizAiSource.offlineGrade(q, 'I am tired').verdict, Verdict.tryAgain);
  });
}
