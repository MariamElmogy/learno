import 'package:equatable/equatable.dart';

import '../../../core/util/json_extract.dart';

/// A real-life example sentence, e.g. "I'm exhausted after that shift."
/// with the situation it belongs to, e.g. "After work".
class WordExample extends Equatable {
  const WordExample({required this.sentence, this.situation = ''});

  final String sentence;
  final String situation;

  Map<String, dynamic> toJson() => {'sentence': sentence, 'situation': situation};

  factory WordExample.fromJson(Map json) => WordExample(
        sentence: str(json['sentence']),
        situation: str(json['situation']),
      );

  @override
  List<Object?> get props => [sentence, situation];
}

/// What the AI says about a word or phrase the learner typed.
class WordInfo extends Equatable {
  const WordInfo({
    required this.text,
    required this.meaning,
    this.partOfSpeech = '',
    this.phonetic = '',
    this.translation = '',
    this.examples = const [],
    this.usageTip = '',
    this.synonyms = const [],
    this.level = '',
  });

  /// The word as it should be written (spelling fixed if needed).
  final String text;
  final String partOfSpeech;
  final String phonetic;

  /// Meaning in simple English.
  final String meaning;

  /// Short translation into the learner's language.
  final String translation;
  final List<WordExample> examples;

  /// When and how people really use it, plus a common mistake to avoid.
  final String usageTip;
  final List<String> synonyms;

  /// CEFR level, e.g. B1.
  final String level;

  Map<String, dynamic> toJson() => {
        'text': text,
        'partOfSpeech': partOfSpeech,
        'phonetic': phonetic,
        'meaning': meaning,
        'translation': translation,
        'examples': examples.map((e) => e.toJson()).toList(),
        'usageTip': usageTip,
        'synonyms': synonyms,
        'level': level,
      };

  factory WordInfo.fromJson(Map json) => WordInfo(
        text: str(json['text']),
        partOfSpeech: str(json['partOfSpeech']),
        phonetic: str(json['phonetic']),
        meaning: str(json['meaning']),
        translation: str(json['translation']),
        examples: (json['examples'] is List)
            ? (json['examples'] as List)
                .whereType<Map>()
                .map(WordExample.fromJson)
                .where((e) => e.sentence.isNotEmpty)
                .toList()
            : const [],
        usageTip: str(json['usageTip']),
        synonyms: stringList(json['synonyms']),
        level: str(json['level']),
      );

  @override
  List<Object?> get props => [
        text,
        partOfSpeech,
        phonetic,
        meaning,
        translation,
        examples,
        usageTip,
        synonyms,
        level,
      ];
}

/// Spaced-repetition progress for one saved word.
class ReviewState extends Equatable {
  const ReviewState({
    required this.dueAt,
    this.repetition = 0,
    this.intervalDays = 0,
    this.ease = 2.5,
    this.lastReviewedAt,
    this.timesCorrect = 0,
    this.timesWrong = 0,
  });

  /// New words are due straight away so they appear in today's quiz.
  factory ReviewState.fresh(DateTime now) => ReviewState(dueAt: now);

  final DateTime dueAt;

  /// Correct answers in a row.
  final int repetition;
  final int intervalDays;

  /// How easy the word is for this learner (1.3 = hard, 3.0 = easy).
  final double ease;
  final DateTime? lastReviewedAt;
  final int timesCorrect;
  final int timesWrong;

  /// Remembered for three weeks or more.
  bool get mastered => intervalDays >= 21;

  bool isDue(DateTime now) => !dueAt.isAfter(now);

  Map<String, dynamic> toJson() => {
        'dueAt': dueAt.toIso8601String(),
        'repetition': repetition,
        'intervalDays': intervalDays,
        'ease': ease,
        'lastReviewedAt': lastReviewedAt?.toIso8601String(),
        'timesCorrect': timesCorrect,
        'timesWrong': timesWrong,
      };

  factory ReviewState.fromJson(Map json, DateTime fallbackDue) => ReviewState(
        dueAt: DateTime.tryParse('${json['dueAt']}') ?? fallbackDue,
        repetition: (json['repetition'] as num?)?.toInt() ?? 0,
        intervalDays: (json['intervalDays'] as num?)?.toInt() ?? 0,
        ease: (json['ease'] as num?)?.toDouble() ?? 2.5,
        lastReviewedAt: DateTime.tryParse('${json['lastReviewedAt']}'),
        timesCorrect: (json['timesCorrect'] as num?)?.toInt() ?? 0,
        timesWrong: (json['timesWrong'] as num?)?.toInt() ?? 0,
      );

  @override
  List<Object?> get props => [
        dueAt,
        repetition,
        intervalDays,
        ease,
        lastReviewedAt,
        timesCorrect,
        timesWrong,
      ];
}

/// A word or phrase in the learner's collection.
class Word extends Equatable {
  const Word({
    required this.id,
    required this.info,
    required this.addedAt,
    required this.review,
  });

  final String id;
  final WordInfo info;
  final DateTime addedAt;
  final ReviewState review;

  String get text => info.text;

  Word copyWith({WordInfo? info, ReviewState? review}) => Word(
        id: id,
        info: info ?? this.info,
        addedAt: addedAt,
        review: review ?? this.review,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'info': info.toJson(),
        'addedAt': addedAt.toIso8601String(),
        'review': review.toJson(),
      };

  factory Word.fromJson(Map json) {
    final addedAt = DateTime.tryParse('${json['addedAt']}') ?? DateTime.now();
    return Word(
      id: str(json['id']),
      info: WordInfo.fromJson((json['info'] as Map?) ?? const {}),
      addedAt: addedAt,
      review: ReviewState.fromJson((json['review'] as Map?) ?? const {}, addedAt),
    );
  }

  @override
  List<Object?> get props => [id, info, addedAt, review];
}

/// Result of looking up what the learner typed.
sealed class LookupResult {
  const LookupResult();
}

class LookupFound extends LookupResult {
  const LookupFound(this.info, {this.correctedFrom});

  final WordInfo info;

  /// What the learner typed, when the AI fixed the spelling.
  final String? correctedFrom;
}

class LookupNotFound extends LookupResult {
  const LookupNotFound(this.query, this.suggestions);

  final String query;
  final List<String> suggestions;
}
