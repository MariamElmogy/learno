/// Why a Gemini request failed. Decides whether another model is worth trying.
enum AiErrorKind {
  /// Free-tier limit reached (HTTP 429).
  quota,

  /// The model is overloaded right now (HTTP 500/503).
  busy,

  /// This key can't use the model (HTTP 404).
  unavailable,

  /// The model took too long.
  timeout,

  /// The model answered with something we couldn't read.
  badResponse,

  /// The key is missing or rejected (HTTP 400 key errors, 401, 403).
  auth,

  /// No internet connection.
  network,

  /// Anything else.
  other,
}

class AiException implements Exception {
  const AiException(
    this.message, {
    this.kind = AiErrorKind.other,
    this.retryAfter,
    this.perDay = false,
  });

  final String message;
  final AiErrorKind kind;

  /// How long Google asked us to wait, when it said.
  final Duration? retryAfter;

  /// True when the daily (not per-minute) limit was hit.
  final bool perDay;

  /// Problems tied to one model, so a different model may still work.
  bool get isModelSpecific => const {
        AiErrorKind.quota,
        AiErrorKind.busy,
        AiErrorKind.unavailable,
        AiErrorKind.timeout,
        AiErrorKind.badResponse,
      }.contains(kind);

  @override
  String toString() => 'AiException($kind): $message';
}
