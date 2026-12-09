import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/services/notification_service.dart';
import '../data/settings_store.dart';
import '../domain/accent.dart';
import '../domain/app_settings.dart';

class SettingsCubit extends Cubit<AppSettings> {
  SettingsCubit(this._store, this._notifications) : super(_store.read());

  final SettingsStore _store;
  final NotificationService _notifications;

  Future<void> _save(AppSettings next) async {
    emit(next);
    await _store.write(next);
  }

  Future<void> setAccent(Accent accent) => _save(state.copyWith(accent: accent));

  Future<void> setSpeechRate(double rate) =>
      _save(state.copyWith(speechRate: rate));

  Future<void> setShowTranslation(bool value) =>
      _save(state.copyWith(showTranslation: value));

  Future<void> setQuizSize(int size) => _save(state.copyWith(quizSize: size));

  Future<void> setAutoSpeak(bool value) =>
      _save(state.copyWith(autoSpeak: value));

  Future<void> setNaturalVoice(bool value) =>
      _save(state.copyWith(naturalVoice: value));

  /// Turns the daily reminder on (asking for permission) or off. Returns
  /// false when the learner denied notification permission.
  Future<bool> setReminder(bool on) async {
    if (!on) {
      await _notifications.cancelDaily();
      await _save(state.copyWith(reminderOn: false));
      return true;
    }
    final granted = await _notifications.requestPermission();
    if (!granted) return false;
    await _notifications.scheduleDaily(
        hour: state.reminderHour, minute: state.reminderMinute);
    await _save(state.copyWith(reminderOn: true));
    return true;
  }

  Future<void> setReminderTime(int hour, int minute) async {
    await _save(state.copyWith(reminderHour: hour, reminderMinute: minute));
    if (state.reminderOn) {
      await _notifications.scheduleDaily(hour: hour, minute: minute);
    }
  }

  /// Re-schedules on launch so the reminder survives app updates.
  Future<void> restoreReminder() async {
    if (state.reminderOn) {
      await _notifications.scheduleDaily(
          hour: state.reminderHour, minute: state.reminderMinute);
    }
  }
}
