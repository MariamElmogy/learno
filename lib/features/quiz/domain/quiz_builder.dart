import 'dart:math';

import '../../../core/util/word_forms.dart';
import '../../vocabulary/data/word_repository.dart';
import '../../vocabulary/domain/word.dart';
import 'quiz_question.dart';

/// Picks today's words and turns them into a mix of questions.
///
/// Questions come from AI material when available. Anything missing is built
/// from the word's saved examples, so a quiz always works — even offline.
class QuizBuilder {
  QuizBuilder({Random? random}) : _random = random ?? Random();

  final Random _random;

  static const blank = '____';

  /// The order question types rotate through, so every quiz has reading,
  /// writing and speaking.
  static const rotation = [
    QuizKind.fillBlank,
    QuizKind.write,
    QuizKind.speak,
    QuizKind.meaning,
  ];

  /// Words due today, most overdue first.
  List<Word> pickDue(List<Word> all, DateTime now, int size) {
    final due = all.where((w) => w.review.isDue(now)).toList()
      ..sort((a, b) => a.review.dueAt.compareTo(b.review.dueAt));
    return due.take(size).toList();
  }

  /// For "practise anyway": the words reviewed longest ago.
  List<Word> pickAny(List<Word> all, int size) {
    final sorted = [...all]..sort((a, b) {
        final at = a.review.lastReviewedAt ?? a.addedAt;
        final bt = b.review.lastReviewedAt ?? b.addedAt;
        return at.compareTo(bt);
      });
    return sorted.take(size).toList();
  }

  List<QuizKind> kindsFor(int count) =>
      [for (var i = 0; i < count; i++) rotation[i % rotation.length]];

  /// Builds the quiz. [all] is every saved word (used for wrong choices).
  List<QuizQuestion> build(
    List<Word> words, {
    required List<Word> all,
    Map<String, QuizMaterial> materials = const {},
  }) {
    final shuffled = [...words]..shuffle(_random);
    final kinds = kindsFor(shuffled.length);
    return [
      for (var i = 0; i < shuffled.length; i++)
        _question(
          shuffled[i],
          kinds[i],
          materials[WordRepository.normalize(shuffled[i].text)],
          all,
        ),
    ];
  }

  QuizQuestion _question(
      Word word, QuizKind kind, QuizMaterial? m, List<Word> all) {
    switch (kind) {
      case QuizKind.fillBlank:
        return _fromAiBlank(word, m) ??
            _offlineBlank(word, all) ??
            _meaning(word, m, all);
      case QuizKind.meaning:
        return _meaning(word, m, all);
      case QuizKind.write:
      case QuizKind.speak:
        return QuizQuestion(
          word: word,
          kind: kind,
          prompt: (m?.situation.isNotEmpty ?? false)
              ? m!.situation
              : _offlineSituation(word, kind),
          sampleAnswer: (m?.sampleAnswer.isNotEmpty ?? false)
              ? m!.sampleAnswer
              : (word.info.examples.isNotEmpty
                  ? word.info.examples.first.sentence
                  : ''),
        );
    }
  }

  QuizQuestion? _fromAiBlank(Word word, QuizMaterial? m) {
    if (m == null) return null;
    final sentence = normalizeBlank(m.blankSentence);
    final answer = m.answer.trim();
    if (!sentence.contains(blank) || answer.isEmpty) return null;
    final wrong = _unique(m.distractors, exclude: answer).take(3).toList();
    if (wrong.length < 3) return null;
    final options = _shuffleWithAnswer(answer, wrong);
    return QuizQuestion(
      word: word,
      kind: QuizKind.fillBlank,
      prompt: sentence,
      options: options.list,
      answerIndex: options.answerIndex,
      fullSentence: sentence.replaceFirst(blank, answer),
    );
  }

  QuizQuestion? _offlineBlank(Word word, List<Word> all) {
    for (final example in word.info.examples) {
      final match = WordForms.find(example.sentence, word.text);
      if (match == null) continue;
      final answer = match.group(0)!;
      final sentence = example.sentence.replaceRange(match.start, match.end, blank);
      final others = all
          .where((w) => w.id != word.id)
          .map((w) => w.text)
          .toList()
        ..shuffle(_random);
      final wrong =
          _unique([...others, ..._fallbackWords..shuffle(_random)], exclude: answer)
              .take(3)
              .toList();
      final options = _shuffleWithAnswer(answer, wrong);
      return QuizQuestion(
        word: word,
        kind: QuizKind.fillBlank,
        prompt: sentence,
        options: options.list,
        answerIndex: options.answerIndex,
        fullSentence: example.sentence,
      );
    }
    return null;
  }

  QuizQuestion _meaning(Word word, QuizMaterial? m, List<Word> all) {
    final right = word.info.meaning;
    final aiWrong = m?.wrongMeanings ?? const <String>[];
    final others = all
        .where((w) => w.id != word.id && w.info.meaning.isNotEmpty)
        .map((w) => w.info.meaning)
        .toList()
      ..shuffle(_random);
    final wrong = _unique(
      [...aiWrong, ...others, ..._fallbackMeanings..shuffle(_random)],
      exclude: right,
    ).take(3).toList();
    final options = _shuffleWithAnswer(right, wrong);
    return QuizQuestion(
      word: word,
      kind: QuizKind.meaning,
      prompt: word.text,
      options: options.list,
      answerIndex: options.answerIndex,
    );
  }

  String _offlineSituation(Word word, QuizKind kind) {
    final templates = kind == QuizKind.speak
        ? const [
            'A friend asks how your week is going. Answer using “{w}”.',
            'You\'re chatting with a coworker over coffee. Say something with “{w}”.',
            'Tell a friend about something that happened today, using “{w}”.',
          ]
        : const [
            'Text a friend about your plans for the weekend using “{w}”.',
            'Write a short message to a coworker that uses “{w}”.',
            'Describe something you saw or did this week using “{w}”.',
          ];
    return templates[_random.nextInt(templates.length)]
        .replaceAll('{w}', word.text);
  }

  /// Turns "___", "_____" or "[blank]" into the standard "____".
  static String normalizeBlank(String s) => s
      .replaceAll(RegExp(r'_{2,}'), blank)
      .replaceAll(RegExp(r'\[\s*blank\s*\]', caseSensitive: false), blank)
      .trim();

  List<String> _unique(List<String> items, {required String exclude}) {
    final seen = {exclude.trim().toLowerCase()};
    final out = <String>[];
    for (final raw in items) {
      final item = raw.trim();
      if (item.isEmpty) continue;
      if (seen.add(item.toLowerCase())) out.add(item);
    }
    return out;
  }

  ({List<String> list, int answerIndex}) _shuffleWithAnswer(
      String answer, List<String> wrong) {
    final list = [answer, ...wrong]..shuffle(_random);
    return (list: list, answerIndex: list.indexOf(answer));
  }

  // Used only when the learner has too few saved words for wrong choices.
  static final _fallbackWords = [
    'borrow',
    'nervous',
    'expensive',
    'suddenly',
    'improve',
    'quiet',
    'honest',
    'delicious',
    'arrive',
    'remind',
    'careful',
    'probably',
  ];

  static final _fallbackMeanings = [
    'Feeling worried about something that might happen.',
    'To use something that belongs to someone else and give it back later.',
    'Costing a lot of money.',
    'Happening quickly and without warning.',
    'To make something better than before.',
    'Telling the truth and not hiding things.',
    'To make someone remember something.',
    'Making very little noise.',
  ];
}
