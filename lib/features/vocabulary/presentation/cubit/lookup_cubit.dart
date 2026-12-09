import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/error/failures.dart';
import '../../data/word_repository.dart';
import '../../domain/word.dart';

sealed class LookupState extends Equatable {
  const LookupState();

  @override
  List<Object?> get props => [];
}

class LookupIdle extends LookupState {
  const LookupIdle();
}

class LookupLoading extends LookupState {
  const LookupLoading(this.query);

  final String query;

  @override
  List<Object?> get props => [query];
}

class LookupShowing extends LookupState {
  const LookupShowing(this.info, {this.correctedFrom});

  final WordInfo info;
  final String? correctedFrom;

  @override
  List<Object?> get props => [info, correctedFrom];
}

class LookupMissing extends LookupState {
  const LookupMissing(this.query, this.suggestions);

  final String query;
  final List<String> suggestions;

  @override
  List<Object?> get props => [query, suggestions];
}

class LookupError extends LookupState {
  const LookupError(this.query, this.failure);

  final String query;
  final Failure failure;

  @override
  List<Object?> get props => [query, failure];
}

/// Looks up what the learner typed on the Learn tab.
class LookupCubit extends Cubit<LookupState> {
  LookupCubit(this._repo) : super(const LookupIdle());

  final WordRepository _repo;
  int _request = 0;

  Future<void> lookup(String raw) async {
    final query = raw
        .trim()
        .replaceAll(RegExp(r'''^["'“”‘’]+|["'“”‘’.!?]+$'''), '')
        .trim();
    if (query.isEmpty) return;
    if (query.length > AppConfig.maxLookupLength) {
      emit(LookupError(
        query,
        const AiFailure('That\'s a bit long — try a single word or short phrase.'),
      ));
      return;
    }

    final request = ++_request;
    emit(LookupLoading(query));
    final result = await _repo.lookup(query);
    // A newer search started while this one was running.
    if (isClosed || request != _request) return;

    result.fold(
      (failure) => emit(LookupError(query, failure)),
      (r) => emit(switch (r) {
        LookupFound(:final info, :final correctedFrom) =>
          LookupShowing(info, correctedFrom: correctedFrom),
        LookupNotFound(:final query, :final suggestions) =>
          LookupMissing(query, suggestions),
      }),
    );
  }

  void clear() {
    _request++;
    emit(const LookupIdle());
  }
}
