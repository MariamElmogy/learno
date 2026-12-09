import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/word_repository.dart';
import '../../domain/word.dart';

class WordsState extends Equatable {
  const WordsState({required this.words, required this.now});

  final List<Word> words;
  final DateTime now;

  List<Word> get due => words.where((w) => w.review.isDue(now)).toList();
  int get dueCount => due.length;
  int get masteredCount => words.where((w) => w.review.mastered).length;
  int get learningCount => words.length - masteredCount;

  bool contains(String text) {
    final key = WordRepository.normalize(text);
    return words.any((w) => WordRepository.normalize(w.text) == key);
  }

  Word? byText(String text) {
    final key = WordRepository.normalize(text);
    for (final w in words) {
      if (WordRepository.normalize(w.text) == key) return w;
    }
    return null;
  }

  @override
  List<Object?> get props => [words, now];
}

/// The learner's saved words, shared by every tab.
class WordsCubit extends Cubit<WordsState> {
  WordsCubit(this._repo, {DateTime Function()? clock})
      : _now = clock ?? DateTime.now,
        super(WordsState(words: _repo.all(), now: (clock ?? DateTime.now)()));

  final WordRepository _repo;
  final DateTime Function() _now;

  void refresh() {
    if (!isClosed) emit(WordsState(words: _repo.all(), now: _now()));
  }

  Future<Word> add(WordInfo info) async {
    final word = await _repo.add(info);
    refresh();
    return word;
  }

  Future<void> delete(String id) async {
    await _repo.delete(id);
    refresh();
  }

  Future<void> restore(Word word) async {
    await _repo.save(word);
    refresh();
  }

  Future<void> practiseAgain(Word word) async {
    await _repo.resetProgress(word);
    refresh();
  }
}
