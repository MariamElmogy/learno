import 'package:hive/hive.dart';

import '../domain/accent.dart';
import '../domain/app_settings.dart';

class SettingsStore {
  SettingsStore(this._box);

  static const boxName = 'settings';
  static const _key = 'app';

  final Box _box;

  AppSettings read() {
    final raw = _box.get(_key);
    if (raw is! Map) return const AppSettings();
    final settings = AppSettings.fromJson(raw);
    // Learno 1.0 used American English by default. Settings saved by it move
    // to British once (the natural voice's accent); choosing US again sticks.
    if (!raw.containsKey('naturalVoice')) {
      return settings.copyWith(accent: Accent.uk);
    }
    return settings;
  }

  Future<void> write(AppSettings settings) =>
      _box.put(_key, settings.toJson());
}
