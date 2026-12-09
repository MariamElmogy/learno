import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../features/settings/domain/accent.dart';

/// Turns text into natural, human-sounding speech (a cloud voice).
abstract class SpeechSynthesizer {
  /// The voice used for [accent]. Part of the cache key, so a different
  /// voice never replays an old clip.
  String voiceTag(Accent accent);

  /// WAV audio of [text]. Throws [VoiceUnavailable] when no clip can be made.
  Future<Uint8List> synthesize(String text, Accent accent);
}

/// The natural voice can't make a clip right now.
class VoiceUnavailable implements Exception {
  const VoiceUnavailable(this.message, {this.until, this.limitReached = false});

  final String message;

  /// When it's worth asking again (null: soon).
  final DateTime? until;

  /// The free voice requests are used up (rather than a network hiccup).
  final bool limitReached;

  @override
  String toString() => 'VoiceUnavailable: $message';
}

/// A natural voice with an on-device cache.
///
/// Each word or sentence is downloaded once, then plays instantly, offline,
/// without using any more free requests. Requests for the same clip share
/// one download, and after a failure it pauses so taps fall straight back to
/// the phone's voice instead of waiting on a doomed request.
class NaturalVoice {
  NaturalVoice(
    this._synth, {
    Future<Directory> Function()? cacheDir,
    DateTime Function()? clock,
    this.maxCacheBytes = 80 * 1024 * 1024,
  })  : _cacheDir = cacheDir ?? getApplicationCacheDirectory,
        _now = clock ?? DateTime.now;

  final SpeechSynthesizer _synth;
  final Future<Directory> Function() _cacheDir;
  final DateTime Function() _now;

  /// Oldest clips are removed beyond this (about 600 sentences).
  final int maxCacheBytes;

  static const _pauseAfterError = Duration(seconds: 45);

  Future<Directory>? _dir;
  DateTime? _pausedUntil;
  bool _pausedForLimit = false;
  final _inFlight = <String, Future<String>>{};

  /// When the free voice requests are used up, the time they come back.
  /// Saved clips keep playing; new ones use the phone's voice until then.
  DateTime? get limitResetsAt {
    final until = _pausedUntil;
    if (!_pausedForLimit || until == null || !_now().isBefore(until)) {
      return null;
    }
    return until;
  }

  /// Path of a saved clip of [text] in [accent], downloading it first if
  /// needed. Throws [VoiceUnavailable] when it can't be made.
  Future<String> clip(String text, Accent accent) async {
    final key = cacheKey('${_synth.voiceTag(accent)}|$text');
    final dir = await (_dir ??= _openDir());
    final file = File('${dir.path}/$key.wav');
    if (await file.exists() && await file.length() > 0) {
      _touch(file);
      return file.path;
    }

    final pending = _inFlight[key];
    if (pending != null) return pending;

    final paused = _pausedUntil;
    if (paused != null && _now().isBefore(paused)) {
      throw VoiceUnavailable('Natural voice paused.',
          until: paused, limitReached: _pausedForLimit);
    }

    final download = _download(text, accent, file);
    _inFlight[key] = download;
    try {
      return await download;
    } finally {
      _inFlight.remove(key);
    }
  }

  Future<String> _download(String text, Accent accent, File file) async {
    try {
      final bytes = await _synth.synthesize(text, accent);
      if (bytes.isEmpty) {
        throw const VoiceUnavailable('The voice returned no audio.');
      }
      // Write to a temp name, then rename, so an interrupted write never
      // leaves a broken clip in the cache.
      final part = File('${file.path}.part');
      await part.writeAsBytes(bytes, flush: true);
      await part.rename(file.path);
      _pausedUntil = null;
      _pausedForLimit = false;
      return file.path;
    } on VoiceUnavailable catch (e) {
      _pausedForLimit = e.limitReached;
      _pausedUntil = e.until ?? _now().add(_pauseAfterError);
      rethrow;
    } catch (e) {
      _pausedForLimit = false;
      _pausedUntil = _now().add(_pauseAfterError);
      throw VoiceUnavailable('Natural voice failed: $e');
    }
  }

  Future<Directory> _openDir() async {
    final base = await _cacheDir();
    final dir = Directory('${base.path}/learno_voice');
    await dir.create(recursive: true);
    unawaited(_prune(dir));
    return dir;
  }

  /// Marks a clip as recently played so it's the last to be pruned.
  void _touch(File file) {
    unawaited(file.setLastModified(_now()).catchError((Object _) {}));
  }

  /// Keeps the cache under [maxCacheBytes] by removing the least recently
  /// played clips.
  Future<void> _prune(Directory dir) async {
    try {
      final files = <(File, FileStat)>[];
      var total = 0;
      await for (final entity in dir.list()) {
        if (entity is! File) continue;
        if (entity.path.endsWith('.part')) {
          await entity.delete(); // left over from an interrupted download
          continue;
        }
        final stat = await entity.stat();
        files.add((entity, stat));
        total += stat.size;
      }
      if (total <= maxCacheBytes) return;
      files.sort((a, b) => a.$2.modified.compareTo(b.$2.modified));
      for (final (file, stat) in files) {
        if (total <= maxCacheBytes * 0.8) break;
        await file.delete();
        total -= stat.size;
      }
    } catch (e) {
      debugPrint('Voice cache prune failed: $e');
    }
  }

  /// Stable 64-bit file name for a clip (FNV-1a and djb2, 32 bits each).
  static String cacheKey(String input) {
    var a = 0x811c9dc5;
    var b = 5381;
    for (final c in utf8.encode(input)) {
      a = ((a ^ c) * 0x01000193) & 0xFFFFFFFF;
      b = ((b << 5) + b + c) & 0xFFFFFFFF;
    }
    return a.toRadixString(16).padLeft(8, '0') +
        b.toRadixString(16).padLeft(8, '0');
  }
}

/// Wraps raw 16-bit little-endian PCM in a WAV header so players accept it.
Uint8List pcmToWav(Uint8List pcm, {int sampleRate = 24000, int channels = 1}) {
  const bitsPerSample = 16;
  final byteRate = sampleRate * channels * bitsPerSample ~/ 8;
  final header = ByteData(44)
    ..setUint32(0, 0x52494646) // "RIFF"
    ..setUint32(4, 36 + pcm.length, Endian.little)
    ..setUint32(8, 0x57415645) // "WAVE"
    ..setUint32(12, 0x666d7420) // "fmt "
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little) // PCM
    ..setUint16(22, channels, Endian.little)
    ..setUint32(24, sampleRate, Endian.little)
    ..setUint32(28, byteRate, Endian.little)
    ..setUint16(32, channels * bitsPerSample ~/ 8, Endian.little)
    ..setUint16(34, bitsPerSample, Endian.little)
    ..setUint32(36, 0x64617461) // "data"
    ..setUint32(40, pcm.length, Endian.little);
  return Uint8List.fromList([...header.buffer.asUint8List(), ...pcm]);
}
