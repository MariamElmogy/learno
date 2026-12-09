import 'package:equatable/equatable.dart';

/// A problem the UI can show to the learner.
abstract class Failure extends Equatable {
  const Failure(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}

/// The AI could not answer (limit reached, offline, bad key, ...).
class AiFailure extends Failure {
  const AiFailure(super.message, {this.canSwitchModel = false});

  /// True when picking another model from the menu might fix it.
  final bool canSwitchModel;

  @override
  List<Object?> get props => [message, canSwitchModel];
}

/// Reading or writing local data failed.
class StorageFailure extends Failure {
  const StorageFailure(super.message);
}
