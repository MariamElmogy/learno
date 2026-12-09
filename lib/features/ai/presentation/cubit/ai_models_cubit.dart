import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../data/ai_settings_store.dart';
import '../../data/gemini_client.dart';
import '../../domain/ai_model.dart';

class AiModelsState extends Equatable {
  const AiModelsState({
    required this.models,
    required this.activeId,
    required this.autoSwitch,
    required this.cooldowns,
    required this.usingCustomKey,
    required this.hasKey,
    required this.now,
    this.testing = const {},
    this.checks = const {},
    this.googleModels,
    this.loadingGoogleModels = false,
    this.googleModelsError,
  });

  final List<AiModel> models;
  final String activeId;
  final bool autoSwitch;
  final Map<String, ModelCooldown> cooldowns;
  final bool usingCustomKey;
  final bool hasKey;

  /// When [cooldowns] were read, for status labels.
  final DateTime now;

  /// Models with a "Test" request in flight.
  final Set<String> testing;
  final Map<String, ModelCheck> checks;

  /// Google's full list, once loaded from "Add more models".
  final List<AiModel>? googleModels;
  final bool loadingGoogleModels;
  final String? googleModelsError;

  AiModel get active => models.firstWhere(
        (m) => m.id == activeId,
        orElse: () => AiModel(id: activeId, name: activeId),
      );

  ModelCooldown? cooldownFor(String id) => cooldowns[id];

  AiModelsState copyWith({
    Set<String>? testing,
    Map<String, ModelCheck>? checks,
    List<AiModel>? googleModels,
    bool? loadingGoogleModels,
    String? googleModelsError,
    bool clearGoogleError = false,
  }) =>
      AiModelsState(
        models: models,
        activeId: activeId,
        autoSwitch: autoSwitch,
        cooldowns: cooldowns,
        usingCustomKey: usingCustomKey,
        hasKey: hasKey,
        now: now,
        testing: testing ?? this.testing,
        checks: checks ?? this.checks,
        googleModels: googleModels ?? this.googleModels,
        loadingGoogleModels: loadingGoogleModels ?? this.loadingGoogleModels,
        googleModelsError:
            clearGoogleError ? null : (googleModelsError ?? this.googleModelsError),
      );

  @override
  List<Object?> get props => [
        models,
        activeId,
        autoSwitch,
        cooldowns,
        usingCustomKey,
        hasKey,
        now,
        testing,
        checks,
        googleModels,
        loadingGoogleModels,
        googleModelsError,
      ];
}

/// App-wide state for the model menu and Settings → AI models.
class AiModelsCubit extends Cubit<AiModelsState> {
  AiModelsCubit({
    required AiSettingsStore store,
    required GeminiClient client,
    DateTime Function()? clock,
  })  : _store = store,
        _client = client,
        _now = clock ?? DateTime.now,
        super(_read(store, client, (clock ?? DateTime.now)())) {
    _sub = _client.changes.listen((_) => refresh());
  }

  final AiSettingsStore _store;
  final GeminiClient _client;
  final DateTime Function() _now;
  late final StreamSubscription<void> _sub;

  static AiModelsState _read(
    AiSettingsStore store,
    GeminiClient client,
    DateTime now, {
    AiModelsState? previous,
  }) =>
      AiModelsState(
        models: store.models,
        activeId: store.activeModel,
        autoSwitch: store.autoSwitch,
        cooldowns: store.activeCooldowns(now),
        usingCustomKey: store.customKey.isNotEmpty,
        hasKey: client.hasKey,
        now: now,
        testing: previous?.testing ?? const {},
        checks: previous?.checks ?? const {},
        googleModels: previous?.googleModels,
        loadingGoogleModels: previous?.loadingGoogleModels ?? false,
        googleModelsError: previous?.googleModelsError,
      );

  void refresh() {
    if (isClosed) return;
    emit(_read(_store, _client, _now(), previous: state));
  }

  /// Picked from the menu. Choosing a model by hand also clears its rest
  /// period, so the learner can retry it straight away.
  Future<void> select(String id) async {
    await _store.setActiveModel(id);
    await _store.clearCooldown(id);
    refresh();
  }

  Future<void> setAutoSwitch(bool value) async {
    await _store.setAutoSwitch(value);
    refresh();
  }

  Future<ModelCheck> test(String id) async {
    emit(state.copyWith(testing: {...state.testing, id}));
    final check = await _client.testModel(id);
    if (isClosed) return check;
    refresh();
    emit(state.copyWith(
      testing: {...state.testing}..remove(id),
      checks: {...state.checks, id: check},
    ));
    return check;
  }

  /// Saves the learner's own key ('' goes back to the built-in one). Old
  /// limits belonged to the old key, so they are cleared.
  Future<void> setCustomKey(String key) async {
    await _store.setCustomKey(key);
    await _store.clearAllCooldowns();
    emit(_read(_store, _client, _now(), previous: state)
        .copyWith(checks: const {}));
  }

  Future<void> loadGoogleModels() async {
    emit(state.copyWith(loadingGoogleModels: true, clearGoogleError: true));
    try {
      final models = await _client.fetchAvailableModels();
      emit(state.copyWith(googleModels: models, loadingGoogleModels: false));
    } on AiException catch (e) {
      emit(state.copyWith(
          loadingGoogleModels: false, googleModelsError: e.message));
    }
  }

  Future<void> addModel(AiModel model) async {
    await _store.addCustomModel(model);
    refresh();
  }

  Future<void> removeModel(String id) async {
    await _store.removeCustomModel(id);
    refresh();
  }

  @override
  Future<void> close() {
    _sub.cancel();
    return super.close();
  }
}
