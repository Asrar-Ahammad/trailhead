import 'package:trailhead_mobile/shared/widgets/app_bar_backdrop.dart';
import '../../stats/state_management/stats_bloc_weekly_reports.dart';
import 'package:trailhead_mobile/shared/state_management/global/distance_unit_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:trailhead_mobile/shared/navigation/app_navigator.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';
import 'package:trailhead_mobile/features/you/presentation/week_details_screen.dart';
import 'package:trailhead_mobile/features/run_tracking/application/run_format_utils.dart';
import 'package:trailhead_mobile/shared/state_management/global/audio_cubit_ui_sounds.dart';
import 'package:trailhead_mobile/features/stats/data/models/weekly_report_model.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';

class WeeklyReportsListScreen extends StatelessWidget {
  const WeeklyReportsListScreen({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => context.read<CreateWeeklyReportsBloc>()(),
    child: Builder(builder: _buildScreen),
  );

  Widget _buildScreen(BuildContext context) {
    final retroColors = Theme.of(context).extension<AppColors>()!;
    final reportsAsync = context.watch<WeeklyReportsBloc>().state;

    return Scaffold(
      backgroundColor: retroColors.background,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(
          'WEEKLY REPORTS',
          style: AppTextStyles.headline(color: retroColors.textPrimary),
        ),
        backgroundColor: retroColors.surface.withValues(alpha: 0.7),
        elevation: 0,
        flexibleSpace: const AppBarBackdrop(),
        leading: IconButton(
          icon: Icon(PhosphorIcons.arrowLeft, color: retroColors.textPrimary),
          onPressed: () => AppNavigator.pop(context),
        ),
      ),
      body: RefreshIndicator(
        color: retroColors.accent,
        backgroundColor: retroColors.surface,
        onRefresh: context.read<WeeklyReportsBloc>().refresh,
        child: reportsAsync.when(
          data: (reports) {
            if (reports.isEmpty) {
              return Center(
                child: Text(
                  'No weekly reports yet.',
                  style: AppTextStyles.bodyLarge(
                    color: retroColors.textSecondary,
                  ),
                ),
              );
            }

            // Group by year, then by month
            final Map<int, Map<int, List<WeeklyReportModel>>> grouped = {};
            for (final r in reports) {
              final year = r.startDate.year;
              final month = r.startDate.month;

              if (!grouped.containsKey(year)) {
                grouped[year] = {};
              }
              if (!grouped[year]!.containsKey(month)) {
                grouped[year]![month] = [];
              }
              grouped[year]![month]!.add(r);
            }

            final sortedYears = grouped.keys.toList()
              ..sort((a, b) => b.compareTo(a));

            return ListView.builder(
              padding: EdgeInsets.only(
                top: MediaQuery.of(context).padding.top + kToolbarHeight + 16,
                left: 16,
                right: 16,
                bottom: 16,
              ),
              itemCount: sortedYears.length,
              itemBuilder: (context, index) {
                final year = sortedYears[index];
                final yearMonths = grouped[year]!;
                final sortedMonths = yearMonths.keys.toList()
                  ..sort((a, b) => b.compareTo(a));

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        year.toString(),
                        style: AppTextStyles.headline(
                          color: retroColors.textPrimary,
                        ),
                      ),
                    ),
                    ...sortedMonths.map((month) {
                      final monthReports = yearMonths[month]!;
                      return _buildMonthSection(
                        context,
                        retroColors,
                        month,
                        monthReports,
                      );
                    }),
                  ],
                );
              },
            );
          },
          loading: () => Center(
            child: CircularProgressIndicator(color: retroColors.accent),
          ),
          error: (err, _) => Center(
            child: Text(
              'Error: $err',
              style: AppTextStyles.bodyMedium(color: retroColors.error),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMonthSection(
    BuildContext context,
    AppColors retroColors,
    int month,
    List<WeeklyReportModel> monthReports,
  ) {
    int totalSteps = 0;
    double totalDistanceM = 0;
    int totalDurationS = 0;

    for (final r in monthReports) {
      totalSteps += r.totalSteps;
      totalDistanceM += r.totalDistanceM;
      totalDurationS += r.totalDurationS;
    }

    final monthNames = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    final monthName = monthNames[month - 1];

    final hours = totalDurationS ~/ 3600;
    final mins = (totalDurationS % 3600) ~/ 60;
    final timeStr = hours > 0 ? '${hours}h ${mins}m' : '${mins}m';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          margin: const EdgeInsets.only(bottom: 16, top: 8),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: retroColors.accent,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                monthName.toUpperCase(),
                style: AppTextStyles.headline(color: retroColors.surface),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildMonthStat(
                    retroColors,
                    PhosphorIcons.sneaker,
                    '$totalSteps Steps',
                    isSolidCard: true,
                  ),
                  _buildMonthStat(
                    retroColors,
                    PhosphorIcons.mapPin,
                    '${(totalDistanceM / 1000).toStringAsFixed(1)} km',
                    isSolidCard: true,
                  ),
                  _buildMonthStat(
                    retroColors,
                    PhosphorIcons.timer,
                    timeStr,
                    isSolidCard: true,
                  ),
                ],
              ),
            ],
          ),
        ),
        ...monthReports.map(
          (report) => _buildWeekCard(context, retroColors, report),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildMonthStat(
    AppColors retroColors,
    IconData icon,
    String text, {
    bool isSolidCard = false,
  }) {
    final color = isSolidCard ? retroColors.background : retroColors.accent;
    return Row(
      children: [
        Icon(icon, color: color, size: 16),
        const SizedBox(width: 4),
        Text(text, style: AppTextStyles.label(color: color)),
      ],
    );
  }

  Widget _buildWeekCard(
    BuildContext context,
    AppColors retroColors,
    WeeklyReportModel report,
  ) {
    final startStr = '${report.startDate.day}/${report.startDate.month}';
    final endStr = '${report.endDate.day}/${report.endDate.month}';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: retroColors.surface,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () {
            context.read<AudioCubit>().playWeekCardTap();
            context.read<HapticsCubit>().lightImpact();
            AppNavigator.push(
              context,
              AppNavigator.materialPageRoute(
                builder: (_) => WeekDetailsScreen(report: report),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Week ${report.weekOfMonth}',
                      style: AppTextStyles.bodyLargeBold(
                        color: retroColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      startStr == endStr ? startStr : '$startStr - $endStr',
                      style: AppTextStyles.bodyMedium(
                        color: retroColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          RunFormatUtils.formatDistance(
                                report.totalDistanceM,
                                context.watch<DistanceUnitCubit>().state,
                              ) +
                              ' ${RunFormatUtils.getUnitString(context.watch<DistanceUnitCubit>().state)}',
                          style: AppTextStyles.bodyLargeBold(
                            color: retroColors.accent,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${report.runCount} runs, ${report.walkCount} walks',
                          style: AppTextStyles.label(
                            color: retroColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    Icon(
                      PhosphorIcons.caretRight,
                      color: retroColors.textSecondary,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
    );
  }
}
