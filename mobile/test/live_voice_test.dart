import 'dart:async';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trailhead_mobile/features/ai/application/voice_coach.dart';
import 'package:trailhead_mobile/features/ai/application/local_engine.dart';
import 'package:trailhead_mobile/features/ai/data/model_library.dart';

class SlowVoice extends VoiceCoach {
  SlowVoice(super.library);
  final delayed = Completer<Directory>();
  int stops = 0;
  @override
  Future<Directory> folder() => delayed.future;
  @override
  Future<void> stop() {
    stops++;
    return super.stop();
  }
}

void main() {
  testWidgets(
    'live cue returns control for fallback and invalidates late speech',
    (tester) async {
      SharedPreferences.setMockInitialValues({'ai_voice': true});
      final library = ModelLibrary(
        await SharedPreferences.getInstance(),
        LocalEngine(),
      );
      final voice = SlowVoice(library);
      expect(voice.intervalMinutes, 0);
      await voice.configure(minutes: 5);
      expect(voice.intervalMinutes, 5);
      final pending = voice.speak('Five minutes elapsed.', live: true);
      await tester.pump(const Duration(seconds: 7));
      expect(await pending, false);
      expect(voice.stops, 1);
      voice.delayed.completeError(const FormatException());
      await tester.pump();
      expect(voice.busy, false);
      await voice.configure(active: false);
      expect(voice.intervalMinutes, 0);
      await voice.close();
      await library.close();
    },
  );
}
