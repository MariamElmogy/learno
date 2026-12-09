import 'dart:convert';

import '../../../core/config/app_config.dart';
import '../../../core/util/json_extract.dart';
import '../../../core/util/word_forms.dart';
import '../../ai/data/gemini_client.dart';
import '../../vocabulary/data/word_repository.dart';
import '../../vocabulary/domain/word.dart';
import '../domain/quiz_question.dart';

/// Writes fresh real-life quiz material with Gemini and checks the
/// learner's written or spoken sentences.
class QuizAiSource {
  QuizAiSource(this._client);

  final GeminiClient _client;

  static const _system =
      'You are Learno, a kind and practical English teacher for adults whose '
      'first language is ${AppConfig.nativeLanguage}. Everything you write '
      'sounds like real, modern everyday English.';

  /// One request for the whole quiz (saves free requests), keyed by the
  /// normalized word.
  Future<Map<String, QuizMaterial>> materials(List<Word> words) async {
    if (words.isEmpty) return const {};
    final list = [
      for (final w in words)
        {
          'word': w.text,
          if (w.info.partOfSpeech.isNotEmpty) 'partOfSpeech': w.info.partOfSpeech,
          'meaning': w.info.meaning,
        }
    ];

    final prompt = '''
Create quiz material for each of these words the learner is studying:
${jsonEncode(list)}

For EACH word return an item with:
- word: the word exactly as given
- blankSentence: a NEW, natural sentence from everyday life (work, friends, shopping, travel, home, online…) where the word fits, with the word replaced by "____" (exactly one blank). Max 18 words. The sentence must make the right answer clear.
- answer: the exact form of the word that goes in the blank (e.g. "exhausted", "gave up")
- distractors: 3 real English words or phrases in the same grammatical form as answer, that do NOT fit the blank. Do not use synonyms of the word.
- situation: a short real-life situation addressed to the learner as "you" (max 25 words) that asks them to say or write something using the word in quotes, e.g. "Your friend asks why you look so tired after work. Reply using “exhausted”."
- sampleAnswer: one natural reply to that situation that uses the word
- wrongMeanings: 3 believable but wrong short meanings, written in the same style as the real meaning''';

    final json = await _client.generateJson(
      system: _system,
      turns: [GeminiTurn.user(prompt)],
      temperature: 0.8,
      maxOutputTokens: 4096,
      schema: const {
        'type': 'OBJECT',
        'properties': {
          'items': {
            'type': 'ARRAY',
            'items': {
              'type': 'OBJECT',
              'properties': {
                'word': {'type': 'STRING'},
                'blankSentence': {'type': 'STRING'},
                'answer': {'type': 'STRING'},
                'distractors': {
                  'type': 'ARRAY',
                  'items': {'type': 'STRING'},
                },
                'situation': {'type': 'STRING'},
                'sampleAnswer': {'type': 'STRING'},
                'wrongMeanings': {
                  'type': 'ARRAY',
                  'items': {'type': 'STRING'},
                },
              },
              'required': [
                'word',
                'blankSentence',
                'answer',
                'distractors',
                'situation',
                'sampleAnswer',
                'wrongMeanings',
              ],
            },
          },
        },
        'required': ['items'],
      },
    );

    final out = <String, QuizMaterial>{};
    final items = json['items'];
    if (items is! List) return out;
    for (final raw in items.whereType<Map>()) {
      final m = QuizMaterial(
        word: str(raw['word']),
        blankSentence: str(raw['blankSentence']),
        answer: str(raw['answer']),
        distractors: stringList(raw['distractors'], max: 5),
        situation: str(raw['situation']),
        sampleAnswer: str(raw['sampleAnswer']),
        wrongMeanings: stringList(raw['wrongMeanings'], max: 3),
      );
      if (m.word.isNotEmpty) out[WordRepository.normalize(m.word)] = m;
    }
    return out;
  }

  /// Checks a sentence the learner wrote or said for [question].
  Future<SentenceFeedback> grade(
    QuizQuestion question,
    String answer, {
    required bool spoken,
  }) async {
    final word = question.word;
    final how = spoken
        ? 'said out loud (this is a speech-to-text transcript, so ignore '
            'punctuation, capital letters and small transcription slips)'
        : 'wrote';

    final prompt = '''
Word being practised: "${word.text}"${word.info.partOfSpeech.isEmpty ? '' : ' (${word.info.partOfSpeech})'} — meaning: ${word.info.meaning}
Situation given to the learner: ${question.prompt}
The learner $how:
"""$answer"""

Judge the learner's answer:
- verdict "great": uses "${word.text}" (any correct form) with the right meaning, and the sentence is natural and grammatical.
- verdict "almost": uses the word with the right meaning but has grammar or word-choice mistakes, or sounds a bit unnatural.
- verdict "tryAgain": the word is missing, used with the wrong meaning, or the sentence doesn't make sense.
feedback: 1–2 short, warm sentences in simple English — say what was good, then the most important fix (if any). Don't repeat the whole sentence.
better: a natural version a native speaker would say, keeping the learner's idea and using the word. If the answer was already perfect, return it unchanged.''';

    final json = await _client.generateJson(
      system: _system,
      turns: [GeminiTurn.user(prompt)],
      temperature: 0.3,
      maxOutputTokens: 1024,
      schema: const {
        'type': 'OBJECT',
        'properties': {
          'verdict': {
            'type': 'STRING',
            'enum': ['great', 'almost', 'tryAgain'],
          },
          'feedback': {'type': 'STRING'},
          'better': {'type': 'STRING'},
        },
        'required': ['verdict', 'feedback', 'better'],
      },
    );

    final verdict = switch (str(json['verdict']).toLowerCase()) {
      'great' => Verdict.great,
      'almost' => Verdict.almost,
      _ => Verdict.tryAgain,
    };
    return SentenceFeedback(
      verdict: verdict,
      feedback: str(json['feedback']),
      better: str(json['better']),
    );
  }

  /// Without AI we can only check that the word was used.
  static SentenceFeedback offlineGrade(QuizQuestion question, String answer) {
    final word = question.word.text;
    final usedWord = WordForms.contains(answer, word);
    final longEnough = answer.trim().split(RegExp(r'\s+')).length >= 3;
    if (usedWord && longEnough) {
      return SentenceFeedback(
        verdict: Verdict.almost,
        feedback: 'You used “$word” — nice! The AI is unavailable, so grammar '
            'wasn\'t checked this time.',
        better: question.sampleAnswer,
        offline: true,
      );
    }
    return SentenceFeedback(
      verdict: Verdict.tryAgain,
      feedback: usedWord
          ? 'Try a full sentence with “$word”.'
          : 'Try to include “$word” in your sentence.',
      better: question.sampleAnswer,
      offline: true,
    );
  }
}
