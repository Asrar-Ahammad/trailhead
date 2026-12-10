import 'package:flutter_bloc/flutter_bloc.dart';
import '../domain/onboarding_use_case_request_permissions.dart';

typedef CreateOnboardingBloc = OnboardingBloc Function();

enum OnboardingAction {
  checkPermissions,
  requestPermissions,
  requestBackgroundPermission,
  finish,
}

enum OnboardingStatus {
  idle,
  checkingPermissions,
  alreadyGranted,
  backgroundRequired,
  requesting,
  requestingBackground,
  granted,
  denied,
  saving,
  finished,
  saveFailed,
}

class OnboardingBloc extends Bloc<OnboardingAction, OnboardingStatus> {
  OnboardingBloc(this.permissions, this.complete)
    : super(OnboardingStatus.idle) {
    on<OnboardingAction>((action, emit) async {
      if (state == OnboardingStatus.saving ||
          state == OnboardingStatus.finished)
        return;
      if (action == OnboardingAction.finish) {
        emit(OnboardingStatus.saving);
        try {
          await complete();
          emit(OnboardingStatus.finished);
        } catch (_) {
          emit(OnboardingStatus.saveFailed);
        }
        return;
      }
      if (state == OnboardingStatus.requesting ||
          state == OnboardingStatus.requestingBackground ||
          state == OnboardingStatus.checkingPermissions) {
        return;
      }
      final forBackground =
          action == OnboardingAction.requestBackgroundPermission;
      final checking = action == OnboardingAction.checkPermissions;
      final pending = switch (action) {
        OnboardingAction.checkPermissions =>
          OnboardingStatus.checkingPermissions,
        OnboardingAction.requestBackgroundPermission =>
          OnboardingStatus.requestingBackground,
        _ => OnboardingStatus.requesting,
      };
      emit(pending);
      OnboardingPermissionAccess access = (
        foreground: false,
        background: false,
      );
      try {
        access = await (checking
            ? permissions.check()
            : permissions(forBackground: forBackground));
      } catch (_) {
        // The user can retry or finish the tour without permissions.
      }
      if (state == pending) {
        emit(switch (access) {
          (foreground: true, background: true) =>
            checking
                ? OnboardingStatus.alreadyGranted
                : OnboardingStatus.granted,
          (foreground: true, background: false) =>
            OnboardingStatus.backgroundRequired,
          _ => checking ? OnboardingStatus.idle : OnboardingStatus.denied,
        });
      }
    });
  }

  final RequestOnboardingPermissions permissions;
  final Future<void> Function() complete;
}
