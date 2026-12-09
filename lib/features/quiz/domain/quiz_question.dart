import 'package:equatable/equatable.dart';

import '../../vocabulary/domain/srs.dart';
import '../../vocabulary/domain/word.dart';

enum QuizKind {
  /// Pick the word that completes a real-life sentence.
  fillBlank,

  /// Pick what the word means.
  meaning,

  /// Write a sentence using the word in a real-life situation.
  write,

  /// Say a sentence using the word in a real-life situation.
  speak,
}

class QuizQuestion extends Equatable {
  const QuizQuestion({
    required this.word,
    required this.kind,
    required this.prompt,
    this.options = const [],
    this.answerIndex = 0,
    this.fullSentence = '',
    this.sampleAnswer = '',
  });

  final Word word;
  final QuizKind kind;

  /// fillBlank: the sentence with "____". meaning: the word.
  /// write/speak: the real-life situation to respond to.
  final String prompt;

  /// Choices for fillBlank / meaning.
  final List<String> options;
  final int answerIndex;

  /// fillBlank: the complete sentence, shown after answering.
  final String fullSentence;

  /// write/speak: a natural example answer, shown after answering.
  final String sampleAnswer;

  bool get isChoice => kind == QuizKind.fillBlank || kind == QuizKind.meaning;

  @override
  List<Object?> get props =>
      [word.id, kind, prompt, options, answerIndex, fullSentence, sampleAnswer];
}

enum Verdict { great, almost, tryAgain }

/// What the teacher (AI) says about a written or spoken sentence.
class SentenceFeedback extends Equatable {
  const SentenceFeedback({
    required this.verdict,
    required this.feedback,
    this.better = '',
    this.offline = false,
  });

  final Verdict verdict;
  final String feedback;

  /// A more natural way to say the learner's sentence.
  final String better;

  /// Checked without AI (only whether the word was used).
  final bool offline;

  ReviewGrade get grade => switch (verdict) {
        Verdict.great => ReviewGrade.good,
        Verdict.almost => ReviewGrade.hard,
        Verdict.tryAgain => ReviewGrade.again,
      };

  @override
  List<Object?> get props => [verdict, feedback, better, offline];
}

/// The learner's answer to one question.
class QuizAnswer extends Equatable {
  const QuizAnswer({
    required this.grade,
    this.chosenIndex,
    this.text,
    this.spoken = false,
    this.feedback,
    this.skipped = false,
  });

  final ReviewGrade grade;
  final int? chosenIndex;
  final String? text;
  final bool spoken;
  final SentenceFeedback? feedback;
  final bool skipped;

  bool get correct => grade != ReviewGrade.again;

  @override
  List<Object?> get props => [grade, chosenIndex, text, spoken, feedback, skipped];
}

/// AI-written material for one word, turned into a question by the builder.
class QuizMaterial extends Equatable {
  const QuizMaterial({
    required this.word,
    this.blankSentence = '',
    this.answer = '',
    this.distractors = const [],
    this.situation = '',
    this.sampleAnswer = '',
    this.wrongMeanings = const [],
  });

  final String word;
  final String blankSentence;
  final String answer;
  final List<String> distractors;
  final String situation;
  final String sampleAnswer;
  final List<String> wrongMeanings;

  @override
  List<Object?> get props =>
      [word, blankSentence, answer, distractors, situation, sampleAnswer, wrongMeanings];
}
