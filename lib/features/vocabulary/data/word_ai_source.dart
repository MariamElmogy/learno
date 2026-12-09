import '../../../core/config/app_config.dart';
import '../../../core/util/json_extract.dart';
import '../../ai/data/gemini_client.dart';
import '../domain/word.dart';

/// Explains a word with Gemini: simple meaning, real-life examples, a usage
/// tip and a short translation.
class WordAiSource {
  WordAiSource(this._client);

  final GeminiClient _client;

  static const _system =
      'You are Learno, a warm, practical English teacher for adult learners '
      'whose first language is ${AppConfig.nativeLanguage}. You explain words '
      'the way people really use them today, in everyday life.';

  static const _schema = {
    'type': 'OBJECT',
    'properties': {
      'isEnglish': {'type': 'BOOLEAN'},
      'text': {'type': 'STRING'},
      'suggestions': {
        'type': 'ARRAY',
        'items': {'type': 'STRING'},
      },
      'partOfSpeech': {'type': 'STRING'},
      'phonetic': {'type': 'STRING'},
      'meaning': {'type': 'STRING'},
      'translation': {'type': 'STRING'},
      'examples': {
        'type': 'ARRAY',
        'items': {
          'type': 'OBJECT',
          'properties': {
            'situation': {'type': 'STRING'},
            'sentence': {'type': 'STRING'},
          },
          'required': ['situation', 'sentence'],
        },
      },
      'usageTip': {'type': 'STRING'},
      'synonyms': {
        'type': 'ARRAY',
        'items': {'type': 'STRING'},
      },
      'level': {'type': 'STRING'},
    },
    'required': ['isEnglish', 'text', 'meaning', 'examples'],
  };

  Future<LookupResult> lookup(String query) async {
    final prompt = '''
The learner typed: "$query"

If it is a real English word, phrase, idiom or phrasal verb (spelling mistakes allowed), set isEnglish=true and fill:
- text: the correctly spelled form (keep the learner's phrase; fix only spelling)
- partOfSpeech: e.g. "adjective", "phrasal verb", "idiom"
- phonetic: IPA, e.g. "/ˈkəʊzi/"
- meaning: its most common meaning today in simple English (B1 words or easier, max 25 words, don't use the word itself)
- translation: 1–4 word ${AppConfig.nativeLanguage} translation
- examples: exactly 3 natural sentences a native speaker would really say, each in a different everyday situation (work, friends, family, shopping, travel, online, etc.). situation is a 2–4 word label like "Texting a friend". Keep each sentence under 18 words.
- usageTip: when people use it (casual or formal?) and one common learner mistake to avoid, max 35 words
- synonyms: up to 4 simpler or common alternatives
- level: CEFR level A1–C2

If it is not English or not a real word/phrase, set isEnglish=false, text to the input, meaning to "", examples to [] and give up to 3 English words the learner probably meant in suggestions.''';

    final json = await _client.generateJson(
      system: _system,
      turns: [GeminiTurn.user(prompt)],
      schema: _schema,
      temperature: 0.4,
    );

    final info = WordInfo.fromJson(json);
    if (json['isEnglish'] == false || info.meaning.isEmpty) {
      return LookupNotFound(query, stringList(json['suggestions'], max: 3));
    }
    final corrected = info.text.isNotEmpty &&
            info.text.toLowerCase() != query.trim().toLowerCase()
        ? query
        : null;
    return LookupFound(
      info.text.isEmpty ? WordInfo.fromJson({...json, 'text': query}) : info,
      correctedFrom: corrected,
    );
  }
}
