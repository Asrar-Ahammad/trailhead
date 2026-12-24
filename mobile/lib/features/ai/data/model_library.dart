import 'dart:convert';
import 'package:flutter/services.dart';
import '../domain/activity_evidence.dart';
import '../../run_tracking/data/models/run_isar.dart';
import 'dart:io';
import 'dart:isolate';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../application/local_engine.dart';

part 'custom_model.dart';

enum LocalPower {
  saver('Battery saver', 1),
  balanced('Balanced', 4),
  performance('Performance', 6);

  const LocalPower(this.label, this.threads);
  final String label;
  final int threads;
}

class ModelArtifact {
  const ModelArtifact(
    this.name,
    this.tier,
    this.revision,
    this.sha,
    this.bytes, {
    this.description = '',
    this.minSpecs = '',
  });
  final String name, tier, revision, sha;
  final int bytes;
  final String description;
  final String minSpecs;
  String get file => '$name-Q4_K_M.gguf';
  String get url =>
      'https://huggingface.co/unsloth/$name-GGUF/resolve/$revision/$file';
  static const catalogue = [
    ModelArtifact(
      'Qwen3-0.6B',
      'Lite',
      '50968a4468ef4233ed78cd7c3de230dd1d61a56b',
      'ac2d97712095a558e31573f62f466a3f9d93990898b0ec79d7c974c1780d524a',
      396705472,
      description: 'Fast lightweight Qwen3 model for concise coaching notes.',
      minSpecs: 'Min: 3 GB RAM · ~525 MB storage',
    ),
    ModelArtifact(
      'gemma-3-270m-it',
      'Lite',
      'c90975dbd40c0c7b275fefaae758c3415c906238',
      'b1baabd6b729e4041822220d3e648e00d99cac5df86b10dffb77bcccf0688e39',
      253115424,
      description: 'Ultra-compact chat model for basic summaries and quick replies.',
      minSpecs: 'Min: 3 GB RAM · ~380 MB storage',
    ),
    ModelArtifact(
      'Qwen3.5-0.8B',
      'Lite',
      '6ab461498e2023f6e3c1baea90a8f0fe38ab64d0',
      'bd258782e35f7f458f8aced1adc053e6e92e89bc735ba3be89d38a06121dc517',
      532517120,
      description: 'Latest compact Qwen3.5 with better accuracy and tool use.',
      minSpecs: 'Min: 4 GB RAM · ~660 MB storage',
    ),
    ModelArtifact(
      'LFM2.5-1.2B-Instruct',
      'Lite',
      'b01cc872e5918b0fdec170003cd854851e3ed854',
      '856aeee6d85ac684b1db8dee48795b44fc06731ecda03aee36ece682413a9b9a',
      730895584,
      description: 'Hybrid Liquid AI model built for fast mobile CPU replies.',
      minSpecs: 'Min: 4 GB RAM · ~860 MB storage',
    ),
    ModelArtifact(
      'granite-4.0-1b',
      'Lite',
      'cfdca559b6af6d2d6c443a5e51d8700ec04d67c9',
      'ebec82f541df1fe74f9a8d1235122e6facb6098b6da2b8f7457ec292f1238d4e',
      1023645792,
      description: 'IBM Granite 1B tuned for reliable instructions and tools.',
      minSpecs: 'Min: 4 GB RAM · ~1.15 GB storage',
    ),
    ModelArtifact(
      'Qwen3-1.7B',
      'Balanced',
      'd7f544eead698dbd1f15126ef60b45a1e1933222',
      'b139949c5bd74937ad8ed8c8cf3d9ffb1e99c866c823204dc42c0d91fa181897',
      1107409472,
      description: 'Well-rounded Qwen3 balancing speed and coaching depth.',
      minSpecs: 'Min: 4 GB RAM · ~1.25 GB storage',
    ),
    ModelArtifact(
      'SmolLM3-3B',
      'Balanced',
      'a7bc17204c8a326d6bd6e466e076959eddae2025',
      '4de907d2d388a5508fb7cb443a06effe14cce3518b0a78d3bdd9e74d9edce989',
      1915306528,
      description: 'Hugging Face 3B model for strong reasoning and summaries.',
      minSpecs: 'Min: 6 GB RAM · ~2.05 GB storage',
    ),
    ModelArtifact(
      'Phi-4-mini-instruct',
      'Balanced',
      '78eb92a46fc37e6b524df991ed9aca9bc6aa7b80',
      '88c00229914083cd112853aab84ed51b87bdf6b9ce42f532d8c85c7c63b1730a',
      2491874272,
      description: 'Microsoft Phi-4 mini excelling at grounded tool calls.',
      minSpecs: 'Min: 8 GB RAM · ~2.65 GB storage',
    ),
    ModelArtifact(
      'Qwen3.5-4B',
      'Balanced',
      'e87f176479d0855a907a41277aca2f8ee7a09523',
      '00fe7986ff5f6b463e62455821146049db6f9313603938a70800d1fb69ef11a4',
      2740937888,
      description: 'Most capable on-device model for detailed analysis & chat.',
      minSpecs: 'Min: 8 GB RAM · ~2.90 GB storage',
    ),
  ];
  Future<bool> verify(File source) async {
    if (!await source.exists() || await source.length() != bytes) return false;
    final path = source.path;
    return await Isolate.run(() => _checksum(path)) == sha;
  }
}

Future<String> _checksum(String path) async =>
    (await sha256.bind(File(path).openRead()).single).toString();

typedef LibraryState = ({
  String? active,
  String? task,
  double progress,
  String? notice,
});

class ModelLibrary extends Cubit<LibraryState> {
  ModelLibrary(this.preferences, this.engine, {this.root, this.tracking})
    : super((
        active: preferences.getString('ai_local_model'),
        task: null,
        progress: 0.0,
        notice: null,
      ));
  CustomModel? get custom =>
      CustomModel.restore(preferences.getString(CustomModel.key));
  List<ModelArtifact> get models => [...ModelArtifact.catalogue, ?custom];
  Future<void> importCustom(File source, String label, int context) async {
    if (locked || inWorkout || custom != null) return;
    if (label.trim().isEmpty ||
        label.length > 40 ||
        ![1024, 2048].contains(context)) {
      throw const FormatException();
    }
    _editing = true;
    File? stage;
    try {
      emit((
        active: state.active,
        task: 'Checking import',
        progress: 0.0,
        notice: null,
      ));
      final bytes = await CustomModel.inspect(source);
      await check(
        ModelArtifact.catalogue.firstWhere((m) => m.bytes == bytes),
        requiredSpace: bytes,
      );
      final dir = (await file(ModelArtifact.catalogue.first)).parent;
      await dir.create(recursive: true);
      stage = File('${dir.path}/custom.import');
      await source.copy(stage.path);
      if (await CustomModel.inspect(stage) != bytes || inWorkout) {
        throw const FormatException();
      }
      final path = stage.path;
      final digest = await Isolate.run(() => _checksum(path));
      final model = CustomModel(label.trim(), digest, bytes, context);
      final dest = await file(model);
      await stage.rename(dest.path);
      stage = null;
      if (!await preferences.setString(CustomModel.key, model.encode())) {
        await dest.delete();
        throw StateError('Unable to save model');
      }
    } finally {
      _editing = false;
      emit((
        active: state.active,
        task: null,
        progress: 0.0,
        notice: custom == null
            ? 'Import stopped.'
            : 'Imported. Benchmark before selecting.',
      ));
      if (stage != null && await stage.exists()) await stage.delete();
    }
  }

  final bool Function()? tracking;
  LocalPower get power => LocalPower.values.firstWhere(
    (v) => v.name == preferences.getString('ai_power'),
    orElse: () => LocalPower.balanced,
  );
  Future<void> setPower(LocalPower value) async {
    if (locked || inWorkout) return;
    final ok = await preferences.setString('ai_power', value.name);
    emit((
      active: state.active,
      task: null,
      progress: 0.0,
      notice: ok ? 'Using ${value.label}' : 'Could not save power preference',
    ));
  }

  void _prepare(ModelArtifact model) {
    engine.contextSize = model is CustomModel ? model.context : 2048;
    engine.threadLimit = power.threads;
  }

  void prioritizeWorkout() {
    cancel();
    engine.cancel();
  }

  bool get inWorkout => tracking?.call() ?? false;
  bool _editing = false;
  bool get locked => _editing || state.task != null || engine.busy;
  static const _channel = MethodChannel('trailhead/model_device');
  bool get wifiOnly => preferences.getBool('ai_wifi_only') ?? true;
  bool get android => Platform.isAndroid && root == null;
  Future<Map<String, dynamic>> resources() async => android
      ? (await _channel.invokeMapMethod<String, dynamic>('resources'))!
      : {};
  Future<void> check(
    ModelArtifact model, {
    bool downloading = false,
    int requiredSpace = 0,
  }) async {
    if (!android) return;
    final info = await resources();
    if (info['arm64'] != true || info['total'] < model.bytes * 2 + 1500000000) {
      throw StateError('This model needs a 64-bit ARM phone with more RAM.');
    }
    if (info['low'] == true || info['hot'] == true || info['saving'] == true) {
      throw StateError(
        'Wait for the phone to cool down or leave battery saver.',
      );
    }
    if (requiredSpace == 0 && info['available'] < model.bytes + 500000000) {
      throw StateError('Not enough available memory.');
    }
    if (requiredSpace > 0 && info['free'] < requiredSpace + 128000000) {
      throw StateError('Not enough storage for this model.');
    }
    if (downloading && wifiOnly && info['wifi'] != true) {
      throw StateError('Waiting for Wi-Fi. Resume when connected.');
    }
  }

  String? benchmarkResult(ModelArtifact m) => preferences.getString(
    'ai_bench_${m.sha}_${power.name}_${m is CustomModel ? m.context : 2048}_0.36.0_${Platform.operatingSystemVersion}',
  );
  String? _benchmarkingModel;
  String? get benchmarkingModel => _benchmarkingModel;

  Future<void> benchmark(ModelArtifact m) async {
    if (locked || inWorkout || power == LocalPower.saver) return;
    _benchmarkingModel = m.name;
    emit((
      active: state.active,
      task: 'benchmark',
      progress: 0.0,
      notice: null,
    ));
    String message =
        'Benchmark unavailable. Check memory and model verification.';
    try {
      await check(m);
      final f = await file(m);
      if (!await m.verify(f)) throw const FormatException();
      await check(m);
      if (inWorkout) return;
      final synthetic = ActivityEvidence.build(
        RunIsar()
          ..status = 'completed'
          ..distanceM = 5000
          ..durationS = 1800
          ..stepCount = 4800,
        [],
      )!;
      final clock = Stopwatch()..start();
      _prepare(m);
      final result = await engine.analyze(f.path, synthetic);
      if (result != null) {
        message =
            'Synthetic analysis · ${clock.elapsedMilliseconds} ms total · ${engine.loadMillis} ms loading';
        await preferences.setString(
          'ai_bench_${m.sha}_${power.name}_${m is CustomModel ? m.context : 2048}_0.36.0_${Platform.operatingSystemVersion}',
          message,
        );
      }
    } catch (_) {
      /* Leave existing measurements unchanged. */
    } finally {
      _benchmarkingModel = null;
      emit((active: state.active, task: null, progress: 0.0, notice: message));
    }
  }

  final SharedPreferences preferences;
  final LocalEngine engine;
  final Directory? root;
  CancelToken? _token;
  static const key = 'ai_local_model';
  Future<File> file(ModelArtifact model) async {
    final dir =
        root ??
        (android
            ? Directory((await resources())['storage'] as String)
            : await getApplicationSupportDirectory());
    return File('${dir.path}/intelligence/${model.file}');
  }

  Future<String?> selectedPath() async {
    if (locked || inWorkout || power == LocalPower.saver) return null;
    for (final m in models) {
      if (state.active != m.name) continue;
      final f = await file(m);
      try {
        await check(m);
        if (await m.verify(f)) {
          await check(m);
          if (!locked && !inWorkout && state.active == m.name) {
            _prepare(m);
            return f.path;
          }
        }
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  /// Fast path lookup for interactive foreground activity analysis.
  ///
  /// Checks power mode, file existence, exact byte length, and device guards
  /// once without re-hashing the full 400 MB–1.1 GB weights on every tap.
  /// Full SHA-256 verification still runs on install, import, select, and benchmark.
  Future<String?> analysisModelPath() async {
    if (locked || inWorkout || power == LocalPower.saver) return null;
    for (final m in models) {
      if (state.active != m.name) continue;
      final f = await file(m);
      try {
        if (!await f.exists() || await f.length() != m.bytes) return null;
        await check(m);
        if (!locked && !inWorkout && state.active == m.name) {
          _prepare(m);
          return f.path;
        }
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  /// Fast path lookup for interactive foreground chat.
  ///
  /// Checks file existence, exact byte length, and device guards without
  /// re-hashing the full 400 MB–1.1 GB weights on every chat turn.
  Future<String?> chatModelPath() async {
    if (locked || inWorkout) return null;
    for (final m in models) {
      if (state.active != m.name) continue;
      final f = await file(m);
      try {
        if (!await f.exists() || await f.length() != m.bytes) return null;
        await check(m);
        if (!locked && !inWorkout && state.active == m.name) {
          _prepare(m);
          return f.path;
        }
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  void cancel() => _token?.cancel();
  Future<void> select(ModelArtifact? model) async {
    if (locked) return;
    _editing = true;
    try {
      if (model != null) {
        await check(model);
        final target = await file(model);
        if (!await target.exists() || await target.length() != model.bytes) {
          throw const FormatException('Invalid model');
        }
      }
      await _activate(model);
    } finally {
      _editing = false;
    }
  }

  Future<void> _activate(ModelArtifact? model) async {
    final ok = model == null
        ? await preferences.remove(key)
        : await preferences.setString(key, model.name);
    if (!ok) throw StateError('Could not save selection');
    emit((active: model?.name, task: null, progress: 0.0, notice: null));
  }

  Future<void> remove(ModelArtifact model) async {
    if (locked) return;
    _editing = true;
    try {
      if (state.active == model.name) await _activate(null);
      final f = await file(model);
      for (final item in [f, File('${f.path}.part')]) {
        if (await item.exists()) await item.delete();
      }
      if (model is CustomModel) await preferences.remove(CustomModel.key);
      emit((
        active: state.active,
        task: null,
        progress: 0.0,
        notice: 'Removed ${model.name}',
      ));
    } finally {
      _editing = false;
    }
  }

  Future<void> install(ModelArtifact model, {File? imported}) async {
    if (locked || inWorkout || model is CustomModel) return;
    final token = _token = CancelToken();
    final client = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 40),
      ),
    );
    void update(double fraction) => emit((
      active: state.active,
      task: model.name,
      progress: fraction,
      notice: null,
    ));
    update(0);
    try {
      final dest = await file(model);
      await dest.parent.create(recursive: true);
      final partial = File('${dest.path}.part');
      var offset = await partial.exists() ? await partial.length() : 0;
      if (offset > model.bytes) {
        await partial.delete();
        offset = 0;
      }
      await check(
        model,
        downloading: imported == null,
        requiredSpace: imported == null ? model.bytes - offset : model.bytes,
      );
      if (imported != null) {
        if (!await model.verify(imported)) throw const FormatException();
        await imported.copy(partial.path);
      } else if (offset < model.bytes) {
        final response = await client.get<ResponseBody>(
          model.url,
          cancelToken: token,
          options: Options(
            responseType: ResponseType.stream,
            headers: {
              if (offset > 0) 'Range': 'bytes=$offset-',
              'Accept-Encoding': 'identity',
            },
          ),
        );
        if (response.realUri.scheme != 'https') throw const FormatException();
        if (response.statusCode == 200) {
          if (offset > 0) await check(model, requiredSpace: model.bytes);
          offset = 0;
        } else if (response.statusCode != 206 ||
            response.headers.value('content-range') !=
                'bytes $offset-${model.bytes - 1}/${model.bytes}') {
          throw const FormatException();
        }
        final networkCheck = Stopwatch()..start();
        final sink = partial.openWrite(
          mode: offset == 0 ? FileMode.write : FileMode.append,
        );
        try {
          await sink.addStream(
            response.data!.stream.asyncMap((chunk) async {
              if (android && wifiOnly && networkCheck.elapsed.inSeconds >= 2) {
                networkCheck.reset();
                if ((await resources())['wifi'] != true) {
                  token.cancel();
                  throw StateError('Waiting for Wi-Fi');
                }
              }
              if (inWorkout) token.cancel();
              if (token.isCancelled) throw StateError('Paused');
              offset += chunk.length;
              if (offset > model.bytes) throw const FormatException();
              if (offset / model.bytes - state.progress >= 0.01) {
                update(offset / model.bytes);
              }
              return chunk;
            }),
          );
        } finally {
          await sink.close();
        }
      }
      if (token.isCancelled) throw StateError('Paused');
      update(1);
      if (!await model.verify(partial)) {
        if (await partial.length() >= model.bytes) await partial.delete();
        throw const FormatException();
      }
      if (token.isCancelled) throw StateError('Paused');
      await partial.rename(dest.path);
      await _activate(model);
    } catch (e) {
      emit((
        active: state.active,
        task: null,
        progress: 0.0,
        notice: e is StateError && !token.isCancelled
            ? e.message
            : token.isCancelled
            ? 'Paused. Resume when ready.'
            : e is FormatException
            ? 'File could not be verified. Check the model and version.'
            : 'Installation interrupted. Check storage and connectivity, then retry.',
      ));
    } finally {
      client.close(force: true);
      _token = null;
    }
  }
}
