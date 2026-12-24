import 'dart:io';
import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

/// Only the pinned English archive is accepted. No general archive extraction.
const voiceFolder = 'kokoro-int8-en-v0_19';
const voiceUrl =
    'https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/$voiceFolder.tar.bz2';
const voiceBytes = 103248205;
const voiceDigest =
    'c9f0dd393615805b0bab050c340834d5e684e732aec91c0e860cd30e982c08bd';
// k2-fsa/sherpa-onnx c-api-examples/kokoro-tts-en-c-api.c, v0_19 only.
const speakers = {1: 'Bella', 3: 'Sarah', 4: 'Sky', 5: 'Adam'};
const lexiconBytes = 6305773;
const lexiconDigest =
    '8b67ae549a465eee78f92ecb74644ad90c3c58ce65f19c68baf85878a10ef73a';
const lexiconUrl =
    'https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/lexicon-en-us.txt';
Future<void> unpackVoice(String input, String target, {String? lexicon}) async {
  if (lexicon == null ||
      await File(lexicon).length() != lexiconBytes ||
      (await sha256.bind(File(lexicon).openRead()).single).toString() !=
          lexiconDigest) {
    throw const FormatException('Invalid lexicon');
  }
  final file = File(input);
  if (await file.length() != voiceBytes ||
      (await sha256.bind(file.openRead()).single).toString() != voiceDigest) {
    throw const FormatException('Voice integrity check failed');
  }
  final stage = await Directory(target).parent.createTemp('voice-stage-');
  try {
    final tar = '${stage.path}/model.tar';
    final source = InputFileStream(input);
    final output = OutputFileStream(tar);
    try {
      BZip2Decoder().decodeStream(
        source,
        output,
        verify: true,
        maxOutputSize: 200000000,
      );
    } finally {
      source.closeSync();
      output.closeSync();
    }
    final stream = InputFileStream(tar);
    final dir = Directory('${stage.path}/bundle')..createSync();
    try {
      final archive = TarDecoder().decodeStream(stream, verify: true);
      for (final entry in archive) {
        if (entry.isSymbolicLink ||
            entry.isHardLink ||
            !entry.name.startsWith('$voiceFolder/')) {
          throw const FormatException();
        }
        if (!entry.isFile) continue;
        final relative = entry.name.substring(voiceFolder.length + 1);
        if (relative.contains('\\') ||
            relative
                .split('/')
                .any((p) => p.isEmpty || p == '.' || p == '..')) {
          throw const FormatException();
        }
        final dest = File('${dir.path}/$relative');
        dest.parent.createSync(recursive: true);
        final sink = OutputFileStream(dest.path);
        try {
          entry.writeContent(sink);
        } finally {
          sink.closeSync();
        }
      }
    } finally {
      stream.closeSync();
    }
    for (final name in ['model.int8.onnx', 'tokens.txt', 'voices.bin']) {
      if (File('${dir.path}/$name').lengthSync() == 0) {
        throw const FormatException();
      }
    }
    if (!Directory('${dir.path}/espeak-ng-data').existsSync()) {
      throw const FormatException();
    }
    await File(lexicon).copy('${dir.path}/lexicon.txt');
    await dir.rename(target);
  } finally {
    await stage.delete(recursive: true);
  }
}

void synthesizeVoice(
  String path,
  String text,
  int speaker,
  double speed,
  String out, {
  String? runtimePath,
}) {
  if (!speakers.containsKey(speaker) ||
      text.isEmpty ||
      text.length > 400 ||
      speed < 0.75 ||
      speed > 1.25) {
    throw const FormatException();
  }
  sherpa.initBindings(runtimePath);
  final tts = sherpa.OfflineTts(
    sherpa.OfflineTtsConfig(
      model: sherpa.OfflineTtsModelConfig(
        numThreads: Platform.isAndroid && Platform.numberOfProcessors >= 8
            ? 4
            : 2,
        kokoro: sherpa.OfflineTtsKokoroModelConfig(
          model: '$path/model.int8.onnx',
          tokens: '$path/tokens.txt',
          voices: '$path/voices.bin',
          lexicon: '$path/lexicon.txt',
        ),
      ),
    ),
  );
  try {
    if (speaker >= tts.numSpeakers) throw const FormatException();
    final audio = tts.generate(text: text, sid: speaker, speed: speed);
    if (audio.samples.isEmpty ||
        !sherpa.writeWave(
          filename: out,
          samples: audio.samples,
          sampleRate: audio.sampleRate,
        )) {
      throw StateError('No audio generated');
    }
  } finally {
    tts.free();
  }
}
