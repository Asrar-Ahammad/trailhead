import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/shared/navigation/app_navigator.dart';
import 'package:trailhead_mobile/shared/state_management/global/audio_cubit_ui_sounds.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import 'package:trailhead_mobile/shared/state_management/global/run_tracking_cubit_live_session.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_spacing.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';
import 'package:trailhead_mobile/shared/widgets/inset_sheet_body.dart';

import '../../domain/run_tracking_use_case_adjust_target_pace.dart';
import '../../domain/run_tracking_use_case_format_activity.dart';

class TargetPaceSheet extends StatelessWidget {
  const TargetPaceSheet({super.key, required this.colors});

  final AppColors colors;

  static Future<void> show(BuildContext context, AppColors colors) =>
      AppNavigator.bottomSheet<void>(
        context,
        (_) => TargetPaceSheet(colors: colors),
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: colors.surface,
        barrierColor: Colors.black.withValues(alpha: 0.35),
      );

  void _adjustPace(BuildContext context, int seconds, {required bool faster}) {
    context.read<HapticsCubit>().lightImpact();
    final audio = context.read<AudioCubit>();
    if (faster) {
      audio.playPaceUp();
    } else {
      audio.playPaceDown();
    }
    context.read<RunTrackerCubit>().setTargetPace(seconds);
  }

  @override
  Widget build(BuildContext context) {
    final currentPace = context.select(
      (RunTrackerCubit cubit) => cubit.state.targetPaceSPerKm,
    );
    final pace = TargetPace(currentPace);
    final fasterPace = pace.faster;
    final defaultPace = RunFormatUtils.formatDuration(
      TargetPace.defaultSecondsPerKm,
    );

    return InsetSheetBody(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: colors.textSecondary.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              'Target Pace',
              maxLines: 1,
              style: AppTextStyles.headline(color: colors.textPrimary),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              IconButton(
                tooltip: 'Slower',
                icon: const Icon(PhosphorIcons.minusCircleFill),
                iconSize: 48,
                color: colors.accent,
                onPressed: () =>
                    _adjustPace(context, pace.slower, faster: false),
              ),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    currentPace == null
                        ? 'None'
                        : '${RunFormatUtils.formatDuration(currentPace)}/km',
                    maxLines: 1,
                    softWrap: false,
                    style: AppTextStyles.displayStat(color: colors.textPrimary),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Faster',
                icon: const Icon(PhosphorIcons.plusCircleFill),
                iconSize: 48,
                color: colors.accent,
                onPressed: fasterPace == null
                    ? null
                    : () => _adjustPace(context, fasterPace, faster: true),
              ),
            ],
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${TargetPace.stepSeconds} sec/km per tap',
              maxLines: 1,
              style: AppTextStyles.bodyMedium(color: colors.textSecondary),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          ElevatedButton(
            onPressed: () => context.read<RunTrackerCubit>().setTargetPace(
              currentPace == null ? TargetPace.defaultSecondsPerKm : null,
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: colors.surface.withValues(alpha: 0.4),
              foregroundColor: colors.textPrimary,
              elevation: 0,
              side: BorderSide(color: colors.border.withValues(alpha: 0.5)),
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                currentPace == null
                    ? 'Set Default ($defaultPace/km)'
                    : 'Clear Target Pace',
                maxLines: 1,
                style: AppTextStyles.bodyLargeBold(color: colors.textPrimary),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
