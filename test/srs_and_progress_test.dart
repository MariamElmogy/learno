import 'package:flutter_test/flutter_test.dart';
import 'package:learno/core/util/json_extract.dart';
import 'package:learno/core/util/word_forms.dart';
import 'package:learno/features/progress/data/progress_repository.dart';
import 'package:learno/features/vocabulary/domain/srs.dart';
import 'package:learno/features/vocabulary/domain/word.dart';

import 'helpers.dart';

void main() {
  group('Srs', () {
    final now = DateTime(2026, 10, 27, 15, 30);

    test('right answers space reviews further apart', () {
      var s = ReviewState.fresh(now);
      s = Srs.review(s, ReviewGrade.good, now);
      expect(s.intervalDays, 1);
      expect(s.dueAt, DateTime(2026, 10, 28));
      s = Srs.review(s, ReviewGrade.good, now);
      expect(s.intervalDays, 3);
      s = Srs.review(s, ReviewGrade.good, now);
      expect(s.intervalDays, greaterThan(6));
      expect(s.timesCorrect, 3);
    });

    test('a wrong answer brings the word back tomorrow', () {
      var s = ReviewState.fresh(now);
      for (var i = 0; i < 4; i++) {
        s = Srs.review(s, ReviewGrade.good, now);
      }
      final ease = s.ease;
      s = Srs.review(s, ReviewGrade.again, now);
      expect(s.intervalDays, 1);
      expect(s.repetition, 0);
      expect(s.ease, lessThan(ease));
      expect(s.timesWrong, 1);
    });

    test('mastered after three weeks', () {
      expect(ReviewState(dueAt: now, intervalDays: 21).mastered, isTrue);
      expect(ReviewState(dueAt: now, intervalDays: 20).mastered, isFalse);
    });
  });

  group('ProgressRepository streak', () {
    test('grows on consecutive days and resets after a gap', () async {
      var today = DateTime(2026, 10, 20, 9);
      final repo = ProgressRepository(await freshBox(), clock: () => today);

      expect((await repo.recordQuizFinished()).streak, 1);
      // A second quiz the same day doesn't count twice.
      expect((await repo.recordQuizFinished()).streak, 1);

      today = DateTime(2026, 10, 21, 22);
      expect(repo.stats().streak, 1); // still alive until today ends
      expect((await repo.recordQuizFinished()).streak, 2);

      today = DateTime(2026, 10, 24, 8);
      expect(repo.stats().streak, 0);
      expect((await repo.recordQuizFinished()).streak, 1);
      expect(repo.stats().bestStreak, 2);
    });
  });

  group('WordForms', () {
    test('finds common endings', () {
      expect(WordForms.find('I was so exhausted.', 'exhausted')?.group(0), 'exhausted');
      expect(WordForms.contains('She studied all night', 'study'), isTrue);
      expect(WordForms.contains('Such a cozier room', 'cozy'), isTrue);
      expect(WordForms.contains('Never give it up!', 'give up'), isTrue);
      expect(WordForms.contains('I figured it out', 'figure out'), isTrue);
      expect(WordForms.contains('Nothing here', 'exhausted'), isFalse);
    });
  });

  group('extractJsonObject', () {
    test('handles fences and extra text', () {
      expect(extractJsonObject('{"a":1}'), {'a': 1});
      expect(extractJsonObject('```json\n{"a":1}\n```'), {'a': 1});
      expect(extractJsonObject('Sure! {"a":1} Hope it helps'), {'a': 1});
      expect(extractJsonObject('no json'), isNull);
    });
  });

  test('Word survives a JSON round trip', () {
    final w = sampleWord('cozy', examples: ['A cozy café.']);
    expect(Word.fromJson(w.toJson()), w);
  });
}
