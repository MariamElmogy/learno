import '../domain/ai_model.dart';

/// Models shown in the menu out of the box, in fallback order: when
/// auto-switch is on and a model hits its limit, Learno tries the next one.
///
/// Checked against Google's model list in Oct 2026. Every model has its own
/// free daily limit, so having several to fall back on keeps the app working
/// all day on the free tier. More can be added from Settings → AI models.
class ModelCatalog {
  const ModelCatalog._();

  static const builtIn = <AiModel>[
    AiModel(
      id: 'gemini-3.6-flash',
      name: 'Gemini 3.6 Flash',
      note: 'Balanced · recommended',
    ),
    AiModel(id: 'gemini-3.5-flash', name: 'Gemini 3.5 Flash', note: 'Balanced'),
    AiModel(
      id: 'gemini-3.5-flash-lite',
      name: 'Gemini 3.5 Flash-Lite',
      note: 'Fastest',
    ),
    AiModel(
      id: 'gemini-3.1-flash-lite',
      name: 'Gemini 3.1 Flash-Lite',
      note: 'Light',
    ),
    AiModel(
      id: 'gemini-flash-lite-latest',
      name: 'Gemini Flash-Lite Latest',
      note: 'Light · always the newest Lite',
    ),
    AiModel(
      id: 'gemini-3.8-flash',
      name: 'Gemini 3.8 Flash',
      note: 'Newest · often busy',
    ),
    AiModel(
      id: 'gemini-3.7-flash',
      name: 'Gemini 3.7 Flash',
      note: 'Newer · can be slow',
    ),
    AiModel(
      id: 'gemini-flash-latest',
      name: 'Gemini Flash Latest',
      note: 'Always the newest Flash · can be slow',
    ),
    AiModel(
      id: 'gemini-3.1-pro-preview',
      name: 'Gemini 3.1 Pro',
      note: 'Smartest · small free limit',
    ),
  ];

  /// Words in model ids that mean "not a text chat model" (speech, images,
  /// music, agents...). Used to filter Google's full model list.
  static const _nonTextHints = [
    'tts',
    'image',
    'banana',
    'lyria',
    'robotics',
    'computer-use',
    'antigravity',
    'deep-research',
    'transcribe',
    'embedding',
    'customtools',
    'aqa',
    'veo',
    'imagen',
    'live',
  ];

  /// True when [id] looks like a model that can write text answers.
  static bool isTextModel(String id) {
    final lower = id.toLowerCase();
    if (!lower.startsWith('gemini') && !lower.startsWith('gemma')) return false;
    return !_nonTextHints.any(lower.contains);
  }

  /// Gemini 3+ models accept `thinkingLevel`; we keep it "low" so answers
  /// come back quickly. Older models and Gemma reject it.
  static bool supportsThinkingLevel(String id) {
    final lower = id.toLowerCase();
    if (lower.startsWith('gemma')) return false;
    if (lower.contains('-latest')) return true;
    final match = RegExp(r'^gemini-(\d+)').firstMatch(lower);
    final major = int.tryParse(match?.group(1) ?? '');
    return major != null && major >= 3;
  }

  /// "gemini-3.6-flash" → "Gemini 3.6 Flash", for ids typed by hand.
  static String prettyName(String id) => id
      .split('-')
      .map((p) => p.isEmpty ? p : p[0].toUpperCase() + p.substring(1))
      .join(' ');
}
