import 'package:flutter_bloc/flutter_bloc.dart';

import 'data/progress_repository.dart';

/// Streak + totals, shared by the home card and the quiz tab.
class ProgressCubit extends Cubit<ProgressStats> {
  ProgressCubit(this._repo) : super(_repo.stats());

  final ProgressRepository _repo;

  void refresh() {
    if (!isClosed) emit(_repo.stats());
  }
}
