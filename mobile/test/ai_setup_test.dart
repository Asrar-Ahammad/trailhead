import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trailhead_mobile/core/di/dependency_injection.dart';
import 'package:trailhead_mobile/features/ai/application/local_engine.dart';
import 'package:trailhead_mobile/features/ai/application/voice_coach.dart';
import 'package:trailhead_mobile/features/ai/data/coach_memory.dart';
import 'package:trailhead_mobile/features/ai/data/model_library.dart';
import 'package:trailhead_mobile/features/ai/data/ai_repository_implementation_configuration.dart';
import 'package:trailhead_mobile/shared/state_management/global/ai_config_cubit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trailhead_mobile/features/ai/domain/ai_recommendation.dart';
import 'package:trailhead_mobile/features/ai/presentation/ai_setup.dart';

void main() {
  test('unknown or restricted devices stay on Essential', () {
    const device = {
      'arm64': true,
      'hot': false,
      'low': false,
      'saving': false,
      'total': 8000000000,
      'free': 3000000000,
      'available': 2000000000,
    };
    expect(recommendedTier({}), 'Essential');
    expect(recommendedTier({...device, 'hot': true}), 'Essential');
    expect(recommendedTier({...device, 'free': 2000}), 'Essential');
    expect(recommendedTier({...device, 'free': 700000000}), 'Lite');
    expect(recommendedTier(device), 'Balanced');
  });

  testWidgets(
    'optional setup advances without downloads or implicit permission',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final config = AiConfigCubit(
        AiConfigurationRepositoryImplementation(prefs),
      );
      final library = ModelLibrary(
        prefs,
        LocalEngine(),
        root: Directory.systemTemp,
      );
      final voice = VoiceCoach(library);
      getIt.registerSingleton<VoiceCoach>(voice);
      getIt.registerSingleton<CoachMemory>(CoachMemory(prefs));
      addTearDown(() async {
        await getIt.reset();
        await voice.close();
        await config.close();
        await library.close();
      });
      await tester.pumpWidget(
        BlocProvider.value(
          value: config,
          child: MaterialApp(home: AiSetup(() async => {})),
        ),
      );
      for (final label in [
        'Goals and memory',
        'Choose a model',
        'Workout voice',
        'Review your choices',
      ]) {
        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();
        expect(find.text(label), findsWidgets);
      }
      expect(find.text('Done'), findsOneWidget);
      expect(prefs.getKeys(), isEmpty);
    },
  );
}
