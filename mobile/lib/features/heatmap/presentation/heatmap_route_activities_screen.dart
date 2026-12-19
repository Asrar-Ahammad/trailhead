import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_isar.dart';
import 'package:trailhead_mobile/features/you/presentation/widgets/activity_card.dart';
import 'package:trailhead_mobile/shared/navigation/app_navigator.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';
import 'package:trailhead_mobile/shared/widgets/app_bar_backdrop.dart';

/// Displays activities recorded along a selected heat map route, grouped by month.
class HeatmapRouteActivitiesScreen extends StatelessWidget {
  const HeatmapRouteActivitiesScreen({
    super.key,
    required this.runs,
  });

  final List<RunIsar> runs;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final topPadding = MediaQuery.paddingOf(context).top + kToolbarHeight + 12;
    final groups = _groupRunsByMonth(runs);

    return Scaffold(
      backgroundColor: colors.background,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: colors.background.withValues(alpha: 0.78),
        elevation: 0,
        scrolledUnderElevation: 0,
        flexibleSpace: const AppBarBackdrop(),
        leading: IconButton(
          icon: Icon(PhosphorIcons.arrowLeft, color: colors.textPrimary),
          onPressed: () {
            context.read<HapticsCubit>().lightImpact();
            AppNavigator.pop(context);
          },
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'ROUTE ACTIVITIES',
              style: AppTextStyles.retroLabel(
                color: colors.accent,
              ).copyWith(fontSize: 10, letterSpacing: 1.4),
            ),
            Text(
              '${runs.length} ${runs.length == 1 ? 'Activity' : 'Activities'}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.title(color: colors.textPrimary),
            ),
          ],
        ),
      ),
      body: groups.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'No activities found on this route.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodyMedium(color: colors.textSecondary),
                ),
              ),
            )
          : ListView(
              padding: EdgeInsets.fromLTRB(
                20,
                topPadding,
                20,
                MediaQuery.paddingOf(context).bottom + 32,
              ),
              children: [
                for (var i = 0; i < groups.length; i++) ...[
                  if (i > 0) const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          groups[i].label,
                          style: AppTextStyles.labelCaps(
                            color: colors.textSecondary,
                          ),
                        ),
                        Text(
                          '${groups[i].runs.length} ${groups[i].runs.length == 1 ? 'RUN' : 'RUNS'}',
                          style: AppTextStyles.retroLabel(
                            color: colors.textSecondary,
                          ).copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                  for (final run in groups[i].runs) ActivityCard(run: run),
                ],
              ],
            ),
    );
  }

  List<({String label, List<RunIsar> runs})> _groupRunsByMonth(
    List<RunIsar> input,
  ) {
    final sorted = [...input]
      ..sort((a, b) {
        final aTime = a.startTime;
        final bTime = b.startTime;
        if (aTime == null && bTime == null) return 0;
        if (aTime == null) return 1;
        if (bTime == null) return -1;
        return bTime.compareTo(aTime);
      });

    final monthFormat = DateFormat('MMMM yyyy');
    final grouped = <String, List<RunIsar>>{};
    for (final run in sorted) {
      final start = run.startTime?.toLocal();
      final label = start != null
          ? monthFormat.format(start).toUpperCase()
          : 'UNKNOWN DATE';
      grouped.putIfAbsent(label, () => []).add(run);
    }

    return [
      for (final entry in grouped.entries)
        (label: entry.key, runs: entry.value),
    ];
  }
}
