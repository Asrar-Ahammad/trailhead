import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../domain/run_tracking_entity_heading.dart';
import '../domain/run_tracking_repository_heading.dart';
import '../domain/run_tracking_use_case_heading_fusion.dart';

typedef CreateHeadingBloc = HeadingBloc Function();

sealed class HeadingEvent {
  const HeadingEvent();
}

final class StartHeadingTracking extends HeadingEvent {
  const StartHeadingTracking();
}

final class StopHeadingTracking extends HeadingEvent {
  const StopHeadingTracking();
}

final class MapCameraBearingChanged extends HeadingEvent {
  const MapCameraBearingChanged(this.bearingDegrees);

  final double bearingDegrees;
}

final class _HeadingSampleReceived extends HeadingEvent {
  const _HeadingSampleReceived(this.sample);

  final HeadingData sample;
}

final class HeadingState {
  const HeadingState({
    this.userHeadingDegrees = 0.0,
    this.mapCameraBearingDegrees = 0.0,
    this.accuracyDegrees,
    this.isGpsHeading = false,
    this.hasHeading = false,
  });

  final double userHeadingDegrees;
  final double mapCameraBearingDegrees;
  final double? accuracyDegrees;
  final bool isGpsHeading;
  final bool hasHeading;

  /// Rotation relative to the map's current camera bearing (`userHeading - mapBearing`).
  double get pointerRotationDegrees => HeadingFusion.normalizeDegrees(
    userHeadingDegrees - mapCameraBearingDegrees,
  );

  HeadingState copyWith({
    double? userHeadingDegrees,
    double? mapCameraBearingDegrees,
    double? accuracyDegrees,
    bool clearAccuracy = false,
    bool? isGpsHeading,
    bool? hasHeading,
  }) {
    return HeadingState(
      userHeadingDegrees: userHeadingDegrees ?? this.userHeadingDegrees,
      mapCameraBearingDegrees:
          mapCameraBearingDegrees ?? this.mapCameraBearingDegrees,
      accuracyDegrees: clearAccuracy
          ? null
          : (accuracyDegrees ?? this.accuracyDegrees),
      isGpsHeading: isGpsHeading ?? this.isGpsHeading,
      hasHeading: hasHeading ?? this.hasHeading,
    );
  }
}

class HeadingBloc extends Bloc<HeadingEvent, HeadingState> {
  HeadingBloc(this._repository) : super(const HeadingState()) {
    on<StartHeadingTracking>(_onStart);
    on<StopHeadingTracking>((event, emit) => _stop());
    on<MapCameraBearingChanged>(_onBearingChanged);
    on<_HeadingSampleReceived>(_onSample);
  }

  final RunHeadingRepository _repository;
  StreamSubscription<HeadingData>? _subscription;
  bool _closing = false;

  void _onStart(StartHeadingTracking event, Emitter<HeadingState> emit) {
    if (_closing || _subscription != null) return;
    _subscription = _repository.watchHeading().listen(
      (sample) => add(_HeadingSampleReceived(sample)),
      onError: (Object error, StackTrace stackTrace) =>
          addError(error, stackTrace),
    );
  }

  void _onBearingChanged(
    MapCameraBearingChanged event,
    Emitter<HeadingState> emit,
  ) {
    if ((event.bearingDegrees - state.mapCameraBearingDegrees).abs() < 0.1) {
      return;
    }
    emit(state.copyWith(mapCameraBearingDegrees: event.bearingDegrees));
  }

  void _onSample(_HeadingSampleReceived event, Emitter<HeadingState> emit) {
    emit(
      state.copyWith(
        userHeadingDegrees: event.sample.headingDegrees,
        accuracyDegrees: event.sample.accuracyDegrees,
        clearAccuracy: event.sample.accuracyDegrees == null,
        isGpsHeading: event.sample.isGpsHeading,
        hasHeading: true,
      ),
    );
  }

  Future<void> _stop() async {
    final subscription = _subscription;
    _subscription = null;
    await subscription?.cancel();
  }

  @override
  Future<void> close() async {
    _closing = true;
    await _stop();
    return super.close();
  }
}
