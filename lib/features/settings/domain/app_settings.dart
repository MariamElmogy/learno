import 'package:equatable/equatable.dart';

import 'accent.dart';

class AppSettings extends Equatable {
  const AppSettings({
    this.accent = Accent.uk,
    this.speechRate = 0.5,
    this.showTranslation = true,
    this.quizSize = 8,
    this.reminderOn = false,
    this.reminderHour = 20,
    this.reminderMinute = 0,
    this.autoSpeak = true,
    this.naturalVoice = true,
  });

  final Accent accent;

  /// flutter_tts rate: 0.5 is natural speed on both iOS and Android.
  final double speechRate;

  /// Show the short Arabic translation next to meanings.
  final bool showTranslation;

  /// Words per daily quiz.
  final int quizSize;

  final bool reminderOn;
  final int reminderHour;
  final int reminderMinute;

  /// Read the conversation partner's replies aloud automatically.
  final bool autoSpeak;

  /// Speak with Google's human-sounding AI voice (falls back to the phone's
  /// voice when it's offline or out of free requests).
  final bool naturalVoice;

  static const quizSizes = [5, 8, 12];

  AppSettings copyWith({
    Accent? accent,
    double? speechRate,
    bool? showTranslation,
    int? quizSize,
    bool? reminderOn,
    int? reminderHour,
    int? reminderMinute,
    bool? autoSpeak,
    bool? naturalVoice,
  }) =>
      AppSettings(
        accent: accent ?? this.accent,
        speechRate: speechRate ?? this.speechRate,
        showTranslation: showTranslation ?? this.showTranslation,
        quizSize: quizSize ?? this.quizSize,
        reminderOn: reminderOn ?? this.reminderOn,
        reminderHour: reminderHour ?? this.reminderHour,
        reminderMinute: reminderMinute ?? this.reminderMinute,
        autoSpeak: autoSpeak ?? this.autoSpeak,
        naturalVoice: naturalVoice ?? this.naturalVoice,
      );

  Map<String, dynamic> toJson() => {
        'accent': accent.name,
        'speechRate': speechRate,
        'showTranslation': showTranslation,
        'quizSize': quizSize,
        'reminderOn': reminderOn,
        'reminderHour': reminderHour,
        'reminderMinute': reminderMinute,
        'autoSpeak': autoSpeak,
        'naturalVoice': naturalVoice,
      };

  factory AppSettings.fromJson(Map json) {
    const d = AppSettings();
    return AppSettings(
      accent: Accent.fromName(json['accent'], orElse: d.accent),
      speechRate: (json['speechRate'] as num?)?.toDouble() ?? d.speechRate,
      showTranslation: json['showTranslation'] as bool? ?? d.showTranslation,
      quizSize: (json['quizSize'] as num?)?.toInt() ?? d.quizSize,
      reminderOn: json['reminderOn'] as bool? ?? d.reminderOn,
      reminderHour: (json['reminderHour'] as num?)?.toInt() ?? d.reminderHour,
      reminderMinute:
          (json['reminderMinute'] as num?)?.toInt() ?? d.reminderMinute,
      autoSpeak: json['autoSpeak'] as bool? ?? d.autoSpeak,
      naturalVoice: json['naturalVoice'] as bool? ?? d.naturalVoice,
    );
  }

  @override
  List<Object?> get props => [
        accent,
        speechRate,
        showTranslation,
        quizSize,
        reminderOn,
        reminderHour,
        reminderMinute,
        autoSpeak,
        naturalVoice,
      ];
}
