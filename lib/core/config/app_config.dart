/// App-wide constants. Values that may change per build can be overridden
/// with `--dart-define`, e.g. `flutter run --dart-define=GEMINI_MODEL=...`.
class AppConfig {
  const AppConfig._();

  static const appName = 'Learno';

  /// The built-in Google AI key, injected at build time so it never lives in
  /// source control:
  ///   flutter run --dart-define-from-file=config/secrets.json
  /// (`config/secrets.json` is git-ignored; see `config/secrets.example.json`).
  /// Empty when not provided — the app then asks for a key in Settings, and a
  /// key typed in Settings always wins over this one.
  static const geminiApiKey = String.fromEnvironment('GEMINI_API_KEY');

  /// The model used on first launch. Learners can change it from the model
  /// menu at any time.
  static const defaultModel = String.fromEnvironment(
    'GEMINI_MODEL',
    defaultValue: 'gemini-3.6-flash',
  );

  static const geminiBaseUrl =
      'https://generativelanguage.googleapis.com/v1beta';

  /// The learner's first language, used for the short translation hint.
  static const nativeLanguage = 'Arabic';

  /// Longest word or phrase the learner can look up.
  static const maxLookupLength = 60;
}
