import 'package:equatable/equatable.dart';
import 'package:hive/hive.dart';

class ProgressStats extends Equatable {
  const ProgressStats({
    required this.streak,
    required this.bestStreak,
    required this.doneToday,
    required this.totalAnswers,
    required this.totalCorrect,
  });

  /// Days in a row with a finished quiz (still alive if the last one was
  /// yesterday).
  final int streak;
  final int bestStreak;
  final bool doneToday;
  final int totalAnswers;
  final int totalCorrect;

  @override
  List<Object?> get props =>
      [streak, bestStreak, doneToday, totalAnswers, totalCorrect];
}

/// Daily streak and totals.
class ProgressRepository {
  ProgressRepository(this._box, {DateTime Function()? clock})
      : _now = clock ?? DateTime.now;

  static const boxName = 'progress';

  final Box _box;
  final DateTime Function() _now;

  static String _day(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  ProgressStats stats() {
    final now = _now();
    final today = _day(now);
    final yesterday = _day(now.subtract(const Duration(days: 1)));
    final last = _box.get('lastQuizDay') as String?;
    final stored = (_box.get('streak') as int?) ?? 0;
    final alive = last == today || last == yesterday;
    return ProgressStats(
      streak: alive ? stored : 0,
      bestStreak: (_box.get('bestStreak') as int?) ?? 0,
      doneToday: last == today,
      totalAnswers: (_box.get('totalAnswers') as int?) ?? 0,
      totalCorrect: (_box.get('totalCorrect') as int?) ?? 0,
    );
  }

  Future<void> recordAnswer({required bool correct}) async {
    await _box.put('totalAnswers', ((_box.get('totalAnswers') as int?) ?? 0) + 1);
    if (correct) {
      await _box.put(
          'totalCorrect', ((_box.get('totalCorrect') as int?) ?? 0) + 1);
    }
  }

  /// Call when a quiz is finished. Extends the streak once per day.
  Future<ProgressStats> recordQuizFinished() async {
    final now = _now();
    final today = _day(now);
    final current = stats();
    if (!current.doneToday) {
      final streak = current.streak + 1;
      await _box.put('streak', streak);
      await _box.put('lastQuizDay', today);
      if (streak > current.bestStreak) await _box.put('bestStreak', streak);
    }
    return stats();
  }
}
