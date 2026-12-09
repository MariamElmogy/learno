import 'package:hive/hive.dart';

import '../../../core/config/app_config.dart';
import '../domain/ai_model.dart';
import 'model_catalog.dart';

/// Saves the learner's AI choices: active model, auto-switch, their own API
/// key, extra models, and which models are resting after hitting a limit.
class AiSettingsStore {
  AiSettingsStore(this._box);

  static const boxName = 'ai_settings';

  final Box _box;

  static const _kActive = 'activeModel';
  static const _kAutoSwitch = 'autoSwitch';
  static const _kCustomKey = 'customKey';
  static const _kCustomModels = 'customModels';
  static const _kCooldowns = 'cooldowns';

  // --- Active model ----------------------------------------------------------

  String get activeModel {
    final saved = _box.get(_kActive);
    return saved is String && saved.isNotEmpty ? saved : AppConfig.defaultModel;
  }

  Future<void> setActiveModel(String id) => _box.put(_kActive, id);

  // --- Auto-switch -----------------------------------------------------------

  /// When on, a model that hits its limit is replaced by the next one
  /// automatically. On by default.
  bool get autoSwitch => _box.get(_kAutoSwitch, defaultValue: true) as bool;

  Future<void> setAutoSwitch(bool value) => _box.put(_kAutoSwitch, value);

  // --- API key ---------------------------------------------------------------

  /// A key the learner typed in Settings ('' when using the built-in key).
  String get customKey => (_box.get(_kCustomKey) as String?)?.trim() ?? '';

  Future<void> setCustomKey(String key) => _box.put(_kCustomKey, key.trim());

  // --- Models ----------------------------------------------------------------

  List<AiModel> get customModels {
    final raw = _box.get(_kCustomModels);
    if (raw is! List) return const [];
    return raw.whereType<Map>().map(AiModel.fromJson).toList();
  }

  /// Built-in models followed by any the learner added.
  List<AiModel> get models {
    final builtInIds = ModelCatalog.builtIn.map((m) => m.id).toSet();
    return [
      ...ModelCatalog.builtIn,
      ...customModels.where((m) => !builtInIds.contains(m.id)),
    ];
  }

  AiModel modelById(String id) => models.firstWhere(
        (m) => m.id == id,
        orElse: () => AiModel(id: id, name: ModelCatalog.prettyName(id)),
      );

  Future<void> addCustomModel(AiModel model) async {
    if (models.any((m) => m.id == model.id)) return;
    await _box.put(_kCustomModels, [
      ...customModels.map((m) => m.toJson()),
      model.toJson(),
    ]);
  }

  Future<void> removeCustomModel(String id) async {
    await _box.put(_kCustomModels, [
      for (final m in customModels)
        if (m.id != id) m.toJson(),
    ]);
    if (activeModel == id) await setActiveModel(AppConfig.defaultModel);
  }

  // --- Cooldowns -------------------------------------------------------------

  Map<String, ModelCooldown> _allCooldowns() {
    final raw = _box.get(_kCooldowns);
    if (raw is! Map) return {};
    final out = <String, ModelCooldown>{};
    raw.forEach((id, value) {
      final c = ModelCooldown.fromJson(value);
      if (c != null) out['$id'] = c;
    });
    return out;
  }

  /// Models still resting at [now].
  Map<String, ModelCooldown> activeCooldowns(DateTime now) =>
      Map.fromEntries(_allCooldowns().entries.where((e) => e.value.isActive(now)));

  ModelCooldown? cooldownFor(String id, DateTime now) {
    final c = _allCooldowns()[id];
    return c != null && c.isActive(now) ? c : null;
  }

  Future<void> setCooldown(String id, ModelCooldown cooldown) async {
    final all = _allCooldowns()..[id] = cooldown;
    await _box.put(_kCooldowns, {
      for (final e in all.entries) e.key: e.value.toJson(),
    });
  }

  Future<void> clearCooldown(String id) async {
    final all = _allCooldowns()..remove(id);
    await _box.put(_kCooldowns, {
      for (final e in all.entries) e.key: e.value.toJson(),
    });
  }

  /// A new key has its own limits, so old cooldowns no longer apply.
  Future<void> clearAllCooldowns() => _box.delete(_kCooldowns);
}
