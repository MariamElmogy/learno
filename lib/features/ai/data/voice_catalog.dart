import '../../settings/domain/accent.dart';

/// A Gemini speech model that reads text aloud in a human-sounding voice.
class VoiceModel {
  const VoiceModel(this.id, {required this.voiceLibrary});

  final String id;

  /// Accepts voices from Google's voice library, which includes native
  /// British speakers. Older models only have the general voices, so the
  /// accent has to be asked for in words.
  final bool voiceLibrary;
}

/// The speech models Learno uses, best first.
///
/// On the free tier each model allows only about 10 new clips a day, so when
/// one runs out the next takes over. Every clip is saved on the phone, so a
/// word or sentence costs a request only the first time it's played.
class VoiceCatalog {
  const VoiceCatalog._();

  static const models = [
    VoiceModel('gemini-3.8-flash-tts', voiceLibrary: true),
    VoiceModel('gemini-3.8-flash-lite-tts', voiceLibrary: true),
    VoiceModel('gemini-3.1-flash-tts-preview', voiceLibrary: false),
    VoiceModel('gemini-2.5-flash-preview-tts', voiceLibrary: false),
  ];

  /// A native Southern British speaker from Google's voice library.
  static const britishVoice = 'en-gb-training-2';

  /// General voice for American English, and for British English on models
  /// without the voice library.
  static const generalVoice = 'Kore';

  /// Identifies the voice in cached clips, so changing accent or voice never
  /// replays an old clip.
  static String voiceTag(Accent accent) =>
      accent == Accent.uk ? 'gemini-$britishVoice' : 'gemini-$generalVoice-us';

  /// The `generateContent` body that reads [text] aloud with [model].
  static Map<String, dynamic> requestBody(
      VoiceModel model, String text, Accent accent) {
    final british = accent == Accent.uk;
    final library = british && model.voiceLibrary;
    // Older models speak American English unless told otherwise; they treat
    // a "Say …:" lead-in as direction rather than reading it out.
    final spoken = british && !library ? 'Say in a natural British accent: $text' : text;
    return {
      'contents': [
        {
          'role': 'user',
          'parts': [
            {'text': spoken}
          ],
        }
      ],
      'generationConfig': {
        'responseModalities': ['AUDIO'],
        'speechConfig': {
          if (!library) 'languageCode': accent.locale,
          'voiceConfig': library
              ? {'voice': britishVoice}
              : {
                  'prebuiltVoiceConfig': {'voiceName': generalVoice}
                },
        },
      },
    };
  }
}
