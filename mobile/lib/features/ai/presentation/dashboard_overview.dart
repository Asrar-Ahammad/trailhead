import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../shared/state_management/global/ai_config_cubit.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/theme/app_text_styles.dart';
import '../data/dashboard_reader.dart';
import '../data/model_library.dart';
import '../domain/dashboard_summary.dart';

class DashboardOverview extends StatefulWidget {
  const DashboardOverview({super.key});
  @override
  State<DashboardOverview> createState() => _OverviewState();
}

class _OverviewState extends State<DashboardOverview> {
  late final reader = context.read<DashboardReader>();
  late final summary = reader.lastWeek();
  @override
  Widget build(BuildContext context) {
    final colors =
        Theme.of(context).extension<AppColors>() ??
        (Theme.of(context).brightness == Brightness.dark
            ? AppColors.dark
            : AppColors.light);
    final config = context.watch<AiConfigCubit>().state;
    return Column(
      children: [
        BlocBuilder<ModelLibrary, LibraryState>(
          bloc: reader.models,
          builder: (_, state) => ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xs,
            ),
            title: Text(
              config.assistant,
              style: AppTextStyles.title(color: colors.textPrimary),
            ),
            subtitle: Text(
              processingSummary(
                config,
                state.active,
                reader.models.power == LocalPower.saver,
              ),
              style: AppTextStyles.bodyMedium(color: colors.textSecondary),
            ),
          ),
        ),
        Divider(height: 1, color: colors.border),
        FutureBuilder<String>(
          future: summary,
          builder: (_, s) => ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xs,
            ),
            title: Text(
              'LAST 7 DAYS',
              style: AppTextStyles.labelCaps(color: colors.textSecondary),
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Text(
                s.data ??
                    (s.hasError
                        ? 'Weekly totals unavailable.'
                        : 'Loading totals…'),
                style: AppTextStyles.bodyLarge(color: colors.textPrimary)
                    .copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
