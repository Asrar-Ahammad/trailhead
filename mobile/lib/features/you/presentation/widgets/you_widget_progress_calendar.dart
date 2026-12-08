import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/shared/navigation/app_navigator.dart';
import 'package:trailhead_mobile/shared/state_management/global/audio_cubit_ui_sounds.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';

import '../../../run_tracking/data/models/run_isar.dart';
import '../../domain/you_use_case_progress_calendar.dart';
import '../../state_management/you_bloc_activity_period.dart';
import '../daily_activities_screen.dart';

class YouProgressCalendar extends StatefulWidget {
  const YouProgressCalendar({super.key, required this.runs});

  final List<RunIsar> runs;

  @override
  State<YouProgressCalendar> createState() => _YouProgressCalendarState();
}

class _YouProgressCalendarState extends State<YouProgressCalendar> {
  late DateTime _month = startOfActivityMonth(DateTime.now());

  void _changeMonth(DateTime month) {
    context.read<HapticsCubit>().lightImpact();
    setState(() => _month = month);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final month = _month;
    final previous = startOfActivityMonth(month, offset: -1);
    final next = startOfActivityMonth(month, offset: 1);
    final current = startOfActivityMonth(DateTime.now());

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                MaterialLocalizations.of(
                  context,
                ).formatMonthYear(month).toUpperCase(),
                style: AppTextStyles.labelCaps(color: colors.accent),
              ),
            ),
            _NavButton(
              icon: PhosphorIcons.caretLeft,
              tooltip: 'Previous month',
              onTap: () => _changeMonth(previous),
              colors: colors,
            ),
            const SizedBox(width: 8),
            _NavButton(
              icon: PhosphorIcons.caretRight,
              tooltip: 'Next month',
              onTap: next.isAfter(current) ? null : () => _changeMonth(next),
              colors: colors,
            ),
          ],
        ),
        const SizedBox(height: 16),
        BlocProvider(
          key: ValueKey(month),
          create: (_) =>
              context.read<CreatePeriodActivitiesBloc>()(month, next),
          child: Builder(
            builder: (context) {
              final runs =
                  context.watch<PeriodActivitiesBloc>().state.valueOrNull ??
                  widget.runs;
              return _buildMonthlyCalendar(context, colors, month, runs);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildMonthlyCalendar(
    BuildContext context,
    AppColors retroColors,
    DateTime month,
    List<RunIsar> runs,
  ) {
    final now = DateTime.now();
    final firstDayOfMonth = DateTime(month.year, month.month, 1);
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final startingWeekday = firstDayOfMonth.weekday;

    final runsByDay = activitiesByMonthDay(runs, month, (run) => run.startTime);

    final cells = <Widget>[];

    // Day-of-week headers
    for (final day in ['M', 'T', 'W', 'T', 'F', 'S', 'S']) {
      cells.add(
        Center(
          child: Text(
            day,
            style: AppTextStyles.label(color: retroColors.textSecondary),
          ),
        ),
      );
    }

    // Leading empty cells
    for (var i = 1; i < startingWeekday; i++) {
      cells.add(const SizedBox.shrink());
    }

    // Day cells
    for (var day = 1; day <= daysInMonth; day++) {
      final dayRuns = runsByDay[day] ?? const <RunIsar>[];
      final hasRun = dayRuns.isNotEmpty;
      final isToday =
          month.year == now.year && month.month == now.month && day == now.day;
      final isFuture =
          month.year == now.year && month.month == now.month && day > now.day;

      cells.add(
        GestureDetector(
          onTap: isFuture
              ? null
              : () {
                  context.read<AudioCubit>().playCalendarDayTap();
                  context.read<HapticsCubit>().lightImpact();
                  AppNavigator.push(
                    context,
                    AppNavigator.materialPageRoute(
                      builder: (_) => DailyActivitiesScreen(
                        date: DateTime(month.year, month.month, day),
                        runs: dayRuns,
                      ),
                    ),
                  );
                },
          child: Container(
            margin: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: hasRun
                  ? retroColors.accent.withValues(alpha: 0.2)
                  : isFuture
                  ? Colors.transparent
                  : retroColors.surfaceRaised,
              border: Border.all(
                color: hasRun
                    ? retroColors.accent
                    : isToday
                    ? retroColors.textSecondary
                    : isFuture
                    ? retroColors.border.withValues(alpha: 0.35)
                    : Colors.transparent,
                width: isToday ? 2 : 1,
              ),
              borderRadius: BorderRadius.circular(100),
            ),
            child: Center(
              child: Text(
                day.toString(),
                style: AppTextStyles.bodyMediumBold(
                  color: hasRun
                      ? retroColors.accent
                      : isFuture
                      ? retroColors.textDisabled
                      : retroColors.textPrimary,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: retroColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: retroColors.border.withValues(alpha: 0.5),
          width: 1,
        ),
      ),
      child: GridView.count(
        padding: EdgeInsets.zero,
        crossAxisCount: 7,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        children: cells,
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final AppColors colors;

  const _NavButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: enabled
                ? colors.accent.withValues(alpha: 0.12)
                : colors.surfaceRaised,
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            size: 16,
            color: enabled
                ? colors.accent
                : colors.textSecondary.withValues(alpha: 0.35),
          ),
        ),
      ),
    );
  }
}
