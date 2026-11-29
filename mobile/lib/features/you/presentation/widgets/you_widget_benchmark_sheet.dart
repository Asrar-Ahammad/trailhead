import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:trailhead_mobile/shared/navigation/app_navigator.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/widgets/form_bottom_sheet.dart';
import 'package:trailhead_mobile/shared/widgets/form_sheet_number_field.dart';
import '../../../stats/state_management/stats_bloc_edit_record.dart';

class BenchmarkSheet extends StatefulWidget {
  const BenchmarkSheet({super.key, required this.colors});

  final AppColors colors;

  static Future<void> show(BuildContext context, AppColors colors) {
    final createEditor = context.read<CreateRecordEditor>();
    return FormBottomSheet.show<void>(
      context,
      colors: colors,
      builder: (_) => BlocProvider(
        create: (_) => createEditor(),
        child: BenchmarkSheet(colors: colors),
      ),
    );
  }

  @override
  State<BenchmarkSheet> createState() => _BenchmarkSheetState();
}

class _BenchmarkSheetState extends State<BenchmarkSheet> {
  static const _categories = ['1k', '1 mile', '5k', '10k', 'half', 'marathon'];
  final _minutes = TextEditingController(text: '22');
  final _seconds = TextEditingController(text: '30');
  String _category = '5k';

  @override
  void dispose() {
    _minutes.dispose();
    _seconds.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    try {
      await context.read<RecordEditorBloc>().addBenchmark(
        _category,
        _minutes.text,
        _seconds.text,
      );
      if (mounted && ModalRoute.of(context)?.isCurrent == true)
        AppNavigator.pop(context);
    } catch (error) {
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to add PR: $error')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final saving = context.watch<RecordEditorBloc>().state;
    return FormBottomSheet(
      colors: colors,
      title: 'LOG MANUAL RECORD',
      closeTooltip: 'Close benchmark editor',
      submitLabel: 'SAVE BENCHMARK',
      onSubmit: saving ? null : _save,
      children: [
        FormSheetSectionLabel('BENCHMARK DISTANCE', colors: colors),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final category in _categories)
              ChoiceChip(
                label: Text(category.toUpperCase()),
                labelStyle: GoogleFonts.spaceGrotesk(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: _category == category
                      ? colors.surface
                      : colors.textPrimary,
                ),
                selected: _category == category,
                selectedColor: colors.accent,
                backgroundColor: colors.surfaceRaised,
                showCheckmark: false,
                onSelected: saving
                    ? null
                    : (selected) {
                        if (selected) setState(() => _category = category);
                      },
              ),
          ],
        ),
        const SizedBox(height: 20),
        FormSheetSectionLabel('ACHIEVED TIME', colors: colors),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: FormSheetNumberField(
                label: 'MINUTES',
                controller: _minutes,
                colors: colors,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FormSheetNumberField(
                label: 'SECONDS',
                controller: _seconds,
                colors: colors,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
