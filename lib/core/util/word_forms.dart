/// Light-weight matching of a word in a sentence, tolerant of common endings
/// (exhaust → exhausted, study → studies, cozy → cozier). Used only by the
/// offline fallbacks; the AI handles everything else.
class WordForms {
  const WordForms._();

  /// The first form of [word] found in [sentence] (as written there), or null.
  static RegExpMatch? find(String sentence, String word) {
    final pattern = _pattern(word);
    return pattern?.firstMatch(sentence);
  }

  static bool contains(String sentence, String word) =>
      find(sentence, word) != null;

  static RegExp? _pattern(String word) {
    final tokens = word
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();
    if (tokens.isEmpty) return null;
    final parts = [
      for (var i = 0; i < tokens.length; i++)
        i == 0 ? '${RegExp.escape(_stem(tokens[i]))}[a-z]*' : RegExp.escape(tokens[i]),
    ];
    // Allow a short gap inside phrasal verbs: "give it up" for "give up".
    final body = parts.join(r'(?:\s+\w+)?\s+');
    return RegExp('\\b$body\\b', caseSensitive: false);
  }

  static String _stem(String w) {
    if (w.length <= 3) return w;
    if (w.endsWith('ie')) return w.substring(0, w.length - 2);
    if (w.endsWith('e') || w.endsWith('y')) return w.substring(0, w.length - 1);
    return w;
  }
}
