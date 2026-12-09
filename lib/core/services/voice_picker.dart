import '../../features/settings/domain/accent.dart';

/// Chooses the most natural-sounding installed text-to-speech voice for an
/// accent from the raw list `flutter_tts` returns.
///
/// Phones ship several voices per language and the default is often the
/// smallest, most robotic one (iOS "compact" voices). Ranking by the quality
/// the OS reports, and skipping novelty voices, fixes most of that.
class VoicePicker {
  const VoicePicker._();

  static const _qualityScore = {
    'premium': 3.0, // iOS
    'very high': 3.0, // Android
    'enhanced': 2.0, // iOS
    'high': 2.0, // Android
    'default': 1.0, // iOS compact
    'normal': 1.0, // Android
    'low': 0.0,
    'very low': 0.0,
  };

  /// Well-known clear voices, used only to break ties between equal quality.
  static const _preferredNames = {
    Accent.us: {'samantha', 'ava', 'zoe', 'allison', 'evan', 'nathan', 'tom'},
    Accent.uk: {'daniel', 'serena', 'kate', 'arthur', 'martha', 'oliver'},
  };

  /// The score at which a voice counts as "natural" (enhanced / high or better).
  static const naturalThreshold = 2.0;

  /// Returns `{name, locale[, identifier]}` ready for `FlutterTts.setVoice`, or
  /// null when no usable voice for [accent] is installed.
  static Map<String, String>? best(List<dynamic> voices, Accent accent) {
    final ranked = _rank(voices, accent);
    if (ranked.isEmpty) return null;
    final v = ranked.first.voice;
    return {
      'name': v['name']!,
      'locale': v['locale']!,
      if ((v['identifier'] ?? '').isNotEmpty) 'identifier': v['identifier']!,
    };
  }

  /// Score of the best voice for [accent], or null when there is none.
  static double? bestScore(List<dynamic> voices, Accent accent) {
    final ranked = _rank(voices, accent);
    return ranked.isEmpty ? null : ranked.first.score;
  }

  static List<({Map<String, String> voice, double score})> _rank(
      List<dynamic> voices, Accent accent) {
    final wanted = accent.locale.toLowerCase();
    final out = <({Map<String, String> voice, double score, int index})>[];

    for (var i = 0; i < voices.length; i++) {
      final raw = voices[i];
      if (raw is! Map) continue;
      final v = raw.map((k, val) => MapEntry('$k', '${val ?? ''}'));
      final name = v['name'] ?? '';
      final locale = (v['locale'] ?? '').replaceAll('_', '-').toLowerCase();
      if (name.isEmpty || locale != wanted) continue;

      final id = (v['identifier'] ?? '').toLowerCase();
      // iOS novelty voices (Albert, Bubbles, Zarvox…) and the deliberately
      // retro "Eloquence" voices (Eddy, Flo…) are the robotic ones.
      if (id.contains('speech.synthesis.voice') || id.contains('eloquence')) {
        continue;
      }
      // Android lists voices whose data isn't downloaded yet.
      if ((v['features'] ?? '').contains('notInstalled')) continue;

      var score = _qualityScore[(v['quality'] ?? '').toLowerCase()] ?? 1.0;
      // Network voices fail offline and add latency; prefer on-device ones.
      if (v['network_required'] == '1') score -= 1.5;
      final firstName = name.split(RegExp(r'[\s(]')).first.toLowerCase();
      if (_preferredNames[accent]!.contains(firstName)) score += 0.1;

      out.add((voice: v, score: score, index: i));
    }

    // Highest score first; keep the system's order on ties (sort isn't stable).
    out.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      return byScore != 0 ? byScore : a.index.compareTo(b.index);
    });
    return [for (final r in out) (voice: r.voice, score: r.score)];
  }
}
