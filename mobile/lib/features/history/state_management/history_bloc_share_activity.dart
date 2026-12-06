import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../domain/history_entity_share_config.dart';
import '../domain/history_repository_share_image.dart';

typedef CreateShareActivityBloc = ShareActivityBloc Function();

sealed class ShareActivityEvent {
  const ShareActivityEvent();
}

final class SharePhotoChanged extends ShareActivityEvent {
  const SharePhotoChanged(this.photo);
  final File? photo;
}

final class ShareAspectRatioChanged extends ShareActivityEvent {
  const ShareAspectRatioChanged(this.aspectRatio);
  final ShareAspectRatio aspectRatio;
}

final class ShareCardBackgroundChanged extends ShareActivityEvent {
  const ShareCardBackgroundChanged(this.background);
  final ShareCardBackground background;
}

final class ShareRouteToggled extends ShareActivityEvent {
  const ShareRouteToggled();
}

final class ShareRouteOnlyToggled extends ShareActivityEvent {
  const ShareRouteOnlyToggled();
}

final class ShareRouteOnlyStatsToggled extends ShareActivityEvent {
  const ShareRouteOnlyStatsToggled();
}

final class ShareRouteOnlyStatIconsToggled extends ShareActivityEvent {
  const ShareRouteOnlyStatIconsToggled();
}

final class ShareDimmingChanged extends ShareActivityEvent {
  const ShareDimmingChanged(this.dimming);
  final double dimming;
}

final class ShareScaleChanged extends ShareActivityEvent {
  const ShareScaleChanged(this.scale);
  final double scale;
}

final class ShareDragStarted extends ShareActivityEvent {
  const ShareDragStarted();
}

final class ShareAlignmentUpdated extends ShareActivityEvent {
  const ShareAlignmentUpdated(this.alignment);
  final Alignment alignment;
}

final class ShareDragEnded extends ShareActivityEvent {
  const ShareDragEnded();
}

final class ShareAlignmentSelected extends ShareActivityEvent {
  const ShareAlignmentSelected(this.alignment);
  final Alignment alignment;
}

final class ShareRouteColorChanged extends ShareActivityEvent {
  const ShareRouteColorChanged(this.color);
  final Color color;
}

final class ShareExportRequested extends ShareActivityEvent {
  const ShareExportRequested({
    required this.pngBytes,
    required this.activityType,
  });

  final Uint8List pngBytes;
  final String activityType;
}

final class ShareErrorCleared extends ShareActivityEvent {
  const ShareErrorCleared();
}

final class ShareActivityState {
  const ShareActivityState({
    this.backgroundPhoto,
    this.aspectRatio = ShareAspectRatio.square,
    this.alignment = Alignment.bottomCenter,
    this.routeColor = const Color(0xFFFF5A3C),
    this.cardBackground = ShareCardBackground.dark,
    this.dimming = 0.25,
    this.overlayScale = 0.85,
    this.showRoute = true,
    this.routeOnly = false,
    this.showRouteOnlyStats = false,
    this.showRouteOnlyStatIcons = true,
    this.isDragging = false,
    this.isExporting = false,
    this.errorMessage,
  });

  final File? backgroundPhoto;
  final ShareAspectRatio aspectRatio;
  final Alignment alignment;
  final Color routeColor;
  final ShareCardBackground cardBackground;
  final double dimming;
  final double overlayScale;
  final bool showRoute;
  final bool routeOnly;
  final bool showRouteOnlyStats;
  final bool showRouteOnlyStatIcons;
  final bool isDragging;
  final bool isExporting;
  final String? errorMessage;

  ShareActivityState copyWith({
    File? backgroundPhoto,
    bool clearPhoto = false,
    ShareAspectRatio? aspectRatio,
    Alignment? alignment,
    Color? routeColor,
    ShareCardBackground? cardBackground,
    double? dimming,
    double? overlayScale,
    bool? showRoute,
    bool? routeOnly,
    bool? showRouteOnlyStats,
    bool? showRouteOnlyStatIcons,
    bool? isDragging,
    bool? isExporting,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ShareActivityState(
      backgroundPhoto: clearPhoto
          ? null
          : (backgroundPhoto ?? this.backgroundPhoto),
      aspectRatio: aspectRatio ?? this.aspectRatio,
      alignment: alignment ?? this.alignment,
      routeColor: routeColor ?? this.routeColor,
      cardBackground: cardBackground ?? this.cardBackground,
      dimming: dimming ?? this.dimming,
      overlayScale: overlayScale ?? this.overlayScale,
      showRoute: showRoute ?? this.showRoute,
      routeOnly: routeOnly ?? this.routeOnly,
      showRouteOnlyStats: showRouteOnlyStats ?? this.showRouteOnlyStats,
      showRouteOnlyStatIcons:
          showRouteOnlyStatIcons ?? this.showRouteOnlyStatIcons,
      isDragging: isDragging ?? this.isDragging,
      isExporting: isExporting ?? this.isExporting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class ShareActivityBloc extends Bloc<ShareActivityEvent, ShareActivityState> {
  ShareActivityBloc(this._repository) : super(const ShareActivityState()) {
    on<SharePhotoChanged>(_onPhotoChanged);
    on<ShareAspectRatioChanged>(
      (e, emit) => emit(state.copyWith(aspectRatio: e.aspectRatio)),
    );
    on<ShareCardBackgroundChanged>(
      (e, emit) => emit(state.copyWith(cardBackground: e.background)),
    );
    on<ShareRouteToggled>((e, emit) {
      final nextShowRoute = !state.showRoute;
      emit(
        state.copyWith(
          showRoute: nextShowRoute,
          routeOnly: nextShowRoute ? state.routeOnly : false,
        ),
      );
    });
    on<ShareRouteOnlyToggled>((e, emit) {
      final nextRouteOnly = !state.routeOnly;
      emit(
        state.copyWith(
          routeOnly: nextRouteOnly,
          showRoute: nextRouteOnly ? true : state.showRoute,
        ),
      );
    });
    on<ShareRouteOnlyStatsToggled>(
      (e, emit) =>
          emit(state.copyWith(showRouteOnlyStats: !state.showRouteOnlyStats)),
    );
    on<ShareRouteOnlyStatIconsToggled>(
      (e, emit) => emit(
        state.copyWith(showRouteOnlyStatIcons: !state.showRouteOnlyStatIcons),
      ),
    );
    on<ShareDimmingChanged>(
      (e, emit) => emit(state.copyWith(dimming: e.dimming)),
    );
    on<ShareScaleChanged>(
      (e, emit) => emit(state.copyWith(overlayScale: e.scale)),
    );
    on<ShareDragStarted>((e, emit) => emit(state.copyWith(isDragging: true)));
    on<ShareAlignmentUpdated>(
      (e, emit) => emit(state.copyWith(alignment: e.alignment)),
    );
    on<ShareDragEnded>((e, emit) => emit(state.copyWith(isDragging: false)));
    on<ShareAlignmentSelected>(
      (e, emit) =>
          emit(state.copyWith(isDragging: false, alignment: e.alignment)),
    );
    on<ShareRouteColorChanged>(
      (e, emit) => emit(state.copyWith(routeColor: e.color)),
    );
    on<ShareExportRequested>(_onExportRequested);
    on<ShareErrorCleared>((e, emit) => emit(state.copyWith(clearError: true)));
  }

  final ShareActivityRepository _repository;

  void _onPhotoChanged(
    SharePhotoChanged event,
    Emitter<ShareActivityState> emit,
  ) {
    emit(
      state.copyWith(
        backgroundPhoto: event.photo,
        clearPhoto: event.photo == null,
      ),
    );
  }

  Future<void> _onExportRequested(
    ShareExportRequested event,
    Emitter<ShareActivityState> emit,
  ) async {
    if (state.isExporting) return;
    emit(state.copyWith(isExporting: true, clearError: true));
    try {
      await _repository.shareImage(
        pngBytes: event.pngBytes,
        activityType: event.activityType,
      );
      emit(state.copyWith(isExporting: false));
    } catch (error) {
      emit(
        state.copyWith(
          isExporting: false,
          errorMessage: 'Failed to share image: $error',
        ),
      );
    }
  }
}
