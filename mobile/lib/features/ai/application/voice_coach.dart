import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'package:audioplayers/audioplayers.dart';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:path_provider/path_provider.dart';
import '../data/model_library.dart';
import '../data/voice_assets.dart';
import '../../run_tracking/data/models/run_isar.dart';

String spokenNumber(int value) {
  const small = [
    'zero',
    'one',
    'two',
    'three',
    'four',
    'five',
    'six',
    'seven',
    'eight',
    'nine',
    'ten',
    'eleven',
    'twelve',
    'thirteen',
    'fourteen',
    'fifteen',
    'sixteen',
    'seventeen',
    'eighteen',
    'nineteen',
  ];
  if (value < 0 || value >= 1000000) throw const FormatException();
  if (value < 20) return small[value];
  final unit = value < 100
      ? 10
      : value < 1000
      ? 100
      : 1000;
  final prefix = unit == 10
      ? const [
          '',
          '',
          'twenty',
          'thirty',
          'forty',
          'fifty',
          'sixty',
          'seventy',
          'eighty',
          'ninety',
        ][value ~/ 10]
      : '${spokenNumber(value ~/ unit)} ${unit == 100 ? "hundred" : "thousand"}';
  return value % unit == 0 ? prefix : '$prefix ${spokenNumber(value % unit)}';
}

String spokenTime(int seconds) {
  final m = seconds ~/ 60, s = seconds % 60;
  return [
    if (m > 0) '${spokenNumber(m)} ${m == 1 ? "minute" : "minutes"}',
    if (s > 0 || m == 0) '${spokenNumber(s)} ${s == 1 ? "second" : "seconds"}',
  ].join(' ');
}

String spokenSplit(double kilometers, int paceSeconds) {
  final meters = (kilometers * 1000).round();
  final whole = meters ~/ 1000;
  final remainder = meters % 1000;
  final distance = [
    if (whole > 0)
      '${spokenNumber(whole)} ${whole == 1 ? "kilometer" : "kilometers"}',
    if (remainder > 0)
      '${spokenNumber(remainder)} ${remainder == 1 ? "meter" : "meters"}',
  ].join(' and ');
  final progress = '${distance[0].toUpperCase()}${distance.substring(1)}.';
  if (paceSeconds <= 0) return progress;
  return '$progress Pace, ${spokenTime(paceSeconds)} a kilometer.';
}

String? timedUpdate(int elapsed, double meters, int intervalMinutes) {
  if ((intervalMinutes != 5 && intervalMinutes != 10) ||
      elapsed <= 0 ||
      elapsed % (intervalMinutes * 60) != 0) {
    return null;
  }
  final time = '${spokenTime(elapsed)} elapsed.';
  final sentence = '${time[0].toUpperCase()}${time.substring(1)}';
  if (!meters.isFinite || meters < 20) return sentence;
  final pace = (elapsed * 1000 / meters).round();
  if (pace <= 0 || pace >= 3600) return sentence;
  return '$sentence Average pace, ${spokenTime(pace)} a kilometer.';
}

String spokenActivity(RunIsar r) {
  final distance = r.distanceM;
  final duration = r.durationS;
  if (distance == null ||
      !distance.isFinite ||
      distance < 20 ||
      duration == null ||
      duration <= 0) {
    throw const FormatException();
  }
  return '${r.activityType == "walk" ? "Walk" : "Run"} completed. ${spokenNumber(distance.round())} meters in ${spokenTime(duration)}. Average pace, ${spokenTime((duration * 1000 / distance).round())} a kilometer.';
}

// Keep player, download callbacks and platform channels out of worker closures.
Future<void> installVoiceFiles(
  String archive,
  String destination,
  String lexicon,
) => Isolate.run(() => unpackVoice(archive, destination, lexicon: lexicon));

Future<void> renderVoiceFile(
  String root,
  String text,
  int id,
  double rate,
  String pending,
) => Isolate.run(() => synthesizeVoice(root, text, id, rate, pending));

Future<void> trimVoiceCache(
  Directory dir, {
  int keep = 7,
  int byteLimit = 16000000,
}) async {
  final files = <(File, FileStat)>[];
  await for (final file in dir.list(followLinks: false)) {
    if (file is! File) continue;
    final stat = await file.stat();
    if (file.path.endsWith('.tmp') || stat.size <= 44) {
      await file.delete();
    } else {
      files.add((file, stat));
    }
  }
  files.sort((a, b) => b.$2.modified.compareTo(a.$2.modified));
  var remaining = byteLimit;
  for (final (file, stat) in files) {
    if (keep <= 0 || stat.size > remaining) {
      await file.delete();
    } else {
      remaining -= stat.size;
      keep--;
    }
  }
}

class CueCooldownGate {
  CueCooldownGate({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final Map<String, DateTime> _lastSpoken = <String, DateTime>{};

  bool canSpeak(String cueKey, Duration cooldown) {
    final last = _lastSpoken[cueKey];
    if (last == null) return true;
    return _clock().difference(last) >= cooldown;
  }

  void markSpoken(String cueKey) {
    _lastSpoken[cueKey] = _clock();
  }

  bool tryAcquire(String cueKey, Duration cooldown) {
    if (!canSpeak(cueKey, cooldown)) return false;
    markSpoken(cueKey);
    return true;
  }

  void reset([String? cueKey]) {
    if (cueKey == null) {
      _lastSpoken.clear();
    } else {
      _lastSpoken.remove(cueKey);
    }
  }
}

class VoiceCoach extends Cubit<String> {
  VoiceCoach(this.library) : super('');

  /// Strips markdown formatting and expands common running abbreviations for TTS.
  static String sanitizeForSpeech(String text) {
    var result = text.replaceAll(RegExp(r'[*_`#]+'), '');
    // Strip comma separators inside numbers (e.g. 1,234 -> 1234).
    result = result.replaceAllMapped(
      RegExp(r'(\d),(\d{3})\b'),
      (m) => '${m.group(1)}${m.group(2)}',
    );
    // Temperatures (e.g. 28°C -> twenty eight degrees Celsius).
    result = result.replaceAllMapped(
      RegExp(r'(\d+)\s*°\s*([CF])\b', caseSensitive: false),
      (m) {
        final unit = m.group(2)!.toUpperCase() == 'C'
            ? 'degrees Celsius'
            : 'degrees Fahrenheit';
        return '${_safeSpokenNumber(m.group(1)!)} $unit';
      },
    );
    // Pace with unit (e.g. 13:34/km -> thirteen minutes and thirty four seconds per kilometer).
    result = result.replaceAllMapped(
      RegExp(r'\b(\d{1,2}):(\d{2})\s*/\s*(km|mi)\b', caseSensitive: false),
      (m) {
        final min = int.tryParse(m.group(1)!) ?? 0;
        final sec = int.tryParse(m.group(2)!) ?? 0;
        final unit = m.group(3)!.toLowerCase() == 'mi' ? 'mile' : 'kilometer';
        return '${spokenTime(min * 60 + sec)} per $unit';
      },
    );
    // Clock durations (e.g. 01:30:00 or 1:34).
    result = result.replaceAllMapped(
      RegExp(r'\b(\d{1,2}):(\d{2}):(\d{2})\b'),
      (m) {
        final h = int.tryParse(m.group(1)!) ?? 0;
        final min = int.tryParse(m.group(2)!) ?? 0;
        final sec = int.tryParse(m.group(3)!) ?? 0;
        final parts = <String>[
          if (h > 0) '${_safeSpokenNumber('$h')} ${h == 1 ? 'hour' : 'hours'}',
          if (min > 0)
            '${_safeSpokenNumber('$min')} ${min == 1 ? 'minute' : 'minutes'}',
          if (sec > 0 || (h == 0 && min == 0))
            '${_safeSpokenNumber('$sec')} ${sec == 1 ? 'second' : 'seconds'}',
        ];
        return parts.join(' ');
      },
    );
    result = result.replaceAllMapped(
      RegExp(r'\b(\d{1,2}):(\d{2})\b'),
      (m) {
        final min = int.tryParse(m.group(1)!) ?? 0;
        final sec = int.tryParse(m.group(2)!) ?? 0;
        return spokenTime(min * 60 + sec);
      },
    );
    // Ratios / ratings (e.g. 3/5 -> three out of five).
    result = result.replaceAllMapped(
      RegExp(r'\b(\d{1,3})\s*/\s*(\d{1,3})\b'),
      (m) =>
          '${_safeSpokenNumber(m.group(1)!)} out of ${_safeSpokenNumber(m.group(2)!)}',
    );
    // Percentages (e.g. 20% -> twenty percent).
    result = result.replaceAllMapped(
      RegExp(r'(\d+(?:\.\d+)?)\s*%'),
      (m) => '${_speakDecimalOrInt(m.group(1)!)} percent',
    );
    // Units and abbreviations.
    result = result.replaceAll(
      RegExp(r'\bmin/km\b', caseSensitive: false),
      'minutes per kilometer',
    );
    result = result.replaceAll(
      RegExp(r'\bkm/h\b', caseSensitive: false),
      'kilometers per hour',
    );
    result = result.replaceAll(
      RegExp(r'\bbpm\b', caseSensitive: false),
      'beats per minute',
    );
    result = result.replaceAll(RegExp(r'\bPR\b'), 'personal record');
    result = result.replaceAll(
      RegExp(r'\bkm\b', caseSensitive: false),
      'kilometers',
    );
    result = result.replaceAll(
      RegExp(r'\bmi\b', caseSensitive: false),
      'miles',
    );
    // Remaining decimals and integers (e.g. 0.12 -> zero point one two, 5 -> five).
    result = result.replaceAllMapped(
      RegExp(r'\b\d+\.\d+\b'),
      (m) => _speakDecimalOrInt(m.group(0)!),
    );
    result = result.replaceAllMapped(
      RegExp(r'\b\d+\b'),
      (m) => _safeSpokenNumber(m.group(0)!),
    );
    return result.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static String _speakDecimalOrInt(String raw) {
    final parts = raw.split('.');
    final whole = _safeSpokenNumber(parts.first);
    if (parts.length < 2) return whole;
    final digits = parts[1]
        .split('')
        .map((d) => _safeSpokenNumber(d))
        .join(' ');
    return '$whole point $digits';
  }

  static String _safeSpokenNumber(String raw) {
    final parsed = int.tryParse(raw);
    if (parsed == null || parsed < 0 || parsed >= 1000000) return raw;
    return spokenNumber(parsed);
  }

  /// Splits text into speech-friendly chunks up to [maxChars] without dropping words.
  /// When [firstChunkMaxChars] is smaller than [maxChars], the first chunk uses
  /// that tighter limit to reduce time-to-first-audio while later chunks pack up
  /// to [maxChars] for smooth prefetching.
  static List<String> splitForSpeech(
    String text, {
    int maxChars = 180,
    int? firstChunkMaxChars,
  }) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return const [];
    final limit = maxChars < 1 ? 1 : maxChars;
    final firstLimit = firstChunkMaxChars == null
        ? limit
        : firstChunkMaxChars.clamp(1, limit);

    final units = <String>[];
    for (final line in trimmed.split(RegExp(r'\r?\n+'))) {
      final normalized = line.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (normalized.isEmpty) continue;
      for (final sentence in normalized.split(RegExp(r'(?<=[.!?])\s+'))) {
        final s = sentence.trim();
        if (s.isEmpty) continue;
        if (s.length <= limit) {
          units.add(s);
        } else {
          units.addAll(_splitLongSentence(s, limit));
        }
      }
    }

    if (units.isEmpty) return const [];
    if (units.first.length > firstLimit) {
      final firstParts = _splitLongSentence(units.first, firstLimit);
      units.replaceRange(0, 1, firstParts);
    }

    final chunks = <String>[];
    var current = units.first;
    var currentLimit = firstLimit;
    for (var i = 1; i < units.length; i++) {
      final next = units[i];
      if (current.length + 1 + next.length <= currentLimit) {
        current = '$current $next';
      } else {
        chunks.add(current);
        current = next;
        currentLimit = limit;
      }
    }
    chunks.add(current);
    return chunks;
  }

  static List<String> _splitLongSentence(String sentence, int maxChars) {
    final result = <String>[];
    final clauses = sentence.split(RegExp(r'(?<=,)\s+'));
    var current = '';

    void pushToken(String token) {
      if (token.isEmpty) return;
      if (token.length <= maxChars) {
        if (current.isEmpty) {
          current = token;
        } else if (current.length + 1 + token.length <= maxChars) {
          current = '$current $token';
        } else {
          result.add(current);
          current = token;
        }
        return;
      }
      if (current.isNotEmpty) {
        result.add(current);
        current = '';
      }
      for (var start = 0; start < token.length; start += maxChars) {
        final end = start + maxChars < token.length
            ? start + maxChars
            : token.length;
        result.add(token.substring(start, end));
      }
    }

    for (final rawClause in clauses) {
      final clause = rawClause.trim();
      if (clause.isEmpty) continue;
      if (clause.length <= maxChars) {
        pushToken(clause);
      } else {
        for (final word in clause.split(RegExp(r'\s+'))) {
          pushToken(word);
        }
      }
    }

    if (current.isNotEmpty) result.add(current);
    return result;
  }

  final ModelLibrary library;
  final ValueNotifier<bool> isSpeaking = ValueNotifier<bool>(false);
  final ValueNotifier<bool> isPreparing = ValueNotifier<bool>(false);
  AudioPlayer? _player;
  CancelToken? _token;
  Completer<void>? _activePlayback;
  int _activeRenders = 0;
  int _request = 0;
  bool get _generating => _activeRenders > 0;
  bool get enabled => library.preferences.getBool('ai_voice') ?? false;
  int get intervalMinutes {
    final value = library.preferences.getInt('ai_voice_minutes');
    return enabled && (value == 5 || value == 10) ? value! : 0;
  }

  int get speaker => library.preferences.getInt('ai_speaker') ?? 1;
  static const speedPrefKey = 'ai_voice_speed';
  static double systemTtsRate(double voiceSpeed) =>
      (0.5 * voiceSpeed.clamp(0.75, 1.25)).clamp(0.35, 0.75);

  double get speed =>
      (library.preferences.getDouble(speedPrefKey) ?? 1.0).clamp(0.75, 1.25);
  double get volume => library.preferences.getDouble('ai_voice_volume') ?? 0.8;
  bool get installing => _token != null;
  bool get busy => _generating || installing;
  Future<Directory> folder() async {
    final parent = (await library.file(ModelArtifact.catalogue.first)).parent;
    return Directory('${parent.path}/$voiceFolder');
  }

  Future<bool> installed() async => await (await folder()).exists();
  Future<void> configure({
    bool? active,
    int? id,
    int? minutes,
    double? rate,
    double? level,
  }) async {
    final prefs = library.preferences;
    if (active != null) await prefs.setBool('ai_voice', active);
    if (minutes != null && const [0, 5, 10].contains(minutes)) {
      await prefs.setInt('ai_voice_minutes', minutes);
    }
    if (id != null) await prefs.setInt('ai_speaker', id);
    if (rate != null) {
      await prefs.setDouble(speedPrefKey, rate.clamp(0.75, 1.25));
    }
    if (level != null) await prefs.setDouble('ai_voice_volume', level);
    if (active == false) await stop();
    emit('Voice settings saved');
  }

  void cancelInstall() => _token?.cancel();
  Future<void> install() async {
    if (busy || library.engine.busy || library.state.task != null) return;
    final token = _token = CancelToken();
    emit('Checking storage…');
    final client = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 40),
      ),
    );
    Directory? staging;
    String result = library.wifiOnly
        ? 'Installation interrupted. Check Wi-Fi and available space.'
        : 'Installation interrupted. Check your connection and available space.';
    try {
      final target = await folder();
      if (await target.exists()) {
        result = 'Already installed';
        return;
      }
      final resources = await library.resources();
      if (library.android) {
        if (resources['free'] < 520000000 ||
            resources['low'] == true ||
            resources['hot'] == true) {
          result =
              'Allow at least 520 MB of temporary storage and wait for the phone to cool down.';
          return;
        }
        if (library.wifiOnly && resources['wifi'] != true) {
          result =
              'Connect to Wi-Fi or turn off "Download on Wi-Fi only" in local model settings.';
          return;
        }
      }
      await target.parent.create(recursive: true);
      staging = await target.parent.createTemp('voice-download-');
      Future<void> download(
        String url,
        String path,
        int limit,
        String label,
      ) async {
        await client.download(
          url,
          path,
          cancelToken: token,
          onReceiveProgress: (n, total) {
            if (n > limit) {
              token.cancel();
              return;
            }
            emit('$label · ${(100 * n / limit).floor()}%');
          },
        );
      }

      final archive = '${staging.path}/voice.tar.bz2',
          lex = '${staging.path}/lexicon';
      await download(voiceUrl, archive, voiceBytes, 'English voice');
      await download(lexiconUrl, lex, lexiconBytes, 'Pronunciation');
      emit('Verifying and installing…');
      final destination = target.path;
      await installVoiceFiles(archive, destination, lex);
      if (token.isCancelled) {
        await target.delete(recursive: true);
        return;
      }
      result = 'Installed. Preview a voice or enable split announcements.';
    } catch (_) {
      if (token.isCancelled) result = 'Download cancelled';
    } finally {
      client.close(force: true);
      _token = null;
      if (staging != null) {
        try {
          await staging.delete(recursive: true);
        } catch (_) {}
      }
      emit(result);
    }
  }

  void _setPreparing(bool value) {
    if (!isClosed && isPreparing.value != value) {
      isPreparing.value = value;
    }
  }

  void _setSpeaking(bool value) {
    if (!isClosed && isSpeaking.value != value) {
      isSpeaking.value = value;
    }
  }

  void _releasePlaybackWait() {
    final pending = _activePlayback;
    if (pending != null && !pending.isCompleted) {
      pending.complete();
    }
    _activePlayback = null;
  }

  Future<void> _waitForPlaybackEnd(AudioPlayer player) {
    _releasePlaybackWait();
    final completer = Completer<void>();
    _activePlayback = completer;

    void finish() {
      if (!completer.isCompleted) {
        completer.complete();
      }
    }

    final completeSub = player.onPlayerComplete.listen((_) => finish());
    final stateSub = player.onPlayerStateChanged.listen((state) {
      if (state == PlayerState.completed ||
          state == PlayerState.stopped ||
          state == PlayerState.disposed) {
        finish();
      }
    });

    return completer.future.whenComplete(() async {
      if (identical(_activePlayback, completer)) {
        _activePlayback = null;
      }
      await completeSub.cancel();
      await stateSub.cancel();
    });
  }

  Future<void> stop() async {
    _request++;
    _setPreparing(false);
    _setSpeaking(false);
    _releasePlaybackWait();
    await _player?.stop();
  }

  Future<void> remove() async {
    if (busy) return;
    await configure(active: false);
    final dir = await folder();
    if (await dir.exists()) await dir.delete(recursive: true);
    await clearCache();
    emit('Voice removed');
  }

  Future<Directory> cache() async =>
      Directory('${(await getTemporaryDirectory()).path}/trailhead-voice');
  Future<void> clearCache() async {
    if (_generating) return;
    final dir = await cache();
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  Future<bool> speak(String text, {bool live = false}) {
    if (!live) return _play(text);
    if (!enabled || volume == 0 || busy) return Future.value(false);
    final playback = _play(text, live: true);
    final revision = _request;
    return playback.timeout(
      const Duration(seconds: 7),
      onTimeout: () {
        if (revision == _request) {
          unawaited(stop().catchError((Object _) {}));
        }
        return false;
      },
    );
  }

  Future<String?> _renderCachedWav(
    String root,
    String text, {
    bool live = false,
    int? request,
  }) async {
    final id = speaker, rate = speed;
    final dir = await cache();
    await dir.create(recursive: true);
    final name = sha256.convert(utf8.encode('$voiceFolder|$id|$rate|$text'));
    final wav = '${dir.path}/$name.wav';
    final cached = File(wav);
    if (!await cached.exists() || await cached.length() <= 44) {
      if (live && library.power == LocalPower.saver) return null;
      if (library.android) {
        final info = await library.resources();
        if (info['hot'] == true ||
            info['low'] == true ||
            info['saving'] == true ||
            info['available'] < 550000000) {
          return null;
        }
      }
      await trimVoiceCache(dir);
      final pending = '$wav.tmp';
      if (request != null && request != _request) return null;
      await renderVoiceFile(root, text, id, rate, pending);
      if (request != null && request != _request) {
        try {
          await File(pending).delete();
        } catch (_) {}
        return null;
      }
      await File(pending).rename(wav);
    } else {
      await cached.setLastModified(DateTime.now());
    }
    return wav;
  }

  Future<bool> speakLong(String text) async {
    final cleaned = sanitizeForSpeech(text);
    final chunks = splitForSpeech(
      cleaned,
      maxChars: 180,
      firstChunkMaxChars: 85,
    );
    if (chunks.isEmpty || installing || library.engine.busy) return false;
    final request = ++_request;
    _activeRenders++;
    _setPreparing(true);
    _setSpeaking(false);
    _releasePlaybackWait();
    try {
      final previousPlayer = _player;
      if (previousPlayer != null) {
        await previousPlayer.stop();
      }
      if (request != _request) return false;

      final root = (await folder()).path;
      if (request != _request || !await Directory(root).exists()) return false;

      final player = _player ??= AudioPlayer();
      final audioContext = AudioContextConfig(
        focus: AudioContextConfigFocus.duckOthers,
      ).build();

      String? currentWav = await _renderCachedWav(
        root,
        chunks.first,
        request: request,
      );
      if (request != _request || currentWav == null) return false;

      _setPreparing(false);
      _setSpeaking(true);

      for (var i = 0; i < chunks.length; i++) {
        if (request != _request || currentWav == null) break;

        final finished = _waitForPlaybackEnd(player);
        await player.play(
          DeviceFileSource(currentWav),
          volume: volume,
          ctx: audioContext,
        );

        Future<String?>? nextFuture;
        if (i + 1 < chunks.length && request == _request) {
          nextFuture = _renderCachedWav(
            root,
            chunks[i + 1],
            request: request,
          ).catchError((Object _) => null);
        }

        await finished;
        if (request != _request) return false;
        currentWav = nextFuture == null ? null : await nextFuture;
      }
      return request == _request;
    } catch (_) {
      return false;
    } finally {
      _activeRenders--;
      if (request == _request) {
        _setPreparing(false);
        _setSpeaking(false);
      }
    }
  }

  Future<bool> _play(String text, {bool live = false}) async {
    if (busy || library.engine.busy || text.length > 400) return false;
    final request = ++_request;
    final watch = Stopwatch()..start();
    _activeRenders++;
    try {
      final root = (await folder()).path;
      if (!await Directory(root).exists()) return false;
      final wav = await _renderCachedWav(
        root,
        text,
        live: live,
        request: request,
      );
      if (wav == null) return false;
      if (request != _request ||
          live && (watch.elapsed.inSeconds >= 7 || !enabled || volume == 0)) {
        return false;
      }
      final player = _player ??= AudioPlayer();
      await player.stop();
      if (request != _request) return false;
      await player.play(
        DeviceFileSource(wav),
        volume: volume,
        ctx: AudioContextConfig(
          focus: AudioContextConfigFocus.duckOthers,
        ).build(),
      );
      return true;
    } catch (_) {
      return false;
    } finally {
      _activeRenders--;
    }
  }

  @override
  Future<void> close() async {
    _request++;
    cancelInstall();
    _setPreparing(false);
    _setSpeaking(false);
    _releasePlaybackWait();
    await _player?.dispose();
    isPreparing.dispose();
    isSpeaking.dispose();
    await super.close();
  }
}
