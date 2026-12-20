import 'dart:async';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';
import 'package:google_fonts/google_fonts.dart';

class HomeDistanceChart extends StatefulWidget {
  final List<double> chartData;
  final AppColors colors;
  final bool useMiles;
  final Widget? leading;

  const HomeDistanceChart({
    super.key,
    this.leading,
    required this.chartData,
    required this.colors,
    required this.useMiles,
  });

  @override
  State<HomeDistanceChart> createState() => HomeDistanceChartState();
}

class HomeDistanceChartState extends State<HomeDistanceChart> {
  int? _touchedIndex;
  Timer? _reset;
  bool _revealed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _revealed = true);
    });
  }

  @override
  void dispose() {
    _reset?.cancel();
    super.dispose();
  }

  void _selectDay(int index) {
    _reset?.cancel();
    if (_touchedIndex != index) setState(() => _touchedIndex = index);
  }

  void _clearAfterDelay() {
    _reset?.cancel();
    _reset = Timer(const Duration(seconds: 2), () {
      setState(() => _touchedIndex = null);
    });
  }

  void _onTouch(FlTouchEvent event, BarTouchResponse? response) {
    final index = response?.spot?.touchedBarGroupIndex;
    if (event.isInterestedForInteractions && index != null) {
      _selectDay(index);
    } else if (_touchedIndex != null) {
      _clearAfterDelay();
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final colors = widget.colors;
    final useMiles = widget.useMiles;
    final unitStr = useMiles ? 'MI' : 'KM';
    final double conversion = useMiles ? 0.621371 : 1.0;

    final convertedData = widget.chartData.map((d) => d * conversion).toList();
    final double maxVal = convertedData.fold<double>(
      0.0,
      (prev, val) => val > prev ? val : prev,
    );
    final double maxY = maxVal > 6.0 ? (maxVal * 1.25) : 8.0;

    final todayWeekday = DateTime.now().weekday - 1; // 0 = Mon, 6 = Sun
    const weekdays = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
    const shortDays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            if (widget.leading != null) widget.leading!,
            Text(
              _touchedIndex != null
                  ? '${weekdays[_touchedIndex!]}: ${convertedData[_touchedIndex!].toStringAsFixed(1)} $unitStr'
                  : (maxVal > 0
                        ? 'PEAK: ${maxVal.toStringAsFixed(1)} $unitStr'
                        : 'NO RUNS THIS WEEK'),
              style: AppTextStyles.labelCaps(
                color: _touchedIndex != null
                    ? colors.accent
                    : colors.textSecondary,
              ).copyWith(fontSize: 11),
            ),
          ],
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 70,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final rodWidth = constraints.maxWidth / 7 * .76;
              return BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: maxY,
                  minY: 0,
                  barTouchData: BarTouchData(
                    enabled: true,
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipColor: (_) => colors.surfaceRaised,
                      tooltipMargin: 6,
                      fitInsideHorizontally: true,
                      fitInsideVertically: true,
                      tooltipPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      tooltipBorder: BorderSide(
                        color: colors.border.withValues(alpha: 0.5),
                        width: 1,
                      ),
                      getTooltipItem: (group, groupIndex, rod, rodIndex) {
                        final val = convertedData[group.x];
                        return BarTooltipItem(
                          '${weekdays[group.x]}\n',
                          AppTextStyles.labelCaps(
                            color: colors.textSecondary,
                          ).copyWith(fontSize: 10),
                          children: [
                            TextSpan(
                              text: '${val.toStringAsFixed(1)} $unitStr',
                              style: GoogleFonts.barlowCondensed(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: colors.textPrimary,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    touchCallback: _onTouch,
                    touchExtraThreshold: EdgeInsets.symmetric(
                      horizontal: rodWidth * .15,
                      vertical: 8,
                    ),
                  ),
                  titlesData: const FlTitlesData(show: false),
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  barGroups: List.generate(7, (index) {
                    final val = convertedData[index];
                    final isTouched = index == _touchedIndex;

                    return BarChartGroupData(
                      x: index,
                      barRods: [
                        BarChartRodData(
                          toY: _revealed || reduced ? val : 0,
                          color: isTouched || index == todayWeekday
                              ? colors.accent
                              : colors.textPrimary,
                          width: rodWidth,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(4),
                          ),
                          backDrawRodData: BackgroundBarChartRodData(
                            show: val == 0,
                            toY: maxY * .03,
                            color: index == todayWeekday || isTouched
                                ? colors.accent
                                : colors.border,
                          ),
                        ),
                      ],
                    );
                  }),
                ),
                curve: Curves.easeOutCubic,
                duration: reduced
                    ? Duration.zero
                    : const Duration(milliseconds: 280),
              );
            },
          ),
        ),
        // Match the seven equally spaced bar centers, including empty days.
        Row(
          textDirection: TextDirection.ltr,
          children: List.generate(7, (index) {
            final selected = index == _touchedIndex;
            final highlighted = selected || index == todayWeekday;
            return Expanded(
              child: Semantics(
                button: true,
                selected: selected,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    _selectDay(index);
                    _clearAfterDelay();
                  },
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44),
                    child: Center(
                      child: Text(
                        shortDays[index],
                        semanticsLabel:
                            '${weekdays[index]} ${convertedData[index].toStringAsFixed(1)} $unitStr',
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 11,
                          fontWeight: highlighted
                              ? FontWeight.bold
                              : FontWeight.w500,
                          color: highlighted
                              ? colors.accent
                              : colors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }
}
