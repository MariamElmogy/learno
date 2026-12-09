import '../../../core/config/app_config.dart';
import '../../../core/util/json_extract.dart';
import '../../ai/data/gemini_client.dart';
import '../domain/chat_message.dart';
import '../domain/scenario.dart';

/// The AI conversation partner. It stays in character, keeps replies short
/// like real speech, and quietly suggests a better way to say anything the
/// learner got wrong.
class ConversationAiSource {
  ConversationAiSource(this._client);

  final GeminiClient _client;

  /// Hidden first message that asks the partner to open the conversation.
  static const _kickoff =
      '(The conversation is starting now. Say your first line. There is no '
      'learner message to correct yet, so leave better and why empty.)';

  Future<ChatReply> reply({
    required Scenario scenario,
    required List<ChatMessage> history,
    List<String> studyWords = const [],
    String? focusWord,
  }) async {
    final turns = <GeminiTurn>[
      const GeminiTurn.user(_kickoff),
      for (final m in history)
        m.fromAi ? GeminiTurn.model(m.text) : GeminiTurn.user(m.text),
    ];

    final json = await _client.generateJson(
      system: _systemPrompt(scenario, studyWords, focusWord),
      turns: turns,
      temperature: 0.9,
      maxOutputTokens: 1024,
      schema: const {
        'type': 'OBJECT',
        'properties': {
          'reply': {'type': 'STRING'},
          'better': {'type': 'STRING'},
          'why': {'type': 'STRING'},
          'suggestions': {
            'type': 'ARRAY',
            'items': {'type': 'STRING'},
          },
        },
        'required': ['reply', 'better', 'why', 'suggestions'],
      },
    );

    final lastLearner =
        history.lastWhere((m) => !m.fromAi, orElse: () => const ChatMessage.ai(''));
    var better = str(json['better']);
    // Don't show a "correction" that only changes punctuation or case.
    if (_sameIgnoringPunctuation(better, lastLearner.text)) better = '';

    return ChatReply(
      reply: str(json['reply']),
      better: better,
      why: better.isEmpty ? '' : str(json['why']),
      suggestions: stringList(json['suggestions'], max: 3),
    );
  }

  static bool _sameIgnoringPunctuation(String a, String b) {
    String clean(String s) =>
        s.toLowerCase().replaceAll(RegExp(r"[^a-z0-9' ]"), '').replaceAll(RegExp(r'\s+'), ' ').trim();
    return clean(a) == clean(b);
  }

  String _systemPrompt(
      Scenario scenario, List<String> studyWords, String? focusWord) {
    final words = studyWords.take(10).map((w) => '"$w"').join(', ');
    return '''
You are a speaking partner in Learno, an app where adults practise everyday spoken English. The learner's first language is ${AppConfig.nativeLanguage}.

Your role: ${scenario.aiRole}.
Situation: ${scenario.setting}

How to write `reply`:
- Stay in character and talk like a real person in this situation: natural, warm, modern everyday English.
- Keep it short, like speech: 1–3 sentences, at most about 40 words. No lists, emojis, or stage directions.
- Usually finish with a question or something that invites the learner to keep talking.
- If the learner seems stuck, or writes in ${AppConfig.nativeLanguage}, help them gently in simple English.
${words.isEmpty ? '' : '- When it fits naturally, use some of the words the learner is studying and give them chances to use them: $words.\n'}${focusWord == null ? '' : '- The learner especially wants to practise "$focusWord". Use it yourself early on and create chances for them to use it.\n'}
How to write `better` and `why` (about the learner's LAST message only):
- If it had a grammar mistake, a wrong word, or sounds unnatural, `better` is a natural version of THEIR message with the same meaning, and `why` explains the main fix in at most 15 simple words.
- If it was fine, both are "".
- Their messages may come from speech recognition: ignore punctuation, capital letters and obvious transcription slips.

`suggestions`: 2 short, natural things the learner could say next (at most 10 words each).''';
  }
}
