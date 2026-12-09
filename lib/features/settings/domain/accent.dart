/// The English accent used for listening and speaking.
enum Accent {
  us(locale: 'en-US', speechLocale: 'en_US', label: 'American'),
  uk(locale: 'en-GB', speechLocale: 'en_GB', label: 'British');

  const Accent({
    required this.locale,
    required this.speechLocale,
    required this.label,
  });

  /// BCP-47 tag for text-to-speech, e.g. `en-US`.
  final String locale;

  /// Locale id for speech recognition, e.g. `en_US`.
  final String speechLocale;
  final String label;

  static Accent fromName(Object? name, {Accent orElse = Accent.uk}) =>
      Accent.values.firstWhere((a) => a.name == name, orElse: () => orElse);
}
