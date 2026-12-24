import 'package:flutter_test/flutter_test.dart';
import 'package:trailhead_mobile/features/ai/application/voice_coach.dart';
import 'package:trailhead_mobile/features/ai/domain/voice_intent.dart';

void main() {
  group('VoiceIntentRouter.classify', () {
    test('classifies core live metric intents offline', () {
      expect(VoiceIntentRouter.classify("What's my current pace?"), LiveMetricIntent.currentPace);
      expect(VoiceIntentRouter.classify('average pace please'), LiveMetricIntent.averagePace);
      expect(VoiceIntentRouter.classify('How far have I run?'), LiveMetricIntent.distance);
      expect(VoiceIntentRouter.classify('How far left?'), LiveMetricIntent.remainingDistance);
      expect(VoiceIntentRouter.classify('elapsed time'), LiveMetricIntent.elapsedTime);
      expect(VoiceIntentRouter.classify('How many steps?'), LiveMetricIntent.steps);
      expect(VoiceIntentRouter.classify('Tell me my last split'), LiveMetricIntent.lastSplit);
      expect(VoiceIntentRouter.classify('Say that again'), LiveMetricIntent.repeatLast);
      expect(VoiceIntentRouter.classify('mute coaching'), LiveMetricIntent.muteCoaching);
      expect(VoiceIntentRouter.classify('unmute'), LiveMetricIntent.resumeCoaching);
      expect(VoiceIntentRouter.classify('pause workout'), LiveMetricIntent.pauseWorkout);
      expect(VoiceIntentRouter.classify('resume run'), LiveMetricIntent.resumeWorkout);
      expect(VoiceIntentRouter.classify('tell me a joke about bananas'), LiveMetricIntent.unknown);
      expect(VoiceIntentRouter.classify('   '), LiveMetricIntent.unknown);
    });
  });

  group('VoiceCoach.sanitizeForSpeech', () {
    test('strips markdown and expands running units', () {
      expect(
        VoiceCoach.sanitizeForSpeech('**New PR!** 5 km at 4:30 min/km, `12.5 km/h`, 162 bpm'),
        'New personal record! 5 kilometres at 4:30 minutes per kilometre, 12.5 kilometres per hour, 162 beats per minute',
      );
      expect(
        VoiceCoach.sanitizeForSpeech('## _Keep going_  **strong**'),
        'Keep going strong',
      );
    });
  });

  group('CueCooldownGate', () {
    test('enforces per-cue cooldowns using injected clock', () {
      var now = DateTime.utc(2026, 12, 23, 10, 0, 0);
      final gate = CueCooldownGate(clock: () => now);

      expect(gate.tryAcquire('pace', const Duration(seconds: 30)), true);
      expect(gate.tryAcquire('pace', const Duration(seconds: 30)), false);
      expect(gate.canSpeak('distance', const Duration(seconds: 30)), true);

      now = now.add(const Duration(seconds: 29));
      expect(gate.canSpeak('pace', const Duration(seconds: 30)), false);

      now = now.add(const Duration(seconds: 1));
      expect(gate.tryAcquire('pace', const Duration(seconds: 30)), true);

      gate.reset('pace');
      expect(gate.canSpeak('pace', const Duration(seconds: 30)), true);
    });
  });
}
