import '../../../core/di/dependency_injection.dart';
import '../../../features/ai/application/voice_coach.dart';
import '../../../features/ai/data/nightly_memory_sync.dart';
import '../../../features/run_tracking/application/workout_notification_updates.dart';
import 'package:latlong2/latlong.dart';
import '../../../features/run_tracking/state_management/run_tracking_route_snapshots.dart';
import '../../../features/run_tracking/data/run_tracking_repository_live_session.dart';
import '../../../features/run_tracking/domain/run_tracking_use_case_session_metrics.dart';
import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'haptics_cubit_feedback.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:geolocator/geolocator.dart';
import 'package:pedometer/pedometer.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../../../features/run_tracking/application/location_service_task.dart';
import '../../../features/run_tracking/application/run_format_utils.dart';
import '../../../features/run_tracking/domain/route_elevation_sampler.dart';
import '../../../features/shoes/domain/shoes_use_case_manage_gear.dart';
import '../../../features/run_tracking/application/run_analysis_service.dart';
import '../../../features/run_tracking/data/models/run_isar.dart';
import '../../../features/run_tracking/data/models/run_point_isar.dart';
import '../../../features/run_tracking/domain/run_tracking_use_case_calculations.dart';
import '../../../features/weather/domain/weather_repository_current_conditions.dart';

import '../../../features/run_tracking/state_management/run_tracking_state_live_session.dart';

export '../../../features/run_tracking/state_management/run_tracking_state_live_session.dart';

class RunTrackerCubit extends Cubit<RunTrackerState> with WidgetsBindingObserver {
  final VoiceCoach voice;
  final FlutterTts _flutterTts = FlutterTts();
  final LiveSessionRepository _sessions;
  final SharedPreferences _preferences;
  final ShoeService _shoeService;
  final WeatherRepository _weatherRepository;
  final RunAnalysisService _analysisService;
  final HapticsCubit _haptics;

  // Live tracking resources
  Timer? _runTimer;
  StreamSubscription<Position>? _locationSubscription;
  StreamSubscription<int>? _stepSubscription;

  Position? _lastPosition;
  Position? _previousPosition;
  int _pointSequence = 0;
  double _distanceM = 0.0;
  int _durationS = 0;
  int _currentSteps = 0;
  final _committed = StreamController<RouteAppend>.broadcast();
  Stream<RouteAppend> get committedPoints => _committed.stream;
  Future<void> _pointWrites = Future.value();
  DateTime? _lastRecordedAt;
  bool _changingWorkout = false;
  late final Future<void> _recovery;
  bool _checkingSteps = false;

  int _currentCadence = 0;
  int _cadenceWindowSteps = 0;
  DateTime? _cadenceWindowStart;

  var _elevation = RouteElevationSampler();

  double? _weightKg;
  double _audioCueFrequency = 1.0;
  int _lastSplitIndex = 0;
  int _lastSplitTimeS = 0;
  double _lastSplitDistanceM = 0.0;

  RunTrackerCubit({
    required this.voice,
    required LiveSessionRepository sessions,
    required SharedPreferences preferences,
    required ShoeService shoeService,
    required WeatherRepository weatherRepository,
    required RunAnalysisService analysisService,
    required HapticsCubit haptics,
  }) : _sessions = sessions,
       _preferences = preferences,
       _shoeService = shoeService,
       _weatherRepository = weatherRepository,
       _analysisService = analysisService,
       _haptics = haptics,
       super(RunTrackerState(status: 'idle', permissionsChecked: true)) {
    WidgetsBinding.instance.addObserver(this);
    _checkPermissionsSilently();
    _recovery = _recoverOrphanedRuns();
    unawaited(_ensureStepStream());
    unawaited(_syncBackgroundService());
    _initTts();
    _initDefaultShoe();
  }

  Future<void> _initDefaultShoe() async {
    try {
      final shoeService = _shoeService;
      final activeShoes = await shoeService.getActiveShoes();
      if (activeShoes.isNotEmpty) {
        final prefs = _preferences;
        final lastShoeId = prefs.getString('last_selected_shoe_id');
        if (lastShoeId != null &&
            activeShoes.any((s) => s.clientShoeId == lastShoeId)) {
          emit(state.copyWith(selectedShoeId: lastShoeId));
        } else {
          emit(state.copyWith(selectedShoeId: activeShoes.first.clientShoeId));
        }
      }
    } catch (e) {
      debugPrint('[RUN_TRACKER] Failed to init default shoe: $e');
    }
  }

  void _initTts() {
    _flutterTts.setLanguage("en-US");
    _flutterTts.setSpeechRate(VoiceCoach.systemTtsRate(voice.speed));
    _flutterTts.setVolume(1.0);
    _flutterTts.setPitch(1.0);
  }

  int _cueRevision = 0;

  void _stopWorkoutVoice() {
    _cueRevision++;
    unawaited(voice.stop().catchError((Object _) {}));
    unawaited(_flutterTts.stop().then<void>((_) {}, onError: (Object _) {}));
  }

  Future<void> _handleSplitReached(double distance, int paceSPerKm) async {
    unawaited(_haptics.heavyImpact());
    if (voice.intervalMinutes != 0) return;
    await _announce(spokenSplit(distance, paceSPerKm));
  }

  Future<void> _announce(String phrase) async {
    if (!(_preferences.getBool('audio_cues_enabled') ?? true)) return;

    final revision = ++_cueRevision;
    final watch = Stopwatch()..start();
    try {
      if (voice.enabled) {
        if (await voice.speak(phrase, live: true)) return;
        if (!voice.enabled || voice.volume == 0) return;
      }
      if (revision != _cueRevision ||
          state.status != 'running' ||
          watch.elapsed.inSeconds >= 8 ||
          !(_preferences.getBool('audio_cues_enabled') ?? true)) {
        return;
      }
      await _flutterTts.setSpeechRate(VoiceCoach.systemTtsRate(voice.speed));
      await _flutterTts.speak(phrase);
    } catch (_) {
      // Audio failures must never interrupt tracking.
    }
  }

  Future<void> _checkPermissionsSilently() async {
    try {
      final hasLocation = await Geolocator.checkPermission();
      final isGranted =
          hasLocation == LocationPermission.always ||
          hasLocation == LocationPermission.whileInUse;

      emit(
        state.copyWith(permissionsGranted: isGranted, permissionsChecked: true),
      );

      if (isGranted) {
        fetchInitialLocation();
      }
    } catch (e) {
      debugPrint('[PERMISSIONS] Error checking permissions: $e');
      emit(state.copyWith(permissionsChecked: true));
    }
  }

  Future<void> recheckPermissions() => _checkPermissionsSilently();

  Future<void>? _forcedFix;

  Future<void> fetchInitialLocation({bool force = false}) {
    // Tab selection and the first map frame can request the same fix.
    if (_forcedFix != null) return _forcedFix!;
    if (!force) return _fetchInitialLocation(force: false);
    return _forcedFix = _fetchInitialLocation(force: true).whenComplete(() {
      _forcedFix = null;
    });
  }

  Future<void> _fetchInitialLocation({required bool force}) async {
    final isRunning = state.status == 'running';
    if (isRunning && !force) return;

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        debugPrint('[GPS] Location service is disabled on device');
        return;
      }

      final perm = await Geolocator.checkPermission();
      final granted =
          perm == LocationPermission.whileInUse ||
          perm == LocationPermission.always;
      if (!granted) return;

      if (!force && state.initialPosition != null) return;

      final last = await Geolocator.getLastKnownPosition();
      if (last != null && !isClosed) {
        emit(state.copyWith(initialPosition: last));
        Geolocator.getCurrentPosition(
              locationSettings: const LocationSettings(
                accuracy: LocationAccuracy.high,
                timeLimit: Duration(seconds: 20),
              ),
            )
            .then((p) {
              if (!isClosed) {
                emit(state.copyWith(initialPosition: p));
              }
            })
            .catchError((e) {
              debugPrint('[GPS] High-accuracy upgrade failed: $e');
            });
        return;
      }

      try {
        final lowFix = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.low,
            timeLimit: Duration(seconds: 6),
          ),
        );
        if (!isClosed) {
          emit(state.copyWith(initialPosition: lowFix));
        }
      } catch (e) {
        debugPrint('[GPS] Low-accuracy fix failed: $e');
        try {
          final fallback = await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.lowest,
              timeLimit: Duration(seconds: 5),
            ),
          );
          if (!isClosed) {
            emit(state.copyWith(initialPosition: fallback));
          }
        } catch (_) {}
      }

      if (state.initialPosition != null) {
        Geolocator.getCurrentPosition(
              locationSettings: const LocationSettings(
                accuracy: LocationAccuracy.high,
                timeLimit: Duration(seconds: 20),
              ),
            )
            .then((p) {
              if (!isClosed) {
                emit(state.copyWith(initialPosition: p));
              }
            })
            .catchError((e) {
              debugPrint('[GPS] High-accuracy upgrade failed: $e');
            });
      }
    } catch (e) {
      debugPrint('[GPS] fetchInitialLocation unexpected error: $e');
    }
  }

  Future<bool> requestForegroundPermission() async {
    await Permission.notification.request();
    await Permission.activityRecognition.request();

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    } else if (permission == LocationPermission.deniedForever) {
      await openAppSettings();
      permission = await Geolocator.checkPermission();
    }
    final granted =
        permission == LocationPermission.always ||
        permission == LocationPermission.whileInUse;

    Position? pos = state.initialPosition;
    if (granted && pos == null) {
      try {
        pos = await Geolocator.getLastKnownPosition();
        if (pos == null) {
          Geolocator.getCurrentPosition(
                locationSettings: const LocationSettings(
                  accuracy: LocationAccuracy.low,
                  timeLimit: Duration(seconds: 3),
                ),
              )
              .then((p) {
                emit(state.copyWith(initialPosition: p));
              })
              .catchError((_) {});
        } else {
        }
      } catch (_) {}
    }

    emit(state.copyWith(permissionsGranted: granted, initialPosition: pos));
    return granted;
  }

  Future<bool> requestBackgroundPermission() async {
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.whileInUse) {
      await Permission.locationAlways.request();
      permission = await Geolocator.checkPermission();
    }
    final granted = permission == LocationPermission.always;

    Position? pos = state.initialPosition;
    if (granted && pos == null) {
      try {
        pos = await Geolocator.getLastKnownPosition();
        if (pos == null) {
          Geolocator.getCurrentPosition(
                locationSettings: const LocationSettings(
                  accuracy: LocationAccuracy.low,
                  timeLimit: Duration(seconds: 3),
                ),
              )
              .then((p) {
                emit(state.copyWith(initialPosition: p));
              })
              .catchError((_) {});
        }
      } catch (_) {}
    }

    emit(state.copyWith(permissionsGranted: granted, initialPosition: pos));
    return granted;
  }

  Future<void> _recoverOrphanedRuns() async {
    final orphanedRuns = await _sessions.unfinished();

    if (orphanedRuns.isNotEmpty) {
      final activeRun = orphanedRuns.last;
      _durationS = activeRun.durationS ?? 0;
      _distanceM = activeRun.distanceM ?? 0.0;
      _audioCueFrequency = _preferences.getDouble('audio_cue_frequency') == 0.5 ? 0.5 : 1.0;
      _lastSplitIndex = (_distanceM / (1000 * _audioCueFrequency)).floor();
      _lastSplitTimeS = _durationS;
      _lastSplitDistanceM = _distanceM;
      _elevation.gain = activeRun.elevationGainM ?? 0.0;
      if (activeRun.clientRunId case final id?) {
        _pointSequence = await _sessions.lastSequence(id);
        _lastRecordedAt = await _sessions.lastPointTime(id);
      }
      _weightKg = _preferences.getDouble('user_weight_kg');
      _currentSteps = activeRun.stepCount ?? 0;

      emit(
        state.copyWith(
          status: activeRun.status,
          clientRunId: activeRun.clientRunId,
          distanceM: _distanceM,
          durationS: _durationS,
          stepCount: _currentSteps,
          activityType: activeRun.activityType ?? 'run',
          selectedShoeId: activeRun.clientShoeId,
        ),
      );

      if (activeRun.status == 'running') {
        _startTimerAndStreams();
      }
      unawaited(_syncBackgroundService());

      if (orphanedRuns.length > 1) {
        await _sessions.finalizeOrphans(
          orphanedRuns.take(orphanedRuns.length - 1),
          DateTime.now(),
        );
      }
    }
  }

  void setTargetPace(int? paceS) {
    emit(
      RunTrackerState(
        status: state.status,
        clientRunId: state.clientRunId,
        distanceM: state.distanceM,
        durationS: state.durationS,
        stepCount: state.stepCount,
        stepsAvailable: state.stepsAvailable,
        gpsWeak: state.gpsWeak,
        permissionsGranted: state.permissionsGranted,
        permissionsChecked: state.permissionsChecked,
        targetPaceSPerKm: paceS,
        currentSplitPaceSPerKm: state.currentSplitPaceSPerKm,
        initialPosition: state.initialPosition,
        activityType: state.activityType,
      ),
    );
  }

  void updateInitialPosition(Position pos) {
    emit(state.copyWith(initialPosition: pos));
  }

  void setActivityType(String type) {
    emit(state.copyWith(activityType: type));
  }

  void setSelectedShoe(String? shoeId) async {
    if (shoeId == null) {
      emit(state.copyWith(clearSelectedShoe: true));
    } else {
      emit(state.copyWith(selectedShoeId: shoeId));
    }
    try {
      final prefs = _preferences;
      if (shoeId != null) {
        await prefs.setString('last_selected_shoe_id', shoeId);
      } else {
        await prefs.remove('last_selected_shoe_id');
      }
    } catch (e) {
      debugPrint('[RUN_TRACKER] Failed to save selected shoe: $e');
    }
  }

  Future<void> startRun() async {
    if (_changingWorkout || state.status != 'idle') return;
    _changingWorkout = true;
    try {
      await _recovery;
      if (state.status == 'idle') await _startNewRun();
    } finally {
      _changingWorkout = false;
    }
  }

  Future<void> _startNewRun() async {
    _stopWorkoutVoice();
    _analysisService.library.prioritizeWorkout();
    voice.cancelInstall();
    try {
      final notifStatus = await Permission.notification.status;
      if (!notifStatus.isGranted) {
        await Permission.notification.request();
      }
    } catch (_) {}

    final prefs = _preferences;
    await _ensureStepStream(requestPermission: true);
    _audioCueFrequency = prefs.getDouble('audio_cue_frequency') ?? 1.0;
    _weightKg = prefs.getDouble('user_weight_kg');

    final String clientRunId = const Uuid().v4();
    final DateTime now = DateTime.now();
    final activityType = state.activityType;
    final selectedShoeId = state.selectedShoeId;

    _durationS = 0;
    _distanceM = 0.0;
    _elevation = RouteElevationSampler();
    _currentCadence = 0;
    _currentSteps = 0;
    _pointSequence = 0;
    _lastSplitIndex = 0;
    _lastSplitTimeS = 0;
    _lastSplitDistanceM = 0.0;
    _lastPosition = null;
    _previousPosition = null;
    _lastRecordedAt = now;

    final newRun = RunIsar()
      ..clientRunId = clientRunId
      ..startTime = now
      ..status = 'running'
      ..activityType = activityType
      ..clientShoeId = selectedShoeId
      ..distanceM = 0.0
      ..durationS = 0;
    try {
      await _sessions.save(newRun);
    } catch (error) {
      debugPrint('[START_RUN] Isar write error: $error');
      return;
    }

    emit(
      RunTrackerState(
        status: 'running',
        clientRunId: clientRunId,
        distanceM: 0.0,
        durationS: 0,
        stepCount: 0,
        stepsAvailable: state.stepsAvailable,
        permissionsGranted: state.permissionsGranted,
        initialPosition: state.initialPosition,
        targetPaceSPerKm: state.targetPaceSPerKm,
        activityType: activityType,
        selectedShoeId: selectedShoeId,
      ),
    );

    _startTimerAndStreams();
    unawaited(_syncBackgroundService());

    // Fetch weather in background
    Future.microtask(() async {
      try {
        final weatherRepo = _weatherRepository;
        final weatherData = await weatherRepo.getCurrentWeather();
        if (weatherData != null) {
          await _sessions.saveWeather(
            clientRunId,
            weatherData.temperature,
            weatherData.code.toDouble(),
          );
        }
      } catch (_) {}
    });
  }

  void _startTimerAndStreams() {
    // 1-second live run timer
    _runTimer?.cancel();
    _cadenceWindowStart = DateTime.now();
    _cadenceWindowSteps = _currentSteps;

    _runTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (state.status == 'running') {
        _durationS++;
        if (_durationS % 300 == 0) {
          final update = timedUpdate(_durationS, _distanceM, voice.intervalMinutes);
          if (update != null) unawaited(_announce(update));
        }

        // Rolling cadence check
        final now = DateTime.now();
        _cadenceWindowStart ??= now;
        final windowSeconds = now.difference(_cadenceWindowStart!).inSeconds;
        if (windowSeconds >= 5) {
          final deltaSteps = _currentSteps - _cadenceWindowSteps;
          final computed = ((deltaSteps / windowSeconds) * 60).round();
          _currentCadence = (computed >= 20 && computed <= 300) ? computed : 0;
          _cadenceWindowSteps = _currentSteps;
          _cadenceWindowStart = now;
        }

        final calories = _metrics.calories?.toInt() ?? 0;

        emit(
          state.copyWith(
            durationS: _durationS,
            caloriesKcal: calories,
            currentCadence: _currentCadence,
          ),
        );

        _updateForegroundNotification();

        if (_durationS % 5 == 0) {
          _persistRunMetadata();
        }
      }
    });

    // Start GPS stream
    _locationSubscription?.cancel();
    final LocationSettings locationSettings = Platform.isIOS
        ? AppleSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 2,
            pauseLocationUpdatesAutomatically: false,
            activityType: ActivityType.fitness,
            allowBackgroundLocationUpdates: true,
            showBackgroundLocationIndicator: true,
          )
        : AndroidSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 2,
            intervalDuration: const Duration(seconds: 1),
          );

    _locationSubscription =
        Geolocator.getPositionStream(locationSettings: locationSettings).listen(
          _handleLocationUpdate,
          onError: (e) {
            debugPrint('[GPS_STREAM] Error: $e');
          },
        );

  }

  void _handleLocationUpdate(Position position) {
    if (state.clientRunId == null) return;
    final lastRecordedAt = _lastRecordedAt;
    if (lastRecordedAt != null && !position.timestamp.isAfter(lastRecordedAt)) {
      return;
    }

    if (state.status != 'running') {
      emit(state.copyWith(initialPosition: position));
      return;
    }

    final poorAccuracy = !TrackingCalcs.usableGpsAccuracy(position.accuracy);
    if (state.gpsWeak != poorAccuracy) {
      emit(state.copyWith(gpsWeak: poorAccuracy));
    }
    if (poorAccuracy) return;

    final anchor = _lastPosition;
    if (anchor == null) {
      _lastPosition = position;
      _lastRecordedAt = position.timestamp;
      emit(state.copyWith(initialPosition: position));
      return;
    }

    final distance = TrackingCalcs.calculateDistance(
      anchor.latitude,
      anchor.longitude,
      position.latitude,
      position.longitude,
    );
    final elapsedSeconds =
        position.timestamp.difference(anchor.timestamp).inMilliseconds / 1000;
    if (_pointSequence == 0) {
      final confirmedStrict = TrackingCalcs.confirmsMovement(
        distanceM: distance,
        elapsedSeconds: elapsedSeconds,
        previousAccuracyM: anchor.accuracy,
        accuracyM: position.accuracy,
      );
      final fastStartThreshold = max(
        8.0,
        min(anchor.accuracy, position.accuracy) * 0.9,
      );
      final confirmedFastStart =
          elapsedSeconds > 0 &&
          distance >= fastStartThreshold &&
          !TrackingCalcs.isGpsJump(distance, elapsedSeconds, position.accuracy);
      if (!confirmedStrict && !confirmedFastStart) {
        // Replace a coarse initial anchor when GPS accuracy meaningfully improves
        // so the first polyline segment isn't delayed by the old error radius.
        if (position.accuracy + 2.0 < anchor.accuracy) {
          _lastPosition = position;
          _lastRecordedAt = position.timestamp;
          emit(state.copyWith(initialPosition: position));
        }
        return;
      }
      // Keep the initial fix off the saved route until travel is confirmed.
      _recordPoint(anchor, speed: 0);
      _previousPosition = anchor;
    } else {
      double? bearingChangeDeg;
      final prev = _previousPosition;
      if (prev != null) {
        final prevBearing = TrackingCalcs.calculateBearing(
          prev.latitude,
          prev.longitude,
          anchor.latitude,
          anchor.longitude,
        );
        final currBearing = TrackingCalcs.calculateBearing(
          anchor.latitude,
          anchor.longitude,
          position.latitude,
          position.longitude,
        );
        bearingChangeDeg = TrackingCalcs.bearingDelta(prevBearing, currBearing);
      }
      if (!TrackingCalcs.confirmsRoutePoint(
        distanceM: distance,
        elapsedSeconds: elapsedSeconds,
        accuracyM: position.accuracy,
        bearingChangeDeg: bearingChangeDeg,
      )) {
        return;
      }
      _previousPosition = anchor;
    }

    _distanceM += distance;
    _lastPosition = position;
    _lastRecordedAt = position.timestamp;
    _recordPoint(position, speed: distance / elapsedSeconds);

    final currentSplitIndex = (_distanceM / (1000 * _audioCueFrequency)).floor();
    if (currentSplitIndex > _lastSplitIndex) {
      final splitTimeS = _durationS - _lastSplitTimeS;
      final splitDistanceKm = (_distanceM - _lastSplitDistanceM) / 1000;
      _handleSplitReached(
        currentSplitIndex * _audioCueFrequency,
        (splitTimeS / splitDistanceKm).round(),
      );
      _lastSplitIndex = currentSplitIndex;
      _lastSplitTimeS = _durationS;
      _lastSplitDistanceM = _distanceM;
    }

    final splitDistance = _distanceM - _lastSplitDistanceM;
    final splitDuration = _durationS - _lastSplitTimeS;
    final currentSplitPace = TrackingCalcs.canCalculatePace(splitDistance) &&
            splitDuration > 0
        ? (splitDuration * 1000 / splitDistance).round()
        : null;

    emit(
      state.copyWith(
        distanceM: _distanceM,
        initialPosition: position,
        currentSplitPaceSPerKm: currentSplitPace,
        caloriesKcal: _metrics.calories?.toInt() ?? 0,
      ),
    );

    _updateForegroundNotification();
  }

  void _recordPoint(Position position, {required double speed}) {
    final point = RunPointIsar()
      ..clientRunId = state.clientRunId
      ..lat = position.latitude
      ..lng = position.longitude
      ..elevation = _elevation.sample(_distanceM, position.altitude)
      ..timestamp = position.timestamp
      ..accuracy = position.accuracy
      ..speed = speed
      ..cadence = _currentCadence
      ..sequence = ++_pointSequence;
    _pointWrites = _pointWrites.then((_) async {
      try {
        await _sessions.addPoint(point);
        if (!_committed.isClosed && point.clientRunId != null &&
            position.latitude.abs() <= 90 && position.longitude.abs() <= 180) {
          _committed.add((
            runId: point.clientRunId!,
            sequence: point.sequence,
            point: LatLng(position.latitude, position.longitude),
          ));
        }
      } catch (error) {
        debugPrint('[RECORD_POINT] $error');
      }
    });
  }

  Future<void> _stopStepStream() async {
    final sub = _stepSubscription;
    _stepSubscription = null;
    if (sub != null) {
      await sub.cancel();
    }
  }

  Future<void> _ensureStepStream({bool requestPermission = false}) async {
    if (requestPermission && !state.stepsAvailable && _stepSubscription != null) {
      await _stepSubscription?.cancel();
      _stepSubscription = null;
    }
    if (_stepSubscription != null || _checkingSteps || isClosed) return;
    _checkingSteps = true;
    try {
      if (Platform.isAndroid) {
        final permission = requestPermission
            ? await Permission.activityRecognition.request()
            : await Permission.activityRecognition.status;
        if (isClosed) return;
        if (!permission.isGranted) {
          emit(state.copyWith(stepsAvailable: false));
          return;
        }
      }
      int? previous;
      final deltas = Platform.isAndroid
          ? const EventChannel('trailhead/steps').receiveBroadcastStream().cast<int>()
          : Pedometer.stepCountStream.map((event) {
              final last = previous;
              previous = event.steps;
              return last == null ? 0 : max(0, event.steps - last);
            });
      _stepSubscription = deltas.listen(
        _handleStepDelta,
        onError: (Object error) {
          debugPrint('[PEDOMETER] $error');
          unawaited(_stepSubscription?.cancel());
          _stepSubscription = null;
          if (!isClosed) emit(state.copyWith(stepsAvailable: false));
        },
      );
      emit(state.copyWith(stepsAvailable: true));
    } finally {
      _checkingSteps = false;
    }
  }

  void _handleStepDelta(int delta) {
    if (delta == 0 || isClosed) return;
    if (state.status == 'running') {
      _currentSteps += delta;
      emit(state.copyWith(stepCount: _currentSteps));
    } else if (state.status == 'idle') {
      unawaited(_persistDailySteps(delta));
    }
  }

  Future<void> _persistDailySteps(int deltaSteps) async {
    try {
      await _sessions.addDailySteps(
        DateTime.now(),
        deltaSteps,
      );
    } catch (_) {}
  }

  SessionMetrics get _metrics => SessionMetrics(
    distance: _distanceM,
    duration: _durationS,
    steps: _currentSteps,
    elevation: _elevation.gain,
    weight: _weightKg,
  );

  void _persistRunMetadata() async {
    final id = state.clientRunId;
    if (id == null) return;
    try {
      await _sessions.saveProgress(id, _metrics);
    } catch (_) {}
  }

  WorkoutNotificationUpdates? _notifications;

  static Future<bool> _sendNotification(WorkoutNotification content) async {
    final result = await FlutterForegroundTask.updateService(
      notificationTitle: content.title,
      notificationText: content.text,
    );
    return result is! ServiceRequestFailure;
  }

  void _updateForegroundNotification() {
    if (_backgroundMode != 'workout') return;
    try {
      final double distanceKm = _distanceM / 1000.0;
      final String distStr = distanceKm.toStringAsFixed(2);
      final paceStr = RunFormatUtils.formatPace(_distanceM, _durationS, false);
      final int hours = _durationS ~/ 3600;
      final int mins = (_durationS % 3600) ~/ 60;
      final int secs = _durationS % 60;
      final String durationStr = hours > 0
          ? '$hours:${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}'
          : '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';

      final activity = state.activityType == 'walk' ? 'Walk' : 'Run';
      _notifications?.update((
        title: state.status == 'paused'
            ? '$activity paused'
            : '$activity in progress',
        text: '$distStr km • $paceStr /km • $durationStr',
      ));
    } catch (_) {}
  }

  Future<void> pauseRun() async {
    _stopWorkoutVoice();
    if (state.status != 'running' || _changingWorkout) return;

    emit(state.copyWith(status: 'paused'));
    _updateForegroundNotification();

    final clientRunId = state.clientRunId;
    Future.microtask(() async {
      try {
        await _sessions.setStatus(
          clientRunId,
          'paused',
          duration: _durationS,
          distance: _distanceM,
        );
      } catch (e) {
        debugPrint('[PAUSE_RUN] Isar write error: $e');
      }
    });
  }

  Future<void> resumeRun() async {
    if (state.status != 'paused' || _changingWorkout) return;

    _lastPosition = null;
    _previousPosition = null;
    _lastRecordedAt = DateTime.now();
    emit(state.copyWith(status: 'running'));
    if (_runTimer == null) _startTimerAndStreams();
    _updateForegroundNotification();

    final clientRunId = state.clientRunId;
    Future.microtask(() async {
      try {
        await _sessions.setStatus(clientRunId, 'running');
      } catch (e) {
        debugPrint('[RESUME_RUN] Isar write error: $e');
      }
    });
  }

  Future<RunIsar?> stopRun() async {
    _stopWorkoutVoice();
    debugPrint(
      '[STOP_RUN] Called. state.status=${state.status}, clientRunId=${state.clientRunId}',
    );
    if (_changingWorkout ||
        (state.status != 'running' && state.status != 'paused')) {
      debugPrint(
        '[STOP_RUN] EARLY RETURN - status is ${state.status}, not running or paused',
      );
      return null;
    }

    _changingWorkout = true;
    RunIsar? activeRun;
    try {
      await _stopRecording();
      activeRun = await _sessions.complete(
        state.clientRunId,
        _metrics,
        DateTime.now(),
        state.selectedShoeId,
      );
    } catch (_) {
      if (state.status == 'running') _startTimerAndStreams();
      rethrow;
    } finally {
      _changingWorkout = false;
    }

    emit(
      RunTrackerState(
        status: 'idle',
        activityType: state.activityType,
        stepsAvailable: state.stepsAvailable,
        permissionsGranted: state.permissionsGranted,
        initialPosition: state.initialPosition,
        targetPaceSPerKm: state.targetPaceSPerKm,
        selectedShoeId: state.selectedShoeId,
      ),
    );

    unawaited(_syncBackgroundService());
    _initDefaultShoe();

    final completedRun = activeRun;
    if (completedRun != null) {
      Future.microtask(() async {
        try {
          final analysisService = _analysisService;
          await analysisService.refreshPerformanceSummary();
          if (getIt.isRegistered<NightlyMemorySync>()) {
            unawaited(getIt<NightlyMemorySync>().refreshNow());
          }
          unawaited(analysisService.notifyMilestone(completedRun));
          if (!analysisService.automatic) return;
          await analysisService.generateAnalysisForRun(completedRun);
        } catch (e) {
          debugPrint('[STOP_RUN] AI Analysis background error: $e');
        }
      });
    }

    _refreshLocationAfterRun();
    debugPrint('[STOP_RUN] Returning activeRun: ${activeRun?.clientRunId}');
    return activeRun;
  }

  Future<void> discardRun() async {
    _stopWorkoutVoice();
    if (_changingWorkout || state.clientRunId == null) return;

    final clientRunId = state.clientRunId!;
    _changingWorkout = true;
    try {
      await _stopRecording();
      await _sessions.discard(clientRunId);
    } catch (_) {
      if (state.status == 'running') _startTimerAndStreams();
      rethrow;
    } finally {
      _changingWorkout = false;
    }

    emit(
      RunTrackerState(
        status: 'idle',
        activityType: state.activityType,
        stepsAvailable: state.stepsAvailable,
        permissionsGranted: state.permissionsGranted,
        initialPosition: state.initialPosition,
        targetPaceSPerKm: state.targetPaceSPerKm,
      ),
    );

    _initDefaultShoe();

    unawaited(_syncBackgroundService());

    _refreshLocationAfterRun();
  }

  void _refreshLocationAfterRun() async {
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 5),
        ),
      );
      if (state.status == 'idle') {
        emit(state.copyWith(initialPosition: pos));
      }
    } catch (_) {}
  }

  Future<void> _stopRecording() async {
    _runTimer?.cancel();
    _runTimer = null;
    await _locationSubscription?.cancel();
    _locationSubscription = null;
    await _pointWrites;
  }

  String? _backgroundMode;
  Future<void> _serviceChanges = Future.value();

  bool get _backgroundStepTrackingEnabled =>
      _preferences.getBool('background_step_tracking_enabled') ?? true;

  void setBackgroundStepTrackingEnabled(bool enabled) {
    if (isClosed) return;
    if (enabled) {
      unawaited(_ensureStepStream());
    } else if (state.clientRunId == null &&
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      unawaited(_stopStepStream());
    }
    unawaited(_syncBackgroundService());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    if (lifecycle == AppLifecycleState.resumed) {
      unawaited(_ensureStepStream());
    } else if (state.clientRunId == null && !_backgroundStepTrackingEnabled) {
      unawaited(_stopStepStream());
    }
    unawaited(_syncBackgroundService());
  }

  Future<void> _syncBackgroundService() {
    if (!Platform.isAndroid) return Future.value();
    _serviceChanges = _serviceChanges.then((_) async {
      try {
        final lifecycle = WidgetsBinding.instance.lifecycleState;
        final tracking = state.clientRunId != null;
        final mode = lifecycle == null ||
                lifecycle == AppLifecycleState.resumed ||
                lifecycle == AppLifecycleState.detached
            ? null
            : tracking
                ? 'workout'
                : (_backgroundStepTrackingEnabled && _stepSubscription != null)
                    ? 'steps'
                    : null;
        final running = await FlutterForegroundTask.isRunningService;
        if (running && mode != null && mode == _backgroundMode) return;
        _notifications?.close();
        _notifications = null;
        if (running) await FlutterForegroundTask.stopService();
        _backgroundMode = null;
        if (mode == null || WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) return;
        FlutterForegroundTask.init(
          androidNotificationOptions: AndroidNotificationOptions(
            channelId: 'trailhead_background_tracking',
            channelName: 'Background Tracking',
            channelDescription: 'Activity and steps while Trailhead is in the background.',
            channelImportance: NotificationChannelImportance.LOW,
            priority: NotificationPriority.LOW,
          ),
          iosNotificationOptions: const IOSNotificationOptions(
            showNotification: false, playSound: false,
          ),
          foregroundTaskOptions: ForegroundTaskOptions(
            eventAction: ForegroundTaskEventAction.nothing(),
            autoRunOnBoot: false,
            allowWakeLock: true,
          ),
        );
        final result = await FlutterForegroundTask.startService(
          serviceTypes: [
            if (tracking) ForegroundServiceTypes.location,
            if (!tracking || _stepSubscription != null) ForegroundServiceTypes.health,
          ],
          notificationTitle: 'Trailhead',
          notificationText: tracking ? 'Recording your workout' : 'Counting steps',
          callback: startCallback,
        );
        if (result is ServiceRequestFailure) {
          debugPrint('[BACKGROUND_TRACKING] ${result.error}');
          return;
        }
        _backgroundMode = mode;
        if (tracking) {
          _notifications = WorkoutNotificationUpdates(_sendNotification);
        }
        _updateForegroundNotification();
      } catch (error) {
        debugPrint('[BACKGROUND_TRACKING] $error');
      }
    });
    return _serviceChanges;
  }

  @override
  Future<void> close() async {
    _notifications?.close();
    WidgetsBinding.instance.removeObserver(this);
    _runTimer?.cancel();
    await _locationSubscription?.cancel();
    await _stepSubscription?.cancel();
    await _committed.close();
    await super.close();
  }
}
