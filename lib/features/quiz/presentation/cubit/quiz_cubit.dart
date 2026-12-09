import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../../progress/data/progress_repository.dart';
import '../../../vocabulary/data/word_repository.dart';
import '../../../vocabulary/domain/srs.dart';
import '../../data/quiz_ai_source.dart';
import '../../domain/quiz_builder.dart';
import '../../domain/quiz_question.dart';

sealed class QuizState extends Equatable {
  const QuizState();

  @override
  List<Object?> get props => [];
}

/// No quiz running; the tab shows today's overview.
class QuizIdle extends QuizState {
  const QuizIdle();
}

class QuizPreparing extends QuizState {
  const QuizPreparing();
}

class QuizRunning extends QuizState {
  const QuizRunning({
    required this.questions,
    required this.index,
    required this.answers,
    this.checking = false,
    this.offlineNote,
  });

  final List<QuizQuestion> questions;
  final int index;
  final Map<int, QuizAnswer> answers;

  /// Waiting for the AI to check a sentence.
  final bool checking;

  /// Set when the quiz was built without AI.
  final String? offlineNote;

  QuizQuestion get current => questions[index];
  QuizAnswer? get currentAnswer => answers[index];
  bool get isLast => index == questions.length - 1;

  QuizRunning copyWith({
    int? index,
    Map<int, QuizAnswer>? answers,
    bool? checking,
  }) =>
      QuizRunning(
        questions: questions,
        index: index ?? this.index,
        answers: answers ?? this.answers,
        checking: checking ?? this.checking,
        offlineNote: offlineNote,
      );

  @override
  List<Object?> get props => [questions, index, answers, checking, offlineNote];
}

class QuizFinished extends QuizState {
  const QuizFinished({
    required this.questions,
    required this.answers,
    required this.streak,
  });

  final List<QuizQuestion> questions;
  final Map<int, QuizAnswer> answers;
  final int streak;

  int get correct => answers.values.where((a) => a.correct).length;

  @override
  List<Object?> get props => [questions, answers, streak];
}

/// Runs one quiz session.
class QuizCubit extends Cubit<QuizState> {
  QuizCubit({
    required this._words,
    required this._progress,
    required this._ai,
    required this._quizSize,
    required this._onProgress,
    QuizBuilder? builder,
    DateTime Function()? clock,
  })  : _builder = builder ?? QuizBuilder(),
        _now = clock ?? DateTime.now,
        super(const QuizIdle());

  final WordRepository _words;
  final ProgressRepository _progress;
  final QuizAiSource _ai;
  final int Function() _quizSize;
  final VoidCallback _onProgress;
  final QuizBuilder _builder;
  final DateTime Function() _now;

  /// Starts today's quiz from due words, or — with [anyWords] — from the
  /// words reviewed longest ago.
  Future<void> start({bool anyWords = false}) async {
    final all = _words.all();
    final picked = anyWords
        ? _builder.pickAny(all, _quizSize())
        : _builder.pickDue(all, _now(), _quizSize());
    if (picked.isEmpty) return;

    emit(const QuizPreparing());
    Map<String, QuizMaterial> materials = const {};
    String? note;
    try {
      materials = await _ai.materials(picked);
    } on AiException catch (e) {
      debugPrint('Quiz material failed: $e');
      note = 'AI is unavailable (${e.message.replaceAll(RegExp(r'\.$'), '')}), '
          'so today\'s quiz uses your saved examples.';
    } catch (e) {
      debugPrint('Quiz material failed: $e');
      note = 'Today\'s quiz uses your saved examples.';
    }
    if (isClosed) return;

    final questions = _builder.build(picked, all: all, materials: materials);
    emit(QuizRunning(
      questions: questions,
      index: 0,
      answers: const {},
      offlineNote: note,
    ));
  }

  Future<void> choose(int optionIndex) async {
    final s = state;
    if (s is! QuizRunning || s.currentAnswer != null || !s.current.isChoice) {
      return;
    }
    final correct = optionIndex == s.current.answerIndex;
    await _record(
      s,
      QuizAnswer(
        grade: correct ? ReviewGrade.good : ReviewGrade.again,
        chosenIndex: optionIndex,
      ),
    );
  }

  /// Checks a written or spoken sentence with the AI (or offline if needed).
  Future<void> submitSentence(String text, {required bool spoken}) async {
    final s = state;
    final answer = text.trim();
    if (s is! QuizRunning || s.currentAnswer != null || s.checking) return;
    if (answer.isEmpty) return;

    emit(s.copyWith(checking: true));
    SentenceFeedback feedback;
    try {
      feedback = await _ai.grade(s.current, answer, spoken: spoken);
    } catch (e) {
      debugPrint('Grading failed: $e');
      feedback = QuizAiSource.offlineGrade(s.current, answer);
    }
    if (isClosed) return;
    final latest = state;
    if (latest is! QuizRunning || latest.index != s.index) return;
    await _record(
      latest.copyWith(checking: false),
      QuizAnswer(
        grade: feedback.grade,
        text: answer,
        spoken: spoken,
        feedback: feedback,
      ),
    );
  }

  /// "I don't know" — shows the answer and schedules the word for tomorrow.
  Future<void> skip() async {
    final s = state;
    if (s is! QuizRunning || s.currentAnswer != null || s.checking) return;
    await _record(s, const QuizAnswer(grade: ReviewGrade.again, skipped: true));
  }

  Future<void> next() async {
    final s = state;
    if (s is! QuizRunning || s.currentAnswer == null) return;
    if (!s.isLast) {
      emit(s.copyWith(index: s.index + 1));
      return;
    }
    final stats = await _progress.recordQuizFinished();
    _onProgress();
    if (isClosed) return;
    emit(QuizFinished(
      questions: s.questions,
      answers: s.answers,
      streak: stats.streak,
    ));
  }

  /// Leave the quiz. Answers so far are already saved.
  void quit() {
    if (!isClosed) emit(const QuizIdle());
  }

  Future<void> _record(QuizRunning s, QuizAnswer answer) async {
    emit(s.copyWith(answers: {...s.answers, s.index: answer}, checking: false));
    try {
      await _words.recordReview(s.current.word, answer.grade);
      await _progress.recordAnswer(correct: answer.correct);
    } catch (e) {
      debugPrint('Saving review failed: $e');
    }
    _onProgress();
  }
}
