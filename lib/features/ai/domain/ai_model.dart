import 'package:equatable/equatable.dart';
import 'package:intl/intl.dart';

import '../../../core/error/exceptions.dart';

/// A Gemini model the learner can pick from the model menu.
class AiModel extends Equatable {
  const AiModel({
    required this.id,
    required this.name,
    this.note = '',
    this.custom = false,
  });

  /// The API id, e.g. `gemini-3.6-flash`.
  final String id;

  /// Friendly name, e.g. `Gemini 3.6 Flash`.
  final String name;

  /// One-line hint shown under the name, e.g. `Fastest`.
  final String note;

  /// True when the learner added it from Google's full model list.
  final bool custom;

  /// Name without the "Gemini " prefix, for tight spaces like the app bar.
  String get shortName => name.startsWith('Gemini ') ? name.substring(7) : name;

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'note': note};

  factory AiModel.fromJson(Map json) => AiModel(
        id: '${json['id']}',
        name: '${json['name'] ?? json['id']}',
        note: '${json['note'] ?? ''}',
        custom: true,
      );

  @override
  List<Object?> get props => [id, name, note, custom];
}

/// A model that failed recently and is being rested until [until].
class ModelCooldown extends Equatable {
  const ModelCooldown({
    required this.until,
    required this.kind,
    this.perDay = false,
  });

  final DateTime until;
  final AiErrorKind kind;
  final bool perDay;

  /// How long to rest a model after [error].
  factory ModelCooldown.after(AiException error, DateTime now) {
    final until = switch (error.kind) {
      AiErrorKind.quota => error.perDay
          ? nextQuotaReset(now)
          : now.add(error.retryAfter ?? const Duration(minutes: 1)),
      AiErrorKind.busy => now.add(const Duration(minutes: 2)),
      AiErrorKind.unavailable => now.add(const Duration(days: 7)),
      AiErrorKind.timeout => now.add(const Duration(minutes: 10)),
      _ => now.add(const Duration(minutes: 3)),
    };
    return ModelCooldown(until: until, kind: error.kind, perDay: error.perDay);
  }

  /// Gemini's free daily limits reset at midnight Pacific time. We use 08:00
  /// UTC (midnight PST); during daylight saving that's one hour late, which
  /// is harmless.
  static DateTime nextQuotaReset(DateTime now) {
    final utc = now.toUtc();
    var reset = DateTime.utc(utc.year, utc.month, utc.day, 8);
    if (!reset.isAfter(utc)) reset = reset.add(const Duration(days: 1));
    return now.isUtc ? reset : reset.toLocal();
  }

  bool isActive(DateTime now) => until.isAfter(now);

  /// Short status for the model menu.
  String label(DateTime now) {
    switch (kind) {
      case AiErrorKind.quota:
        if (perDay) return 'Daily free limit reached · back ${_at(until, now)}';
        final mins = until.difference(now).inMinutes;
        return mins < 1
            ? 'Limit reached · back in a moment'
            : 'Limit reached · back in $mins min';
      case AiErrorKind.busy:
        return 'Busy right now · try later';
      case AiErrorKind.unavailable:
        return 'Not available for this key';
      case AiErrorKind.timeout:
        return 'Too slow just now';
      default:
        return 'Gave an unreadable answer';
    }
  }

  static String _at(DateTime time, DateTime now) {
    final local = time.toLocal();
    final sameDay = local.year == now.year &&
        local.month == now.month &&
        local.day == now.day;
    final clock = DateFormat.jm().format(local);
    return sameDay ? 'at $clock' : 'tomorrow $clock';
  }

  Map<String, dynamic> toJson() => {
        'until': until.toIso8601String(),
        'kind': kind.name,
        'perDay': perDay,
      };

  static ModelCooldown? fromJson(Object? json) {
    if (json is! Map) return null;
    final until = DateTime.tryParse('${json['until']}');
    if (until == null) return null;
    return ModelCooldown(
      until: until,
      kind: AiErrorKind.values.firstWhere(
        (k) => k.name == json['kind'],
        orElse: () => AiErrorKind.other,
      ),
      perDay: json['perDay'] == true,
    );
  }

  @override
  List<Object?> get props => [until, kind, perDay];
}

/// The client moved to another model because the previous one failed.
class ModelSwitch {
  const ModelSwitch({required this.from, required this.to, required this.why});

  final AiModel from;
  final AiModel to;

  /// e.g. "reached its daily free limit".
  final String why;

  String get message => '${from.shortName} $why — switched to ${to.shortName}.';
}

/// Result of pressing "Test" on a model.
class ModelCheck extends Equatable {
  const ModelCheck.ok(this.latency) : error = null;
  const ModelCheck.failed(this.error) : latency = null;

  final Duration? latency;
  final String? error;

  bool get ok => error == null;

  @override
  List<Object?> get props => [latency, error];
}
