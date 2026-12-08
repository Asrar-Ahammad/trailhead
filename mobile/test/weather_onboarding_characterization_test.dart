import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:trailhead_mobile/features/weather/data/weather_response_model_current_conditions.dart';
import 'package:trailhead_mobile/features/weather/domain/weather_repository_current_conditions.dart';
import 'package:trailhead_mobile/features/weather/domain/weather_use_case_pacing.dart';
import 'package:trailhead_mobile/features/weather/state_management/weather_bloc_pacing.dart';
import 'package:trailhead_mobile/features/onboarding/domain/onboarding_use_case_request_permissions.dart';
import 'package:trailhead_mobile/features/onboarding/state_management/onboarding_bloc_setup.dart';

WeatherConditions conditions(double temperature, double wind) =>
    WeatherConditions(
      temperature: temperature,
      windSpeed: wind,
      code: 0,
      isDay: true,
      city: 'Local',
    );

class TestWeatherRepository implements WeatherRepository {
  TestWeatherRepository(this.result);
  final WeatherConditions? result;
  int calls = 0;
  @override
  Future<WeatherConditions?> getCurrentWeather() async {
    calls++;
    return result;
  }
}

void main() {
  test(
    'weather pacing preserves temperature and wind thresholds and miles display',
    () {
      for (final temp in [5.0, 20.0]) {
        final pace = WeatherPacing.forConditions(conditions(temp, 15));
        expect(pace.adjustmentSeconds, 0);
        expect(pace.displayPace(false), '5:30');
        expect(pace.displayPace(true), '8:51');
      }
      final warm = WeatherPacing.forConditions(conditions(25, 20));
      expect(warm.adjustmentSeconds, 35);
      expect(warm.advice, contains('headwinds'));
      expect(
        WeatherPacing.forConditions(conditions(1, 15)).adjustmentSeconds,
        12,
      );
    },
  );

  test('forecast maps alternate code and missing locality', () {
    final forecast = WeatherResponse({
      'temperature': 15,
      'windspeed': 9,
      'weather_code': 61,
      'is_day': 0,
    }, null).toConditions();
    expect(forecast.code, 61);
    expect(forecast.isDay, isFalse);
    expect(forecast.city, 'Unknown');
  });

  test(
    'dashboard loads one forecast and exposes unavailable location',
    () async {
      for (final result in [conditions(22, 12), null]) {
        final repository = TestWeatherRepository(result);
        final bloc = WeatherBloc(repository);
        addTearDown(bloc.close);
        final state = await bloc.stream.firstWhere((state) => !state.isLoading);
        expect(state.hasError, result == null);
        expect(
          state.valueOrNull?.adjustmentSeconds,
          result == null ? null : 10,
        );
        expect(repository.calls, 1);
      }
    },
  );

  test(
    'background location needs its own action after foreground access',
    () async {
      var grantForeground = false;
      var foregroundGranted = false;
      var backgroundGranted = false;
      var backgroundCalls = 0;
      final backgroundResult = Completer<bool>();
      final bloc = OnboardingBloc(
        RequestOnboardingPermissions(
          check: () async =>
              (foreground: foregroundGranted, background: backgroundGranted),
          foreground: () async => foregroundGranted = grantForeground,
          background: () {
            backgroundCalls++;
            return backgroundResult.future;
          },
        ),
        () async {},
      );
      addTearDown(bloc.close);
      final denied = bloc.stream.firstWhere(
        (s) => s == OnboardingStatus.denied,
      );
      bloc.add(OnboardingAction.requestPermissions);
      await denied;
      expect(backgroundCalls, 0);
      grantForeground = true;
      final needsBackground = bloc.stream.firstWhere(
        (s) => s == OnboardingStatus.backgroundRequired,
      );
      bloc.add(OnboardingAction.requestPermissions);
      await needsBackground;
      expect(backgroundCalls, 0);

      final requestingBackground = bloc.stream.firstWhere(
        (s) => s == OnboardingStatus.requestingBackground,
      );
      bloc.add(OnboardingAction.requestBackgroundPermission);
      await requestingBackground;

      final ready = bloc.stream.firstWhere(
        (s) => s == OnboardingStatus.granted,
      );
      backgroundGranted = true;
      backgroundResult.complete(true);
      await ready;
      expect(backgroundCalls, 1);
    },
  );

  test('the guide rechecks permissions without opening a request', () async {
    var granted = false;
    final permissions = RequestOnboardingPermissions(
      check: () async => (foreground: granted, background: granted),
      foreground: () async => fail('Foreground request should be skipped'),
      background: () async => fail('Background request should be skipped'),
    );
    final bloc = OnboardingBloc(permissions, () async {});
    addTearDown(bloc.close);

    final missing = bloc.stream.firstWhere((s) => s == OnboardingStatus.idle);
    bloc.add(OnboardingAction.checkPermissions);
    await missing;

    granted = true;
    final ready = bloc.stream.firstWhere(
      (s) => s == OnboardingStatus.alreadyGranted,
    );
    bloc.add(OnboardingAction.checkPermissions);
    await ready;
    expect(await permissions(forBackground: false), (
      foreground: true,
      background: true,
    ));
    expect(await permissions(forBackground: true), (
      foreground: true,
      background: true,
    ));
  });

  test(
    'finishing during a permission prompt saves once and stays finished',
    () async {
      final foreground = Completer<bool>();
      var saves = 0;
      final bloc = OnboardingBloc(
        RequestOnboardingPermissions(
          check: () async => (foreground: false, background: false),
          foreground: () => foreground.future,
          background: () async => true,
        ),
        () async {
          saves++;
        },
      );
      final requesting = bloc.stream.firstWhere(
        (s) => s == OnboardingStatus.requesting,
      );
      bloc.add(OnboardingAction.requestPermissions);
      await requesting;
      final finished = bloc.stream.firstWhere(
        (s) => s == OnboardingStatus.finished,
      );
      bloc
        ..add(OnboardingAction.finish)
        ..add(OnboardingAction.finish);
      await finished;
      foreground.complete(false);
      await bloc.close();
      expect(saves, 1);
      expect(bloc.state, OnboardingStatus.finished);
    },
  );
}
