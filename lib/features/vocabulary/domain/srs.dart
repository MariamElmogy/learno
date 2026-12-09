import 'word.dart';

/// How well the learner did on one review.
enum ReviewGrade {
  /// Wrong — see it again tomorrow.
  again,

  /// Right, but with a mistake or a struggle.
  hard,

  /// Right.
  good,
}

/// A small SM-2 style scheduler: words you know come back less and less
/// often; words you miss come back tomorrow.
class Srs {
  const Srs._();

  static ReviewState review(ReviewState s, ReviewGrade grade, DateTime now) {
    switch (grade) {
      case ReviewGrade.again:
        return ReviewState(
          dueAt: _daysFrom(now, 1),
          repetition: 0,
          intervalDays: 1,
          ease: (s.ease - 0.2).clamp(1.3, 3.0),
          lastReviewedAt: now,
          timesCorrect: s.timesCorrect,
          timesWrong: s.timesWrong + 1,
        );
      case ReviewGrade.hard:
        final interval =
            s.repetition == 0 ? 1 : (s.intervalDays * 1.2).round().clamp(1, 365);
        return ReviewState(
          dueAt: _daysFrom(now, interval),
          repetition: s.repetition + 1,
          intervalDays: interval,
          ease: (s.ease - 0.15).clamp(1.3, 3.0),
          lastReviewedAt: now,
          timesCorrect: s.timesCorrect + 1,
          timesWrong: s.timesWrong,
        );
      case ReviewGrade.good:
        final interval = switch (s.repetition) {
          0 => 1,
          1 => 3,
          _ => (s.intervalDays * s.ease).round().clamp(1, 365),
        };
        return ReviewState(
          dueAt: _daysFrom(now, interval),
          repetition: s.repetition + 1,
          intervalDays: interval,
          ease: (s.ease + 0.1).clamp(1.3, 3.0),
          lastReviewedAt: now,
          timesCorrect: s.timesCorrect + 1,
          timesWrong: s.timesWrong,
        );
    }
  }

  /// Start of the day [days] from [now], so a word is due all day long
  /// rather than from the exact minute it was reviewed.
  static DateTime _daysFrom(DateTime now, int days) =>
      DateTime(now.year, now.month, now.day).add(Duration(days: days));
}
