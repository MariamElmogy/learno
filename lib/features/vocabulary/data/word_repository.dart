import 'package:dartz/dartz.dart';
import 'package:hive/hive.dart';
import 'package:uuid/uuid.dart';

import '../../../core/error/exceptions.dart';
import '../../../core/error/failures.dart';
import '../domain/srs.dart';
import '../domain/word.dart';
import 'word_ai_source.dart';

/// The learner's saved words (Hive, plain JSON maps) plus AI lookups.
///
/// Lookups are cached on the device, so looking a word up again — or
/// opening a saved one — never spends another AI request.
class WordRepository {
  WordRepository({
    required this._words,
    required Box lookupCache,
    required this._ai,
    DateTime Function()? clock,
    Uuid? uuid,
  })  : _cache = lookupCache,
        _now = clock ?? DateTime.now,
        _uuid = uuid ?? const Uuid();

  static const wordsBox = 'words';
  static const lookupCacheBox = 'lookup_cache';

  final Box _words;
  final Box _cache;
  final WordAiSource _ai;
  final DateTime Function() _now;
  final Uuid _uuid;

  /// Bump when the lookup prompt changes, so old cached answers are refreshed.
  static const _cacheVersion = 1;

  static String normalize(String text) =>
      text.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  // --- Saved words -----------------------------------------------------------

  /// All saved words, newest first.
  List<Word> all() {
    final list = <Word>[];
    for (final raw in _words.values) {
      if (raw is! Map) continue;
      try {
        final w = Word.fromJson(raw);
        if (w.id.isNotEmpty && w.text.isNotEmpty) list.add(w);
      } catch (_) {
        // Skip a corrupt entry rather than lose the whole list.
      }
    }
    list.sort((a, b) => b.addedAt.compareTo(a.addedAt));
    return list;
  }

  Word? byText(String text) {
    final key = normalize(text);
    for (final w in all()) {
      if (normalize(w.text) == key) return w;
    }
    return null;
  }

  /// Words due for review at [now], most overdue first.
  List<Word> due(DateTime now) =>
      all().where((w) => w.review.isDue(now)).toList()
        ..sort((a, b) => a.review.dueAt.compareTo(b.review.dueAt));

  /// Saves [info] as a new word (or returns the existing one).
  Future<Word> add(WordInfo info) async {
    final existing = byText(info.text);
    if (existing != null) return existing;
    final now = _now();
    final word = Word(
      id: _uuid.v4(),
      info: info,
      addedAt: now,
      review: ReviewState.fresh(now),
    );
    await _words.put(word.id, word.toJson());
    return word;
  }

  Future<void> save(Word word) => _words.put(word.id, word.toJson());

  Future<void> delete(String id) => _words.delete(id);

  /// Records a quiz answer and reschedules the word.
  Future<Word> recordReview(Word word, ReviewGrade grade) async {
    final current = _wordById(word.id) ?? word;
    final updated =
        current.copyWith(review: Srs.review(current.review, grade, _now()));
    await save(updated);
    return updated;
  }

  /// Moves a word back to "due today" so it's practised again.
  Future<Word> resetProgress(Word word) async {
    final updated = word.copyWith(review: ReviewState.fresh(_now()));
    await save(updated);
    return updated;
  }

  Word? _wordById(String id) {
    final raw = _words.get(id);
    return raw is Map ? Word.fromJson(raw) : null;
  }

  // --- Lookup ----------------------------------------------------------------

  Future<Either<Failure, LookupResult>> lookup(String query) async {
    final q = query.trim();
    final saved = byText(q);
    if (saved != null) return Right(LookupFound(saved.info));

    final cached = _cached(q);
    if (cached != null) return Right(LookupFound(cached));

    try {
      final result = await _ai.lookup(q);
      if (result is LookupFound) await _remember(q, result.info);
      return Right(result);
    } on AiException catch (e) {
      return Left(AiFailure(
        e.message,
        canSwitchModel: e.isModelSpecific || e.kind == AiErrorKind.other,
      ));
    } catch (_) {
      return const Left(
          AiFailure('Something went wrong. Please try again.'));
    }
  }

  WordInfo? _cached(String query) {
    try {
      final raw = _cache.get(normalize(query));
      if (raw is! Map || raw['v'] != _cacheVersion) return null;
      final info = WordInfo.fromJson((raw['info'] as Map?) ?? const {});
      return info.meaning.isEmpty ? null : info;
    } catch (_) {
      return null;
    }
  }

  Future<void> _remember(String query, WordInfo info) async {
    try {
      final entry = {'v': _cacheVersion, 'info': info.toJson()};
      await _cache.put(normalize(query), entry);
      await _cache.put(normalize(info.text), entry);
    } catch (_) {
      // Caching only saves requests; never fail a lookup because of it.
    }
  }
}
