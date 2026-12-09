import 'dart:convert';

/// Pulls a JSON object out of model text, tolerating ```json fences or a
/// sentence before/after the object. Returns null when there's no object.
Map<String, dynamic>? extractJsonObject(String text) {
  var s = text.trim();
  if (s.startsWith('```')) {
    s = s.replaceFirst(RegExp(r'^```[a-zA-Z]*\s*'), '');
    s = s.replaceFirst(RegExp(r'```\s*$'), '');
  }
  final direct = _tryObject(s);
  if (direct != null) return direct;

  final start = s.indexOf('{');
  final end = s.lastIndexOf('}');
  if (start < 0 || end <= start) return null;
  return _tryObject(s.substring(start, end + 1));
}

Map<String, dynamic>? _tryObject(String s) {
  try {
    final decoded = jsonDecode(s);
    return decoded is Map<String, dynamic> ? decoded : null;
  } catch (_) {
    return null;
  }
}

/// Reads a list of trimmed, non-empty strings from loosely-typed JSON.
List<String> stringList(Object? value, {int? max}) {
  if (value is! List) return const [];
  final out = value
      .map((e) => '${e ?? ''}'.trim())
      .where((e) => e.isNotEmpty)
      .toList();
  return max == null ? out : out.take(max).toList();
}

/// Reads a trimmed string from loosely-typed JSON ('' when missing).
String str(Object? value) => value == null ? '' : '$value'.trim();
