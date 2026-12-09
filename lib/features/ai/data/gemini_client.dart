import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../../core/config/app_config.dart';
import '../../../core/error/exceptions.dart';
import '../../../core/util/json_extract.dart';
import '../domain/ai_model.dart';
import 'ai_settings_store.dart';
import 'model_catalog.dart';

/// One message in a Gemini conversation.
class GeminiTurn {
  const GeminiTurn.user(this.text) : fromModel = false;
  const GeminiTurn.model(this.text) : fromModel = true;

  final String text;
  final bool fromModel;

  Map<String, dynamic> toJson() => {
        'role': fromModel ? 'model' : 'user',
        'parts': [
          {'text': text}
        ],
      };
}

/// Talks to Google's Gemini API and keeps Learno working when a model runs
/// out of free requests.
///
/// Every request goes to the model picked in the model menu. If that model
/// hits its limit (or is overloaded / unavailable) and auto-switch is on, the
/// next model in the menu is tried, the menu moves to it, and [switches]
/// tells the UI so it can show a short note. Failed models rest for a while
/// (until the daily reset for daily limits) so they aren't retried each time.
class GeminiClient {
  GeminiClient({
    required this._store,
    Dio? dio,
    DateTime Function()? clock,
  })  : _now = clock ?? DateTime.now,
        _dio = dio ??
            Dio(BaseOptions(
              baseUrl: AppConfig.geminiBaseUrl,
              connectTimeout: const Duration(seconds: 15),
              sendTimeout: const Duration(seconds: 15),
              // Long enough for a "thinking" model, short enough that a stuck
              // one is abandoned for the next model before the learner gives up.
              receiveTimeout: const Duration(seconds: 35),
            ));

  final AiSettingsStore _store;
  final Dio _dio;
  final DateTime Function() _now;

  /// Most models one request will try before giving up, so a bad moment
  /// can't keep the learner waiting through the whole list.
  static const maxModelsPerRequest = 5;

  final _switches = StreamController<ModelSwitch>.broadcast();
  final _changes = StreamController<void>.broadcast();

  /// Fires when the client moved to another model by itself.
  Stream<ModelSwitch> get switches => _switches.stream;

  /// Fires whenever a model's status changes (rested, recovered, switched).
  Stream<void> get changes => _changes.stream;

  String get apiKey =>
      _store.customKey.isNotEmpty ? _store.customKey : AppConfig.geminiApiKey;

  bool get hasKey => apiKey.isNotEmpty;

  /// Asks the active model (falling back to others) for JSON that matches
  /// [schema]. [turns] must end with a user turn.
  Future<Map<String, dynamic>> generateJson({
    required List<GeminiTurn> turns,
    required Map<String, dynamic> schema,
    String? system,
    int maxOutputTokens = 2048,
    double temperature = 0.7,
  }) async {
    if (!hasKey) {
      throw const AiException(
        'Add your Google AI key in Settings → AI models to use Learno\'s AI.',
        kind: AiErrorKind.auth,
      );
    }

    final active = _store.activeModel;
    final order = _attemptOrder(active);
    AiException? firstError;

    for (final model in order) {
      try {
        final json = await _generateWith(
          model,
          turns: turns,
          schema: schema,
          system: system,
          maxOutputTokens: maxOutputTokens,
          temperature: temperature,
        );
        if (model != active) await _announceSwitch(active, model, firstError);
        return json;
      } on AiException catch (e) {
        if (!e.isModelSpecific) rethrow;
        debugPrint('Gemini $model failed: $e');
        await _store.setCooldown(model, ModelCooldown.after(e, _now()));
        _changes.add(null);
        firstError ??= e;
      }
    }

    final error = firstError!;
    final name = _store.modelById(active).shortName;
    if (!_store.autoSwitch) {
      throw AiException(
        '$name ${_why(error)}. Pick another model from the menu.',
        kind: error.kind,
      );
    }
    throw AiException(
      error.kind == AiErrorKind.badResponse
          ? 'The AI\'s answer came back garbled. Please try again.'
          : 'All the AI models are busy or out of free requests right now. '
              'Try again in a little while, or add another key in Settings.',
      kind: error.kind,
    );
  }

  /// Sends a tiny request to [modelId] only (no fallback) to see if it works.
  Future<ModelCheck> testModel(String modelId) async {
    final watch = Stopwatch()..start();
    try {
      await _generateWith(
        modelId,
        turns: const [GeminiTurn.user('Reply with {"ok": true}.')],
        schema: const {
          'type': 'OBJECT',
          'properties': {
            'ok': {'type': 'BOOLEAN'}
          },
          'required': ['ok'],
        },
        maxOutputTokens: 256,
        temperature: 0,
      );
      await _store.clearCooldown(modelId);
      _changes.add(null);
      return ModelCheck.ok(watch.elapsed);
    } on AiException catch (e) {
      if (e.isModelSpecific) {
        await _store.setCooldown(modelId, ModelCooldown.after(e, _now()));
        _changes.add(null);
      }
      return ModelCheck.failed(e.message);
    }
  }

  /// Every text model Google offers this key, for "Add more models".
  Future<List<AiModel>> fetchAvailableModels() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '/models',
        queryParameters: {'pageSize': 200},
        options: Options(headers: {'x-goog-api-key': apiKey}),
      );
      final models = (res.data?['models'] as List?) ?? const [];
      final out = <AiModel>[];
      for (final m in models.whereType<Map>()) {
        final id = '${m['name']}'.replaceFirst('models/', '');
        final methods = (m['supportedGenerationMethods'] as List?) ?? const [];
        if (!methods.contains('generateContent')) continue;
        if (!ModelCatalog.isTextModel(id)) continue;
        out.add(AiModel(
          id: id,
          name: '${m['displayName'] ?? ModelCatalog.prettyName(id)}',
          note: 'Added from Google',
          custom: true,
        ));
      }
      out.sort((a, b) => b.id.compareTo(a.id));
      return out;
    } on DioException catch (e) {
      throw _toException(e, _GoogleError.from(e), 1);
    }
  }

  /// Sends [body] to [model] as is (no fallback) and returns Google's reply.
  /// Errors become [AiException]s, so callers can rest that model.
  Future<Map<String, dynamic>> generateRaw(
    String model,
    Map<String, dynamic> body, {
    Duration? receiveTimeout,
  }) async {
    if (!hasKey) {
      throw const AiException('No Google AI key.', kind: AiErrorKind.auth);
    }
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/models/$model:generateContent',
        options: Options(
          headers: {'x-goog-api-key': apiKey},
          receiveTimeout: receiveTimeout,
        ),
        data: body,
      );
      return res.data ?? const {};
    } on DioException catch (e) {
      throw _toException(e, _GoogleError.from(e), 1);
    }
  }

  // ---------------------------------------------------------------------------

  /// Active model first, then the rest of the menu, skipping rested models.
  List<String> _attemptOrder(String active) {
    if (!_store.autoSwitch) return [active];
    final now = _now();
    bool ready(String id) => _store.cooldownFor(id, now) == null;
    final order = [
      if (ready(active)) active,
      ..._store.models.map((m) => m.id).where((id) => id != active && ready(id)),
    ];
    // Everything is resting: try the chosen model anyway rather than fail.
    if (order.isEmpty) return [active];
    return order.take(maxModelsPerRequest).toList();
  }

  Future<void> _announceSwitch(
      String fromId, String toId, AiException? error) async {
    await _store.setActiveModel(toId);
    final cooldown = _store.cooldownFor(fromId, _now());
    _switches.add(ModelSwitch(
      from: _store.modelById(fromId),
      to: _store.modelById(toId),
      why: error != null
          ? _why(error)
          : cooldown != null
              ? _whyKind(cooldown.kind, cooldown.perDay)
              : 'wasn\'t answering',
    ));
    _changes.add(null);
  }

  String _why(AiException e) => _whyKind(e.kind, e.perDay);

  String _whyKind(AiErrorKind kind, bool perDay) => switch (kind) {
        AiErrorKind.quota => perDay
            ? 'reached its daily free limit'
            : 'reached its per-minute limit',
        AiErrorKind.busy => 'is busy right now',
        AiErrorKind.unavailable => 'isn\'t available for this key',
        AiErrorKind.timeout => 'was too slow',
        _ => 'gave an unreadable answer',
      };

  /// One model, with small in-place fixes: drop options the model rejects,
  /// ride out a brief overload, and wait out a short per-minute limit.
  Future<Map<String, dynamic>> _generateWith(
    String model, {
    required List<GeminiTurn> turns,
    required Map<String, dynamic> schema,
    String? system,
    required int maxOutputTokens,
    required double temperature,
  }) async {
    var thinking = ModelCatalog.supportsThinkingLevel(model);
    var useSchema = true;
    var useSystem = true;

    for (var attempt = 1;; attempt++) {
      final contents = [for (final t in turns) t.toJson()];
      // Some models (e.g. Gemma) reject system instructions or JSON mode, so
      // we fold those into the last user message instead.
      final extra = [
        if (system != null && !useSystem) system,
        if (!useSchema)
          'Reply with only a JSON object matching this JSON schema: '
              '${jsonEncode(schema)}',
      ];
      if (extra.isNotEmpty) {
        final last = turns.last.text;
        contents[contents.length - 1] =
            GeminiTurn.user('${extra.join('\n\n')}\n\n$last').toJson();
      }

      try {
        final res = await _dio.post<Map<String, dynamic>>(
          '/models/$model:generateContent',
          options: Options(headers: {'x-goog-api-key': apiKey}),
          data: {
            if (system != null && useSystem)
              'systemInstruction': {
                'parts': [
                  {'text': system}
                ]
              },
            'contents': contents,
            'generationConfig': {
              'temperature': temperature,
              'maxOutputTokens': maxOutputTokens,
              if (thinking) 'thinkingConfig': {'thinkingLevel': 'low'},
              if (useSchema) 'responseMimeType': 'application/json',
              if (useSchema) 'responseSchema': schema,
            },
          },
        );
        return _readJson(res.data);
      } on DioException catch (e) {
        final err = _GoogleError.from(e);
        final msg = err.message.toLowerCase();

        if (attempt <= 4 && err.status == 400) {
          if (thinking && msg.contains('thinking')) {
            thinking = false;
            continue;
          }
          if (useSystem &&
              (msg.contains('developer instruction') ||
                  msg.contains('system instruction') ||
                  msg.contains('system_instruction'))) {
            useSystem = false;
            continue;
          }
          if (useSchema &&
              (msg.contains('json') ||
                  msg.contains('schema') ||
                  msg.contains('mime'))) {
            useSchema = false;
            continue;
          }
        }

        // A short overload often clears within a second.
        if (attempt == 1 && const {500, 503, 504}.contains(err.status)) {
          await Future<void>.delayed(const Duration(milliseconds: 900));
          continue;
        }

        // A per-minute limit that resets in a few seconds: wait, don't switch.
        if (attempt == 1 &&
            err.status == 429 &&
            !err.perDay &&
            err.retryDelay != null &&
            err.retryDelay! <= const Duration(seconds: 6)) {
          await Future<void>.delayed(err.retryDelay!);
          continue;
        }

        throw _toException(e, err, attempt);
      }
    }
  }

  AiException _toException(DioException e, _GoogleError err, int attempt) {
    if (e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.sendTimeout) {
      return const AiException('The AI took too long to answer.',
          kind: AiErrorKind.timeout);
    }
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.connectionError ||
        e.error is SocketException) {
      return const AiException(
        'No internet connection. Check your network and try again.',
        kind: AiErrorKind.network,
      );
    }
    final msg = err.message.toLowerCase();
    switch (err.status) {
      case 429:
        return AiException(
          'Free limit reached.',
          kind: AiErrorKind.quota,
          retryAfter: err.retryDelay,
          // "limit: 0" means this model has no free quota at all.
          perDay: err.perDay || msg.contains('limit: 0'),
        );
      case 404:
        return const AiException('Model not available.',
            kind: AiErrorKind.unavailable);
      case 500:
      case 503:
      case 504:
        return const AiException('The model is overloaded.',
            kind: AiErrorKind.busy);
      case 401:
      case 403:
        return const AiException(
          'Google rejected the AI key. Check it in Settings → AI models.',
          kind: AiErrorKind.auth,
        );
      case 400:
        if (msg.contains('api key') || msg.contains('api_key')) {
          return const AiException(
            'This AI key isn\'t valid. Check it in Settings → AI models.',
            kind: AiErrorKind.auth,
          );
        }
        return AiException('The AI couldn\'t handle that request: ${err.message}');
      default:
        return AiException(
            'Something went wrong talking to the AI (${err.status ?? e.type.name}).');
    }
  }

  Map<String, dynamic> _readJson(Map<String, dynamic>? data) {
    final candidates = data?['candidates'];
    if (candidates is! List || candidates.isEmpty) {
      if (data?['promptFeedback']?['blockReason'] != null) {
        throw const AiException(
            'The AI declined to answer that. Try different wording.');
      }
      throw const AiException('The AI sent an empty answer.',
          kind: AiErrorKind.badResponse);
    }
    final first = candidates.first as Map;
    final parts = (first['content'] as Map?)?['parts'];
    final text = parts is List
        ? parts
            .whereType<Map>()
            .where((p) => p['thought'] != true && p['text'] is String)
            .map((p) => p['text'] as String)
            .join()
        : '';
    if (text.trim().isEmpty) {
      if (first['finishReason'] == 'SAFETY') {
        throw const AiException(
            'The AI declined to answer that. Try different wording.');
      }
      throw const AiException('The AI sent an empty answer.',
          kind: AiErrorKind.badResponse);
    }
    final json = extractJsonObject(text);
    if (json == null) {
      throw const AiException('The AI\'s answer couldn\'t be read.',
          kind: AiErrorKind.badResponse);
    }
    return json;
  }

  void dispose() {
    _switches.close();
    _changes.close();
  }
}

/// The useful bits of a Google API error body.
class _GoogleError {
  const _GoogleError({
    required this.status,
    required this.message,
    this.retryDelay,
    this.perDay = false,
  });

  final int? status;
  final String message;
  final Duration? retryDelay;
  final bool perDay;

  factory _GoogleError.from(DioException e) {
    final status = e.response?.statusCode;
    var data = e.response?.data;
    if (data is String) {
      try {
        data = jsonDecode(data);
      } catch (_) {}
    }
    final error = data is Map ? data['error'] : null;
    if (error is! Map) {
      return _GoogleError(status: status, message: e.message ?? '');
    }

    Duration? retryDelay;
    var perDay = false;
    final details = error['details'];
    if (details is List) {
      for (final d in details.whereType<Map>()) {
        final type = '${d['@type']}';
        if (type.endsWith('RetryInfo')) {
          final secs = double.tryParse(
              '${d['retryDelay'] ?? ''}'.replaceAll('s', '').trim());
          if (secs != null) {
            retryDelay = Duration(milliseconds: (secs * 1000).round());
          }
        } else if (type.endsWith('QuotaFailure')) {
          final violations = d['violations'];
          if (violations is List) {
            perDay = violations
                .whereType<Map>()
                .any((v) => '${v['quotaId']}'.contains('PerDay'));
          }
        }
      }
    }
    return _GoogleError(
      status: status ?? (error['code'] as int?),
      message: '${error['message'] ?? e.message ?? ''}',
      retryDelay: retryDelay,
      perDay: perDay,
    );
  }
}
