import 'package:trailhead_mobile/features/ai/application/voice_coach.dart';
import 'dart:io';
import 'dart:isolate';
import 'package:flutter_test/flutter_test.dart';
import 'package:trailhead_mobile/features/ai/data/voice_assets.dart';

void main() {
  test(
    'cache eviction respects recency, size, and incomplete renders',
    () async {
      final dir = await Directory.systemTemp.createTemp();
      addTearDown(() => dir.delete(recursive: true));
      for (final name in ['a.wav', 'b.wav', 'pending.tmp']) {
        final file = await File(
          '${dir.path}/$name',
        ).writeAsBytes(List.filled(100, 1));
        await file.setLastModified(DateTime(2026, 1, name == 'a.wav' ? 1 : 2));
      }
      await trimVoiceCache(dir, byteLimit: 150);
      expect((await dir.list().toList()).single.path, endsWith('b.wav'));
    },
  );
  test('workout cues announce exact half and whole kilometer splits', () {
    expect(
      spokenSplit(0.5, 361),
      "Five hundred meters. Pace, six minutes one second a kilometer.",
    );
    expect(spokenSplit(1, 360), contains('One kilometer.'));
    expect(
      spokenSplit(1.5, 360),
      contains('One kilometer and five hundred meters.'),
    );
    expect(spokenSplit(2, 0), "Two kilometers.");
  });
  test('timed cues use active seconds and omit unreliable pace', () {
    expect(timedUpdate(300, 1000, 0), isNull);
    expect(timedUpdate(299, 1000, 5), isNull);
    expect(timedUpdate(300, 1000, 10), isNull);
    expect(timedUpdate(300, 0, 5), 'Five minutes elapsed.');
    expect(
      timedUpdate(600, 2000, 10),
      'Ten minutes elapsed. Average pace, five minutes a kilometer.',
    );
  });
  test('pace speech uses minutes and seconds', () {
    expect(spokenTime(361), 'six minutes one second');
    expect(spokenNumber(5012), 'five thousand twelve');
    expect(spokenTime(60), 'one minute');
  });
  test('splitForSpeech returns empty list for blank text', () {
    expect(VoiceCoach.splitForSpeech(''), isEmpty);
    expect(VoiceCoach.splitForSpeech('   \n\t  '), isEmpty);
  });
  test('splitForSpeech groups consecutive short sentences up to maxChars', () {
    final chunks = VoiceCoach.splitForSpeech(
      'First sentence. Second sentence.\nThird sentence! Fourth?',
      maxChars: 35,
    );
    expect(chunks, [
      'First sentence. Second sentence.',
      'Third sentence! Fourth?',
    ]);
    for (final chunk in chunks) {
      expect(chunk.length, lessThanOrEqualTo(35));
    }
  });
  test(
    'splitForSpeech splits long single sentence without losing words',
    () {
      const sentence =
          'Start with an easy warm up for ten minutes, keep your cadence relaxed and smooth through the rolling hills, maintain steady breathing even when the pace quickens, and finish with a calm cool down walk.';
      final chunks = VoiceCoach.splitForSpeech(sentence, maxChars: 60);
      expect(chunks.length, greaterThan(1));
      for (final chunk in chunks) {
        expect(chunk.length, lessThanOrEqualTo(60));
      }
      expect(chunks.join(' '), sentence);
    },
  );
  test(
    'splitForSpeech respects smaller firstChunkMaxChars and packs later chunks',
    () {
      const text =
          'Start with an easy warm up for ten minutes, keep your cadence relaxed and smooth through the rolling hills, maintain steady breathing even when the pace quickens.';
      final chunks = VoiceCoach.splitForSpeech(
        text,
        maxChars: 180,
        firstChunkMaxChars: 85,
      );
      expect(chunks.length, 2);
      expect(chunks.first.length, lessThanOrEqualTo(85));
      expect(chunks[1].length, lessThanOrEqualTo(180));
      expect(chunks.join(' '), text);
    },
  );
  test('rejects damaged voice package before extraction', () async {
    final temp = await Directory.systemTemp.createTemp('check-voice');
    addTearDown(() => temp.delete(recursive: true));
    final f = await File('${temp.path}/bad').writeAsString('bad');
    await expectLater(
      unpackVoice(f.path, '${temp.path}/bundle'),
      throwsFormatException,
    );
  });
  final archive = Platform.environment['TRAILHEAD_KOKORO'];
  test(
    'verified Kokoro archive produces PCM wave audio',
    () async {
      final temp = await Directory.systemTemp.createTemp('trailhead-voice');
      addTearDown(() => temp.delete(recursive: true));
      final folder = '${temp.path}/voice';
      final wav = '${temp.path}/sample.wav';
      await Isolate.run(
        () => unpackVoice(
          archive!,
          folder,
          lexicon: Platform.environment['TRAILHEAD_LEXICON'],
        ),
      );
      await Isolate.run(
        () => synthesizeVoice(
          folder,
          spokenSplit(0.5, 361),
          1,
          1.0,
          wav,
          runtimePath: Platform.environment['TRAILHEAD_SHERPA'],
        ),
      );
      expect(await File(wav).length(), greaterThan(24000));
      expect(
        String.fromCharCodes((await File(wav).readAsBytes()).take(4)),
        'RIFF',
      );
    },
    skip: archive == null
        ? 'Set TRAILHEAD_KOKORO to a verified archive'
        : false,
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
