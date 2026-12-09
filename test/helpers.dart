import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:hive/hive.dart';
import 'package:learno/features/vocabulary/domain/word.dart';

var _boxCounter = 0;
Directory? _hiveDir;

/// A fresh, empty Hive box on disk (Hive needs a real directory in tests).
Future<Box> freshBox() async {
  if (_hiveDir == null) {
    _hiveDir = await Directory.systemTemp.createTemp('learno_test');
    Hive.init(_hiveDir!.path);
  }
  return Hive.openBox('box_${_boxCounter++}_${DateTime.now().microsecondsSinceEpoch}');
}

/// Answers Dio requests from a handler instead of the network.
class FakeAdapter implements HttpClientAdapter {
  FakeAdapter(this.handler);

  final ResponseBody Function(RequestOptions options) handler;
  final requests = <RequestOptions>[];

  /// Model ids called, in order (from `/models/<id>:generateContent`).
  List<String> get modelsCalled => [
        for (final r in requests)
          if (r.path.contains(':generateContent'))
            r.path.split('/models/').last.split(':').first,
      ];

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    requests.add(options);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody jsonBody(Object body, [int status = 200]) => ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

/// A successful Gemini reply whose text is [json].
ResponseBody geminiOk(Map<String, dynamic> json) => jsonBody({
      'candidates': [
        {
          'content': {
            'parts': [
              {'text': jsonEncode(json)}
            ],
            'role': 'model',
          },
          'finishReason': 'STOP',
        }
      ],
    });

ResponseBody googleError(int code, String status, String message,
        {List<Map<String, dynamic>> details = const []}) =>
    jsonBody({
      'error': {
        'code': code,
        'status': status,
        'message': message,
        'details': details,
      }
    }, code);

ResponseBody dailyQuotaError() => googleError(
      429,
      'RESOURCE_EXHAUSTED',
      'You exceeded your current quota.',
      details: [
        {
          '@type': 'type.googleapis.com/google.rpc.QuotaFailure',
          'violations': [
            {'quotaId': 'GenerateRequestsPerDayPerProjectPerModel-FreeTier'}
          ],
        },
        {'@type': 'type.googleapis.com/google.rpc.RetryInfo', 'retryDelay': '43s'},
      ],
    );

Word sampleWord(
  String text, {
  String meaning = 'A meaning.',
  List<String> examples = const [],
  String id = '',
  DateTime? addedAt,
  ReviewState? review,
}) {
  final at = addedAt ?? DateTime(2026, 10, 1);
  return Word(
    id: id.isEmpty ? text : id,
    info: WordInfo(
      text: text,
      meaning: meaning,
      examples: [for (final e in examples) WordExample(sentence: e)],
    ),
    addedAt: at,
    review: review ?? ReviewState.fresh(at),
  );
}
