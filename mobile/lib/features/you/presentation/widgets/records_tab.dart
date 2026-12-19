import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/features/history/presentation/run_detail_screen.dart';
import 'package:trailhead_mobile/features/run_tracking/application/run_format_utils.dart';
import 'package:trailhead_mobile/features/stats/domain/stats_repository_personal_records.dart';
import 'package:trailhead_mobile/features/stats/domain/stats_use_case_best_efforts.dart';
import 'package:trailhead_mobile/shared/navigation/app_navigator.dart';
import 'package:trailhead_mobile/shared/state_management/global/audio_cubit_ui_sounds.dart';
import 'package:trailhead_mobile/shared/state_management/global/distance_unit_cubit.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';
import 'package:trailhead_mobile/shared/widgets/retro_loading_indicator.dart';

import '../../../../shared/state_management/global/history_cubit_activities.dart';
import '../../../../shared/state_management/global/stats_cubit_records.dart';
import '../../../stats/state_management/stats_bloc_edit_record.dart';
import '../../state_management/you_bloc_activity_actions.dart';
import 'you_widget_benchmark_sheet.dart';
import 'you_widget_records_summary.dart';

enum _RecordFilter {
  all('ALL'),
  speed('SPEED'),
  distance('DISTANCE'),
  milestones('MILESTONES');

  const _RecordFilter(this.label);
  final String label;
}

/// Redesigned You > Records tab displaying ranked GPS best efforts and
/// user-logged manual personal records.
class RecordsTab extends StatefulWidget {
  const RecordsTab({super.key});

  @override
  State<RecordsTab> createState() => _RecordsTabState();
}

class _RecordsTabState extends State<RecordsTab> {
  late final RecordEditorBloc _editor;
  _RecordFilter _filter = _RecordFilter.all;

  @override
  void initState() {
    super.initState();
    _editor = context.read<CreateRecordEditor>()();
  }

  @override
  void dispose() {
    _editor.close();
    super.dispose();
  }

  static const List<String> _bestEffortCategories = [
    '100m',
    '400m',
    '1k',
    '1 mile',
    '5k',
    '10k',
    'half',
    'marathon',
    'longest_run',
    'longest_duration',
    'max_elevation',
  ];

  static const List<String> _manualCategories = [
    '1k',
    '1 mile',
    '5k',
    '10k',
    'half',
    'marathon',
  ];

  static const Map<String, String> _categoryDisplayNames = {
    '100m': '100 METERS',
    '400m': '400 METERS',
    '1k': '1 KILOMETER',
    '1 mile': '1 MILE',
    '5k': '5 KILOMETERS',
    '10k': '10 KILOMETERS',
    'half': 'HALF MARATHON',
    'marathon': 'FULL MARATHON',
    'longest_run': 'LONGEST DISTANCE',
    'longest_duration': 'LONGEST DURATION',
    'max_elevation': 'MAX ELEVATION',
  };

  bool _matchesFilter(String category) {
    final cat = category.toLowerCase();
    return switch (_filter) {
      _RecordFilter.all => true,
      _RecordFilter.speed =>
        cat == '100m' || cat == '400m' || cat == '1k' || cat == '1 mile',
      _RecordFilter.distance =>
        cat == '5k' || cat == '10k' || cat == 'half' || cat == 'marathon',
      _RecordFilter.milestones =>
        cat == 'longest_run' ||
            cat == 'longest_duration' ||
            cat == 'max_elevation',
    };
  }

  String _formatCategoryName(String category) {
    return _categoryDisplayNames[category.toLowerCase()] ??
        category.toUpperCase();
  }

  String _formatValue(String category, double value, bool useMiles) {
    final cat = category.toLowerCase();
    if (cat == 'longest_run') {
      return '${RunFormatUtils.formatDistance(value, useMiles)} ${RunFormatUtils.getUnitString(useMiles)}';
    }
    if (cat == 'max_elevation') {
      return '${value.round()} m';
    }
    return RunFormatUtils.formatDuration(value.round());
  }

  String _formatPace(String category, double value, bool useMiles) {
    final distanceM = bestEffortDistanceTargetsM[category.toLowerCase()] ?? 0;
    if (distanceM <= 0 || value <= 0) return '';
    final unitSuffix = useMiles ? '/mi' : '/km';
    return '${RunFormatUtils.formatPace(distanceM, value.round(), useMiles)} $unitSuffix';
  }

  Future<void> _openRun(String? runId) async {
    if (runId == null || runId.isEmpty) return;
    context.read<HapticsCubit>().lightImpact();
    final runs = context.read<HistoryActivitiesCubit>().state.valueOrNull ?? [];
    for (final run in runs) {
      if (run.clientRunId == runId) {
        await AppNavigator.push(
          context,
          AppNavigator.materialPageRoute(
            builder: (_) => RunDetailScreen(run: run),
          ),
        );
        return;
      }
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Run not found locally.')),
    );
  }

  Future<void> _deleteManualRecord(PersonalRecord pr) async {
    context.read<HapticsCubit>().lightImpact();
    try {
      await _editor.removeBenchmark(pr.id);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not delete record.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final prsAsync = context.watch<StatsRecordsCubit>().state;
    final mode = context.watch<YouBloc>().state.mode;
    final useMiles = context.watch<DistanceUnitCubit>().state;
    final topInset =
        MediaQuery.paddingOf(context).top + kToolbarHeight + kTextTabBarHeight;

    return RefreshIndicator(
      color: colors.accent,
      backgroundColor: colors.surface,
      edgeOffset: topInset - 70,
      onRefresh: context.read<StatsRecordsCubit>().refresh,
      child: prsAsync.when(
        loading: () => const Center(child: RetroLoadingIndicator()),
        error: (err, _) => ListView(
          padding: EdgeInsets.fromLTRB(16, topInset - 50, 16, 40),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: colors.border),
              ),
              child: Text(
                'Could not load records: $err',
                style: AppTextStyles.bodyMedium(color: colors.error),
              ),
            ),
          ],
        ),
        data: (group) {
          final isBestEffort = mode == RecordsMode.bestEffort;
          final recordsList = isBestEffort ? group.bestEffort : group.manual;
          final orderedCats =
              isBestEffort ? _bestEffortCategories : _manualCategories;

          final grouped = <String, List<PersonalRecord>>{};
          for (final pr in recordsList) {
            grouped.putIfAbsent(pr.category.toLowerCase(), () => []).add(pr);
          }

          for (final entry in grouped.entries) {
            final higherIsBetter = isHigherBetterCategory(entry.key);
            entry.value.sort((a, b) {
              final rankCmp = a.rank.compareTo(b.rank);
              if (rankCmp != 0) return rankCmp;
              return higherIsBetter
                  ? b.value.compareTo(a.value)
                  : a.value.compareTo(b.value);
            });
          }

          final visibleCategories = <String>[
            for (final cat in orderedCats)
              if (grouped[cat]?.isNotEmpty == true && _matchesFilter(cat)) cat,
            for (final key in grouped.keys)
              if (!orderedCats.contains(key) &&
                  grouped[key]!.isNotEmpty &&
                  _matchesFilter(key))
                key,
          ];

          final goldCount = recordsList.where((r) => r.rank == 1).length;

          return CustomScrollView(
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(16, topInset - 70, 16, 12),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _RecordsModeSwitcher(
                        mode: mode,
                        colors: colors,
                        onSelect: (next) {
                          if (next == mode) return;
                          context.read<HapticsCubit>().lightImpact();
                          if (next == RecordsMode.bestEffort) {
                            context.read<AudioCubit>().playTabBestEfforts();
                          } else {
                            context.read<AudioCubit>().playTabRecords();
                          }
                          context.read<YouBloc>().add(ChangeRecordsMode(next));
                        },
                      ),
                      const SizedBox(height: 14),
                      RecordsSummary(
                        count: recordsList.length,
                        goldCount: goldCount,
                        unlockedCategories: grouped.length,
                        totalCategories: orderedCats.length,
                        description: isBestEffort
                            ? 'Auto-computed from GPS run splits'
                            : 'Self-logged race & track benchmarks',
                        onAdd: isBestEffort
                            ? null
                            : () {
                                context.read<HapticsCubit>().lightImpact();
                                BenchmarkSheet.show(context, colors);
                              },
                      ),
                      if (isBestEffort) ...[
                        const SizedBox(height: 12),
                        _FilterChipsRow(
                          selected: _filter,
                          colors: colors,
                          onSelected: (next) {
                            context.read<HapticsCubit>().lightImpact();
                            setState(() => _filter = next);
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (visibleCategories.isEmpty)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                  sliver: SliverToBoxAdapter(
                    child: _EmptyRecordsCard(
                      colors: colors,
                      isBestEffort: isBestEffort,
                      hasAnyRecords: recordsList.isNotEmpty,
                      onAdd: () {
                        context.read<HapticsCubit>().lightImpact();
                        BenchmarkSheet.show(context, colors);
                      },
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    4,
                    16,
                    MediaQuery.paddingOf(context).bottom + 24,
                  ),
                  sliver: SliverList.separated(
                    itemCount: visibleCategories.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final cat = visibleCategories[index];
                      final entries = grouped[cat]!;
                      return _CategoryRecordCard(
                        categoryTitle: _formatCategoryName(cat),
                        categoryKey: cat,
                        entries: entries,
                        isBestEffort: isBestEffort,
                        useMiles: useMiles,
                        colors: colors,
                        formatValue: (v) => _formatValue(cat, v, useMiles),
                        formatPace: (v) => _formatPace(cat, v, useMiles),
                        onOpenRun: _openRun,
                        onDeleteManual: _deleteManualRecord,
                      );
                    },
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _RecordsModeSwitcher extends StatelessWidget {
  const _RecordsModeSwitcher({
    required this.mode,
    required this.colors,
    required this.onSelect,
  });

  final RecordsMode mode;
  final AppColors colors;
  final ValueChanged<RecordsMode> onSelect;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeText = isDark ? colors.background : colors.textPrimary;
    final isBestEffort = mode == RecordsMode.bestEffort;

    return LayoutBuilder(
      builder: (context, constraints) {
        final pillWidth = (constraints.maxWidth - 8) / 2;
        return Container(
          height: 48,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(100),
            border: Border.all(color: colors.border.withValues(alpha: 0.6)),
          ),
          child: Stack(
            children: [
              AnimatedAlign(
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                alignment: isBestEffort
                    ? Alignment.centerLeft
                    : Alignment.centerRight,
                child: Container(
                  width: pillWidth,
                  height: double.infinity,
                  decoration: BoxDecoration(
                    color: colors.accent,
                    borderRadius: BorderRadius.circular(100),
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(100),
                        onTap: () => onSelect(RecordsMode.bestEffort),
                        child: Center(
                          child: Text(
                            'BEST EFFORTS',
                            style: AppTextStyles.label(
                              color: isBestEffort
                                  ? activeText
                                  : colors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(100),
                        onTap: () => onSelect(RecordsMode.manual),
                        child: Center(
                          child: Text(
                            'MANUAL PRs',
                            style: AppTextStyles.label(
                              color: !isBestEffort
                                  ? activeText
                                  : colors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _FilterChipsRow extends StatelessWidget {
  const _FilterChipsRow({
    required this.selected,
    required this.colors,
    required this.onSelected,
  });

  final _RecordFilter selected;
  final AppColors colors;
  final ValueChanged<_RecordFilter> onSelected;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeText = isDark ? colors.background : colors.textPrimary;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: _RecordFilter.values.map((filter) {
          final isSelected = filter == selected;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(100),
                onTap: () => onSelected(filter),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 40),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isSelected ? colors.accent : colors.surface,
                    borderRadius: BorderRadius.circular(100),
                    border: Border.all(
                      color: isSelected
                          ? colors.accent
                          : colors.border.withValues(alpha: 0.6),
                    ),
                  ),
                  child: Text(
                    filter.label,
                    style: AppTextStyles.label(
                      color: isSelected ? activeText : colors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(growable: false),
      ),
    );
  }
}

class _CategoryRecordCard extends StatelessWidget {
  const _CategoryRecordCard({
    required this.categoryTitle,
    required this.categoryKey,
    required this.entries,
    required this.isBestEffort,
    required this.useMiles,
    required this.colors,
    required this.formatValue,
    required this.formatPace,
    required this.onOpenRun,
    required this.onDeleteManual,
  });

  final String categoryTitle;
  final String categoryKey;
  final List<PersonalRecord> entries;
  final bool isBestEffort;
  final bool useMiles;
  final AppColors colors;
  final String Function(double) formatValue;
  final String Function(double) formatPace;
  final ValueChanged<String?> onOpenRun;
  final ValueChanged<PersonalRecord> onDeleteManual;

  @override
  Widget build(BuildContext context) {
    final top = entries.first;
    final topPace = formatPace(top.value);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.border.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            runSpacing: 6,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    categoryTitle,
                    style: AppTextStyles.labelCaps(color: colors.accent),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    formatValue(top.value),
                    style: AppTextStyles.displayMedium(
                      color: colors.textPrimary,
                    ),
                  ),
                ],
              ),
              if (topPace.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surfaceRaised,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: colors.border.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Text(
                    topPace,
                    style: AppTextStyles.bodyMediumBold(
                      color: colors.textSecondary,
                    ).copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < entries.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            _RankEntryRow(
              record: entries[i],
              valueLabel: formatValue(entries[i].value),
              paceLabel: formatPace(entries[i].value),
              isBestEffort: isBestEffort,
              colors: colors,
              onTap: isBestEffort ? () => onOpenRun(entries[i].runId) : null,
              onDelete: !isBestEffort ? () => onDeleteManual(entries[i]) : null,
            ),
          ],
        ],
      ),
    );
  }
}

class _RankEntryRow extends StatelessWidget {
  const _RankEntryRow({
    required this.record,
    required this.valueLabel,
    required this.paceLabel,
    required this.isBestEffort,
    required this.colors,
    this.onTap,
    this.onDelete,
  });

  final PersonalRecord record;
  final String valueLabel;
  final String paceLabel;
  final bool isBestEffort;
  final AppColors colors;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final (rankColor, rankLabel, rankIcon) = switch (record.rank) {
      1 => (colors.warning, 'GOLD #1', PhosphorIcons.trophyFill),
      2 => (colors.textSecondary, 'SILVER #2', PhosphorIcons.medal),
      3 => (colors.accent, 'BRONZE #3', PhosphorIcons.medal),
      _ => (colors.textSecondary, 'RANK #${record.rank}', PhosphorIcons.medal),
    };

    final dateText = DateFormat.yMMMd().format(record.achievedAt);
    final detail = paceLabel.isNotEmpty ? '$paceLabel · $dateText' : dateText;

    return Material(
      color: colors.surfaceRaised,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colors.border.withValues(alpha: 0.45)),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: rankColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(rankIcon, color: rankColor, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          rankLabel,
                          style: AppTextStyles.label(
                            color: rankColor,
                          ).copyWith(fontSize: 10),
                        ),
                        Text(
                          valueLabel,
                          style:
                              AppTextStyles.bodyMediumBold(
                                color: colors.textPrimary,
                              ).copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detail,
                      style: AppTextStyles.bodyMedium(
                        color: colors.textSecondary,
                      ).copyWith(fontSize: 12),
                    ),
                  ],
                ),
              ),
              if (isBestEffort && record.runId != null)
                Icon(
                  PhosphorIcons.caretRight,
                  size: 18,
                  color: colors.textSecondary,
                )
              else if (onDelete != null)
                IconButton(
                  onPressed: onDelete,
                  tooltip: 'Delete record',
                  icon: Icon(
                    PhosphorIcons.trash,
                    size: 18,
                    color: colors.error,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyRecordsCard extends StatelessWidget {
  const _EmptyRecordsCard({
    required this.colors,
    required this.isBestEffort,
    required this.hasAnyRecords,
    required this.onAdd,
  });

  final AppColors colors;
  final bool isBestEffort;
  final bool hasAnyRecords;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final buttonForeground = isDark ? colors.background : colors.textPrimary;

    final title = hasAnyRecords
        ? 'NO RECORDS IN THIS FILTER'
        : (isBestEffort
              ? 'NO GPS BENCHMARKS YET'
              : 'NO MANUAL RECORDS LOGGED');
    final body = hasAnyRecords
        ? 'Switch back to ALL or complete runs in this distance category.'
        : (isBestEffort
              ? 'Complete GPS runs to automatically compute your fastest 100m, 400m, 1K, 1 Mile, 5K, 10K, and longer efforts.'
              : 'Tap "+ ADD PR" above to log your all-time race or track benchmarks.');

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.border.withValues(alpha: 0.6)),
      ),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: colors.surfaceRaised,
              shape: BoxShape.circle,
            ),
            child: Icon(
              PhosphorIcons.trophy,
              size: 30,
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: AppTextStyles.title(color: colors.textPrimary),
          ),
          const SizedBox(height: 8),
          Text(
            body,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyMedium(color: colors.textSecondary),
          ),
          if (!isBestEffort && !hasAnyRecords) ...[
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(PhosphorIcons.plusBold, size: 16),
              label: const Text('LOG FIRST PR'),
              style: FilledButton.styleFrom(
                backgroundColor: colors.accent,
                foregroundColor: buttonForeground,
                minimumSize: const Size(0, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
