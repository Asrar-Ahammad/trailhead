import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/shared/navigation/app_navigator.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';
import '../../domain/you_use_case_filter_activities.dart';
import '../../state_management/you_bloc_activity_filter.dart';

/// Compact search bar + sort/filter sheet trigger for the You > Activities tab.
class YouActivityFilterBar extends StatefulWidget {
  const YouActivityFilterBar({super.key, required this.colors});

  final AppColors colors;

  @override
  State<YouActivityFilterBar> createState() => _YouActivityFilterBarState();
}

class _YouActivityFilterBarState extends State<YouActivityFilterBar> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: context.read<YouActivityFilterBloc>().state.searchText,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _openOptionsSheet(BuildContext context, ActivityQuery current) {
    final bloc = context.read<YouActivityFilterBloc>();
    context.read<HapticsCubit>().lightImpact();
    AppNavigator.bottomSheet<void>(
      context,
      (_) => BlocProvider.value(
        value: bloc,
        child: _ActivityFilterSheet(colors: widget.colors),
      ),
      isScrollControlled: true,
      backgroundColor: widget.colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    return BlocListener<YouActivityFilterBloc, ActivityQuery>(
      listenWhen: (before, after) => before.searchText != after.searchText,
      listener: (context, state) {
        if (_controller.text != state.searchText) {
          _controller.value = TextEditingValue(
            text: state.searchText,
            selection: TextSelection.collapsed(offset: state.searchText.length),
          );
        }
      },
      child: BlocBuilder<YouActivityFilterBloc, ActivityQuery>(
        builder: (context, query) {
          final hasOptions = query.hasNonDefaultOptions;
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 44,
                        child: TextField(
                          controller: _controller,
                          textInputAction: TextInputAction.search,
                          onChanged: (value) => context
                              .read<YouActivityFilterBloc>()
                              .add(UpdateActivitySearch(value)),
                          style: AppTextStyles.bodyMedium(
                            color: colors.textPrimary,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Search activities',
                            hintStyle: AppTextStyles.bodyMedium(
                              color: colors.textSecondary,
                            ),
                            prefixIcon: Icon(
                              PhosphorIcons.magnifyingGlass,
                              size: 18,
                              color: colors.textSecondary,
                            ),
                            suffixIcon: query.searchText.isNotEmpty
                                ? IconButton(
                                    icon: Icon(
                                      PhosphorIcons.x,
                                      size: 16,
                                      color: colors.textSecondary,
                                    ),
                                    onPressed: () {
                                      context.read<HapticsCubit>().lightImpact();
                                      context.read<YouActivityFilterBloc>().add(
                                        const UpdateActivitySearch(''),
                                      );
                                    },
                                  )
                                : null,
                            filled: true,
                            fillColor: colors.surface,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 0,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(color: colors.border),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(color: colors.border),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(color: colors.accent),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Material(
                          color: hasOptions
                              ? colors.accent.withValues(alpha: 0.14)
                              : colors.surface,
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => _openOptionsSheet(context, query),
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: hasOptions
                                      ? colors.accent
                                      : colors.border,
                                ),
                              ),
                              child: Icon(
                                PhosphorIcons.slidersHorizontal,
                                size: 20,
                                color: hasOptions
                                    ? colors.accent
                                    : colors.textPrimary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                if (hasOptions) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (query.typeFilter != ActivityTypeFilter.all)
                        _ActiveChip(
                          label: query.typeFilter.label,
                          colors: colors,
                          onRemove: () => context
                              .read<YouActivityFilterBloc>()
                              .add(
                                const UpdateActivityTypeFilter(
                                  ActivityTypeFilter.all,
                                ),
                              ),
                        ),
                      if (query.sortOption != ActivitySortOption.newest)
                        _ActiveChip(
                          label: 'Sort: ${query.sortOption.label}',
                          colors: colors,
                          onRemove: () => context
                              .read<YouActivityFilterBloc>()
                              .add(
                                const UpdateActivitySortOption(
                                  ActivitySortOption.newest,
                                ),
                              ),
                        ),
                      if (query.dateRange case final range?)
                        _ActiveChip(
                          label: _formatDateRange(range),
                          colors: colors,
                          onRemove: () => context
                              .read<YouActivityFilterBloc>()
                              .add(const UpdateActivityDateRange(null)),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ActiveChip extends StatelessWidget {
  const _ActiveChip({
    required this.label,
    required this.colors,
    required this.onRemove,
  });

  final String label;
  final AppColors colors;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 4, 6, 4),
      decoration: BoxDecoration(
        color: colors.accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: colors.accent.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: AppTextStyles.label(color: colors.accent).copyWith(
              fontWeight: FontWeight.w600,
              fontSize: 11,
            ),
          ),
          const SizedBox(width: 4),
          GestureDetector(
            onTap: onRemove,
            child: Icon(PhosphorIcons.x, size: 12, color: colors.accent),
          ),
        ],
      ),
    );
  }
}

String _formatDateRange(DateTimeRange range, {bool includeYear = false}) {
  final startFmt = DateFormat(includeYear ? 'MMM d, yyyy' : 'MMM d');
  final endFmt = DateFormat(includeYear ? 'MMM d, yyyy' : 'MMM d');
  final sameDay =
      range.start.year == range.end.year &&
      range.start.month == range.end.month &&
      range.start.day == range.end.day;
  if (sameDay) return startFmt.format(range.start);
  return '${startFmt.format(range.start)} – ${endFmt.format(range.end)}';
}

class _ActivityFilterSheet extends StatelessWidget {
  const _ActivityFilterSheet({required this.colors});

  final AppColors colors;

  Future<void> _pickDateRange(
    BuildContext context,
    DateTimeRange? initial,
  ) async {
    final bloc = context.read<YouActivityFilterBloc>();
    context.read<HapticsCubit>().lightImpact();
    final picked = await AppNavigator.dialog<DateTimeRange>(
      context,
      (_) => _DateRangePickerModal(
        colors: colors,
        initialRange: initial,
      ),
    );
    if (picked != null) {
      bloc.add(UpdateActivityDateRange(picked));
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: BlocBuilder<YouActivityFilterBloc, ActivityQuery>(
        builder: (context, query) {
          final bloc = context.read<YouActivityFilterBloc>();
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Sort & Filter',
                      style: AppTextStyles.headline(color: colors.textPrimary),
                    ),
                    if (query.hasActiveFilters)
                      TextButton(
                        onPressed: () {
                          context.read<HapticsCubit>().lightImpact();
                          bloc.add(const ResetActivityFilters());
                        },
                        child: Text(
                          'RESET',
                          style: AppTextStyles.labelCaps(color: colors.accent),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'ACTIVITY TYPE',
                  style: AppTextStyles.labelCaps(color: colors.textSecondary),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final option in ActivityTypeFilter.values)
                      ChoiceChip(
                        label: Text(option.label),
                        selected: query.typeFilter == option,
                        onSelected: (_) {
                          context.read<HapticsCubit>().lightImpact();
                          bloc.add(UpdateActivityTypeFilter(option));
                        },
                        selectedColor: colors.accent.withValues(alpha: 0.18),
                        backgroundColor: colors.surfaceRaised,
                        side: BorderSide(
                          color: query.typeFilter == option
                              ? colors.accent
                              : colors.border,
                        ),
                        labelStyle: AppTextStyles.label(
                          color: query.typeFilter == option
                              ? colors.accent
                              : colors.textPrimary,
                        ),
                        showCheckmark: false,
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                Text(
                  'DATE RANGE',
                  style: AppTextStyles.labelCaps(color: colors.textSecondary),
                ),
                const SizedBox(height: 10),
                Material(
                  color: colors.surfaceRaised,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _pickDateRange(context, query.dateRange),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: query.dateRange != null
                              ? colors.accent
                              : colors.border,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            PhosphorIcons.calendarBlank,
                            size: 18,
                            color: query.dateRange != null
                                ? colors.accent
                                : colors.textSecondary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              query.dateRange != null
                                  ? _formatDateRange(
                                      query.dateRange!,
                                      includeYear: true,
                                    )
                                  : 'Any dates',
                              style: AppTextStyles.bodyMedium(
                                color: query.dateRange != null
                                    ? colors.textPrimary
                                    : colors.textSecondary,
                              ),
                            ),
                          ),
                          if (query.dateRange != null)
                            GestureDetector(
                              onTap: () {
                                context.read<HapticsCubit>().lightImpact();
                                bloc.add(const UpdateActivityDateRange(null));
                              },
                              child: Icon(
                                PhosphorIcons.x,
                                size: 16,
                                color: colors.textSecondary,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'SORT BY',
                  style: AppTextStyles.labelCaps(color: colors.textSecondary),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final option in ActivitySortOption.values)
                      ChoiceChip(
                        label: Text(option.label),
                        selected: query.sortOption == option,
                        onSelected: (_) {
                          context.read<HapticsCubit>().lightImpact();
                          bloc.add(UpdateActivitySortOption(option));
                        },
                        selectedColor: colors.accent.withValues(alpha: 0.18),
                        backgroundColor: colors.surfaceRaised,
                        side: BorderSide(
                          color: query.sortOption == option
                              ? colors.accent
                              : colors.border,
                        ),
                        labelStyle: AppTextStyles.label(
                          color: query.sortOption == option
                              ? colors.accent
                              : colors.textPrimary,
                        ),
                        showCheckmark: false,
                      ),
                  ],
                ),
                const SizedBox(height: 24),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.accent,
                    foregroundColor: colors.background,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () => AppNavigator.pop(context),
                  child: Text(
                    'DONE',
                    style: AppTextStyles.labelCaps(color: colors.background),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _DateRangePickerModal extends StatefulWidget {
  const _DateRangePickerModal({
    required this.colors,
    this.initialRange,
  });

  final AppColors colors;
  final DateTimeRange? initialRange;

  @override
  State<_DateRangePickerModal> createState() => _DateRangePickerModalState();
}

class _DateRangePickerModalState extends State<_DateRangePickerModal> {
  late final DateTime _today;
  late DateTime _visibleMonth;
  DateTime? _start;
  DateTime? _end;

  static const _weekdays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _today = DateTime(now.year, now.month, now.day);
    final initial = widget.initialRange;
    if (initial != null) {
      _start = _dateOnly(initial.start);
      _end = _dateOnly(initial.end);
      _visibleMonth = DateTime(_end!.year, _end!.month);
    } else {
      _visibleMonth = DateTime(_today.year, _today.month);
    }
  }

  DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  bool get _canGoNext {
    final nextMonth = DateTime(_visibleMonth.year, _visibleMonth.month + 1);
    return !nextMonth.isAfter(DateTime(_today.year, _today.month));
  }

  void _selectDay(DateTime day) {
    setState(() {
      if (_start == null || _end != null) {
        _start = day;
        _end = null;
      } else if (day.isBefore(_start!)) {
        _end = _start;
        _start = day;
      } else {
        _end = day;
      }
    });
  }

  void _applyPreset(DateTime start, DateTime end) {
    setState(() {
      _start = _dateOnly(start);
      _end = _dateOnly(end);
      _visibleMonth = DateTime(_end!.year, _end!.month);
    });
  }

  String _previewText() {
    final fmt = DateFormat('MMM d, yyyy');
    if (_start == null) return 'Tap a start date';
    if (_end == null) return '${fmt.format(_start!)} – Tap end date';
    if (_isSameDay(_start!, _end!)) return fmt.format(_start!);
    return '${DateFormat('MMM d').format(_start!)} – ${fmt.format(_end!)}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final firstOfMonth = DateTime(_visibleMonth.year, _visibleMonth.month, 1);
    final leadingBlanks = firstOfMonth.weekday - 1; // Monday = 0
    final daysInMonth = DateTime(
      _visibleMonth.year,
      _visibleMonth.month + 1,
      0,
    ).day;
    final cellCount = leadingBlanks + daysInMonth;
    final rows = (cellCount / 7).ceil();
    final canApply = _start != null;

    return Dialog(
      backgroundColor: colors.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: colors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Select Date Range',
                  style: AppTextStyles.title(color: colors.textPrimary),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    PhosphorIcons.x,
                    size: 18,
                    color: colors.textSecondary,
                  ),
                  onPressed: () => AppNavigator.pop(context),
                ),
              ],
            ),
            Text(
              _previewText(),
              style: AppTextStyles.label(
                color: _start != null ? colors.accent : colors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _PresetChip(
                  label: 'Last 7d',
                  colors: colors,
                  onTap: () => _applyPreset(
                    _today.subtract(const Duration(days: 6)),
                    _today,
                  ),
                ),
                _PresetChip(
                  label: 'Last 30d',
                  colors: colors,
                  onTap: () => _applyPreset(
                    _today.subtract(const Duration(days: 29)),
                    _today,
                  ),
                ),
                _PresetChip(
                  label: 'This Month',
                  colors: colors,
                  onTap: () => _applyPreset(
                    DateTime(_today.year, _today.month, 1),
                    _today,
                  ),
                ),
                _PresetChip(
                  label: 'This Year',
                  colors: colors,
                  onTap: () => _applyPreset(
                    DateTime(_today.year, 1, 1),
                    _today,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    PhosphorIcons.caretLeft,
                    size: 18,
                    color: colors.textPrimary,
                  ),
                  onPressed: () => setState(() {
                    _visibleMonth = DateTime(
                      _visibleMonth.year,
                      _visibleMonth.month - 1,
                    );
                  }),
                ),
                Text(
                  DateFormat('MMMM yyyy').format(_visibleMonth),
                  style: AppTextStyles.bodyMediumBold(
                    color: colors.textPrimary,
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    PhosphorIcons.caretRight,
                    size: 18,
                    color: _canGoNext
                        ? colors.textPrimary
                        : colors.textDisabled,
                  ),
                  onPressed: _canGoNext
                      ? () => setState(() {
                          _visibleMonth = DateTime(
                            _visibleMonth.year,
                            _visibleMonth.month + 1,
                          );
                        })
                      : null,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                for (final wd in _weekdays)
                  Expanded(
                    child: Center(
                      child: Text(
                        wd,
                        style: AppTextStyles.label(
                          color: colors.textSecondary,
                        ).copyWith(fontSize: 11),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            for (var r = 0; r < rows; r++)
              Row(
                children: [
                  for (var c = 0; c < 7; c++)
                    Expanded(
                      child: _buildDayCell(
                        context,
                        r * 7 + c - leadingBlanks + 1,
                        daysInMonth,
                        colors,
                      ),
                    ),
                ],
              ),
            const SizedBox(height: 14),
            Row(
              children: [
                TextButton(
                  onPressed: () => AppNavigator.pop(context),
                  child: Text(
                    'CANCEL',
                    style: AppTextStyles.labelCaps(color: colors.textSecondary),
                  ),
                ),
                const Spacer(),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.accent,
                    foregroundColor: colors.background,
                    disabledBackgroundColor: colors.surfaceRaised,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: canApply
                      ? () {
                          final start = _start!;
                          final end = _end ?? start;
                          AppNavigator.pop(
                            context,
                            DateTimeRange(start: start, end: end),
                          );
                        }
                      : null,
                  child: Text(
                    'APPLY',
                    style: AppTextStyles.labelCaps(
                      color: canApply
                          ? colors.background
                          : colors.textDisabled,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDayCell(
    BuildContext context,
    int dayNumber,
    int daysInMonth,
    AppColors colors,
  ) {
    if (dayNumber < 1 || dayNumber > daysInMonth) {
      return const SizedBox(height: 36);
    }
    final date = DateTime(_visibleMonth.year, _visibleMonth.month, dayNumber);
    final isFuture = date.isAfter(_today);
    final isStart = _start != null && _isSameDay(date, _start!);
    final isEnd = _end != null && _isSameDay(date, _end!);
    final isEdge = isStart || isEnd;
    final inRange =
        _start != null &&
        _end != null &&
        date.isAfter(_start!) &&
        date.isBefore(_end!);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: isFuture ? null : () => _selectDay(date),
      child: Container(
        height: 36,
        margin: const EdgeInsets.symmetric(vertical: 2),
        decoration: BoxDecoration(
          color: inRange
              ? colors.accent.withValues(alpha: 0.16)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(inRange ? 6 : 0),
        ),
        child: Center(
          child: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: isEdge ? colors.accent : Colors.transparent,
              shape: BoxShape.circle,
              border: _isSameDay(date, _today) && !isEdge
                  ? Border.all(color: colors.accent.withValues(alpha: 0.6))
                  : null,
            ),
            alignment: Alignment.center,
            child: Text(
              '$dayNumber',
              style: AppTextStyles.label(
                color: isEdge
                    ? colors.background
                    : isFuture
                    ? colors.textDisabled
                    : colors.textPrimary,
              ).copyWith(
                fontWeight: isEdge ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PresetChip extends StatelessWidget {
  const _PresetChip({
    required this.label,
    required this.colors,
    required this.onTap,
  });

  final String label;
  final AppColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      label: Text(
        label,
        style: AppTextStyles.label(color: colors.textPrimary).copyWith(
          fontSize: 11,
        ),
      ),
      backgroundColor: colors.surfaceRaised,
      side: BorderSide(color: colors.border),
      visualDensity: VisualDensity.compact,
      onPressed: onTap,
    );
  }
}
