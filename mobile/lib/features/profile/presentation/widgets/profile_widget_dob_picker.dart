import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';
import 'package:trailhead_mobile/shared/widgets/pressable_scale.dart';

enum _DobStep { year, month, day }

/// Three-step Date of Birth picker (Year -> Month -> Day) that prevents
/// selecting future dates and starts at Year selection on first setup.
class ProfileDobPickerDialog extends StatefulWidget {
  const ProfileDobPickerDialog({
    super.key,
    required this.initialDate,
  });

  final DateTime? initialDate;

  @override
  State<ProfileDobPickerDialog> createState() => _ProfileDobPickerDialogState();
}

class _ProfileDobPickerDialogState extends State<ProfileDobPickerDialog> {
  static const _monthNames = [
    'JAN',
    'FEB',
    'MAR',
    'APR',
    'MAY',
    'JUN',
    'JUL',
    'AUG',
    'SEP',
    'OCT',
    'NOV',
    'DEC',
  ];

  late final DateTime _today;
  late final ScrollController _yearScrollController;
  late _DobStep _step;
  late int _year;
  late int _month;
  late int _day;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _today = DateTime(now.year, now.month, now.day);
    final initial = widget.initialDate;
    if (initial == null) {
      _step = _DobStep.year;
      _year = _today.year;
      _month = 1;
      _day = 1;
    } else {
      final clamped = initial.isAfter(_today) ? _today : initial;
      _step = _DobStep.day;
      _year = clamped.year.clamp(1900, _today.year);
      _month = clamped.month;
      _day = clamped.day;
    }

    // Pre-scroll near the active year so the user sees decades above & below.
    final rowIndex = ((_today.year - _year) ~/ 3).clamp(0, 45);
    final initialOffset = (rowIndex > 2 ? (rowIndex - 2) * 46.0 : 0.0);
    _yearScrollController = ScrollController(
      initialScrollOffset: initialOffset,
    );
  }

  @override
  void dispose() {
    _yearScrollController.dispose();
    super.dispose();
  }

  void _selectYear(int year) {
    context.read<HapticsCubit>().selectionClick();
    setState(() {
      _year = year;
      if (_year == _today.year && _month > _today.month) {
        _month = _today.month;
      }
      _clampDay();
      _step = _DobStep.month;
    });
  }

  void _selectMonth(int month) {
    context.read<HapticsCubit>().selectionClick();
    setState(() {
      _month = month;
      _clampDay();
      _step = _DobStep.day;
    });
  }

  void _selectDay(int day) {
    context.read<HapticsCubit>().lightImpact();
    Navigator.of(context).pop(DateTime(_year, _month, day));
  }

  void _clampDay() {
    final maxDays = DateTime(_year, _month + 1, 0).day;
    final maxAllowed =
        (_year == _today.year && _month == _today.month) ? _today.day : maxDays;
    if (_day > maxAllowed) {
      _day = maxAllowed;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Dialog(
      backgroundColor: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: colors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'DATE OF BIRTH',
              style: AppTextStyles.labelCaps(color: colors.accent),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                _stepPill(
                  colors: colors,
                  label: '$_year',
                  active: _step == _DobStep.year,
                  onTap: () => setState(() => _step = _DobStep.year),
                ),
                const SizedBox(width: 8),
                _stepPill(
                  colors: colors,
                  label: _monthNames[_month - 1],
                  active: _step == _DobStep.month,
                  onTap: () => setState(() => _step = _DobStep.month),
                ),
                const SizedBox(width: 8),
                _stepPill(
                  colors: colors,
                  label: _day.toString().padLeft(2, '0'),
                  active: _step == _DobStep.day,
                  onTap: () => setState(() => _step = _DobStep.day),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 316,
              child: TweenAnimationBuilder<double>(
                key: ValueKey(_step),
                tween: Tween<double>(
                  begin: reduceMotion ? 1.0 : 0.0,
                  end: 1.0,
                ),
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                builder: (context, t, child) => Opacity(
                  opacity: t,
                  child: Transform.translate(
                    offset: Offset(0, reduceMotion ? 0 : (1.0 - t) * 8),
                    child: child,
                  ),
                ),
                child: switch (_step) {
                  _DobStep.year => _buildYearGrid(colors),
                  _DobStep.month => _buildMonthGrid(colors),
                  _DobStep.day => _buildDayGrid(colors),
                },
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    'CANCEL',
                    style: AppTextStyles.labelCaps(color: colors.textSecondary),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _stepPill({
    required AppColors colors,
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return PressableScale(
      onTap: () {
        context.read<HapticsCubit>().selectionClick();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: active ? colors.accent : colors.surfaceRaised,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active ? colors.accent : colors.border,
          ),
        ),
        child: Text(
          label,
          style: AppTextStyles.labelCaps(
            color: active ? Colors.white : colors.textPrimary,
          ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
        ),
      ),
    );
  }

  Widget _buildYearGrid(AppColors colors) {
    final years = List<int>.generate(
      _today.year - 1900 + 1,
      (i) => _today.year - i,
    );
    return Stack(
      children: [
        ScrollbarTheme(
          data: ScrollbarThemeData(
            thumbColor: WidgetStatePropertyAll(
              colors.textSecondary.withValues(alpha: 0.45),
            ),
            radius: const Radius.circular(999),
            thickness: const WidgetStatePropertyAll(4),
          ),
          child: Scrollbar(
            controller: _yearScrollController,
            thumbVisibility: true,
            child: GridView.builder(
              controller: _yearScrollController,
              padding: const EdgeInsets.only(right: 10, top: 4, bottom: 16),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 2.1,
              ),
              itemCount: years.length,
              itemBuilder: (context, index) {
                final year = years[index];
                final isSelected = year == _year;
                return PressableScale(
                  onTap: () => _selectYear(year),
                  child: Container(
                    decoration: BoxDecoration(
                      color: isSelected ? colors.accent : colors.surfaceRaised,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected ? colors.accent : colors.border,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '$year',
                      style: AppTextStyles.bodyMediumBold(
                        color: isSelected ? Colors.white : colors.textPrimary,
                      ).copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        // Subtle bottom scroll-fade hint
        Positioned(
          left: 0,
          right: 10,
          bottom: 0,
          height: 24,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    colors.surface.withValues(alpha: 0.0),
                    colors.surface,
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMonthGrid(AppColors colors) {
    return GridView.builder(
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.85,
      ),
      itemCount: 12,
      itemBuilder: (context, index) {
        final month = index + 1;
        final isFuture = _year == _today.year && month > _today.month;
        final isSelected = month == _month && !isFuture;
        return PressableScale(
          onTap: isFuture ? null : () => _selectMonth(month),
          child: Container(
            decoration: BoxDecoration(
              color: isSelected
                  ? colors.accent
                  : isFuture
                  ? Colors.transparent
                  : colors.surfaceRaised,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isSelected
                    ? colors.accent
                    : isFuture
                    ? colors.border.withValues(alpha: 0.35)
                    : colors.border,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              _monthNames[index],
              style: AppTextStyles.labelCaps(
                color: isSelected
                    ? Colors.white
                    : isFuture
                    ? colors.textDisabled
                    : colors.textPrimary,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDayGrid(AppColors colors) {
    final firstDay = DateTime(_year, _month, 1);
    final daysInMonth = DateTime(_year, _month + 1, 0).day;
    final leadingEmpty = firstDay.weekday - 1;
    final cells = <Widget>[
      for (final d in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
        Center(
          child: Text(
            d,
            style: AppTextStyles.label(
              color: colors.textSecondary,
            ).copyWith(fontSize: 11),
          ),
        ),
      for (var i = 0; i < leadingEmpty; i++) const SizedBox.shrink(),
      for (var day = 1; day <= daysInMonth; day++)
        _buildDayCell(colors, day),
    ];

    return GridView.count(
      crossAxisCount: 7,
      mainAxisSpacing: 4,
      crossAxisSpacing: 4,
      childAspectRatio: 1.12,
      physics: const NeverScrollableScrollPhysics(),
      children: cells,
    );
  }

  Widget _buildDayCell(AppColors colors, int day) {
    final date = DateTime(_year, _month, day);
    final isFuture = date.isAfter(_today);
    final isSelected =
        widget.initialDate != null &&
        !isFuture &&
        widget.initialDate!.year == _year &&
        widget.initialDate!.month == _month &&
        widget.initialDate!.day == day;

    return PressableScale(
      onTap: isFuture ? null : () => _selectDay(day),
      child: Container(
        decoration: BoxDecoration(
          color: isSelected
              ? colors.accent
              : isFuture
              ? Colors.transparent
              : colors.surfaceRaised,
          shape: BoxShape.circle,
          border: Border.all(
            color: isSelected
                ? colors.accent
                : isFuture
                ? colors.border.withValues(alpha: 0.35)
                : Colors.transparent,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          '$day',
          style: AppTextStyles.bodyMediumBold(
            color: isSelected
                ? Colors.white
                : isFuture
                ? colors.textDisabled
                : colors.textPrimary,
          ).copyWith(
            fontSize: 12,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}
