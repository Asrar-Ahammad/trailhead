import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../data/training_journal.dart';
import '../../../core/di/dependency_injection.dart';
import '../../../shared/state_management/global/audio_cubit_ui_sounds.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/theme/app_text_styles.dart';

class JournalScreen extends StatefulWidget {
  const JournalScreen(this.id, {super.key});
  final String id;
  @override
  State<JournalScreen> createState() => _JournalScreenState();
}

class _JournalScreenState extends State<JournalScreen> {
  final journal = getIt<TrainingJournal>();
  late final Future<Map<String, dynamic>> load = journal.read(widget.id);
  bool busy = false;

  void _playToggleSound() {
    try {
      context.read<AudioCubit>().playToggleSwitch();
    } catch (_) {}
  }

  AppColors _colorsOf(BuildContext context) =>
      Theme.of(context).extension<AppColors>() ??
      (Theme.of(context).brightness == Brightness.dark
          ? AppColors.dark
          : AppColors.light);

  Future<void> submit(Map<String, dynamic>? data) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      if (data == null) {
        await journal.delete(widget.id);
      } else {
        await journal.save(widget.id, data);
      }
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not update protected notes.')),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _confirmDelete(AppColors colors) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: colors.surface,
        title: Text(
          'Delete this journal entry?',
          style: AppTextStyles.title(color: colors.textPrimary),
        ),
        content: Text(
          'Your saved activity will remain unchanged.',
          style: AppTextStyles.bodyMedium(color: colors.textSecondary),
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
            onPressed: () => Navigator.pop(c),
            child: Text(
              'Cancel',
              style: AppTextStyles.bodyMediumBold(color: colors.textSecondary),
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
            onPressed: () => Navigator.pop(c, true),
            child: Text(
              'Delete',
              style: AppTextStyles.bodyMediumBold(color: colors.error),
            ),
          ),
        ],
      ),
    );
    if (yes == true && mounted) await submit(null);
  }

  Widget _sectionLabel(String text, AppColors colors, {double top = AppSpacing.lg}) =>
      Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.xs,
          top,
          AppSpacing.xs,
          AppSpacing.sm,
        ),
        child: Text(text, style: AppTextStyles.labelCaps(color: colors.accent)),
      );

  Widget _card(Widget child, AppColors colors) => Container(
    padding: const EdgeInsets.all(AppSpacing.md),
    decoration: BoxDecoration(
      color: colors.surface,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(
        color: colors.border.withValues(alpha: 0.6),
        width: 1,
      ),
    ),
    child: child,
  );

  Widget _scaleRow(
    String label,
    Map<String, dynamic> data,
    AppColors colors,
    bool reduceMotion,
  ) {
    final selected = data[label] as int?;
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 160);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: AppTextStyles.bodyLargeBold(color: colors.textPrimary),
              ),
            ),
            Text(
              selected == null ? '—' : '$selected / 5',
              style: AppTextStyles.label(
                color: selected == null ? colors.textDisabled : colors.accent,
              ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            for (int i = 1; i <= 5; i++) ...[
              if (i > 1) const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: busy
                        ? null
                        : () {
                            _playToggleSound();
                            setState(() => data[label] = selected == i ? null : i);
                          },
                    child: AnimatedContainer(
                      duration: duration,
                      curve: Curves.easeOutCubic,
                      constraints: const BoxConstraints(minHeight: 44),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: selected == i
                            ? colors.accent.withValues(alpha: 0.16)
                            : colors.surfaceRaised,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: selected == i
                              ? colors.accent
                              : colors.border.withValues(alpha: 0.6),
                          width: selected == i ? 1.5 : 1,
                        ),
                      ),
                      child: Text(
                        '$i',
                        style: AppTextStyles.bodyLargeBold(
                          color: selected == i
                              ? colors.accent
                              : colors.textPrimary,
                        ).copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _discomfortSelector(
    Map<String, dynamic> data,
    AppColors colors,
    bool reduceMotion,
  ) {
    final value = data['discomfort'] as bool?;
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 160);
    final options = <(String, bool?)>[
      ('Not noted', null),
      ('No', false),
      ('Yes', true),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Felt discomfort',
          style: AppTextStyles.bodyLargeBold(color: colors.textPrimary),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            for (int i = 0; i < options.length; i++) ...[
              if (i > 0) const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: busy
                        ? null
                        : () {
                            _playToggleSound();
                            setState(() => data['discomfort'] = options[i].$2);
                          },
                    child: AnimatedContainer(
                      duration: duration,
                      curve: Curves.easeOutCubic,
                      constraints: const BoxConstraints(minHeight: 44),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: value == options[i].$2
                            ? (options[i].$2 == true
                                  ? colors.warning.withValues(alpha: 0.16)
                                  : colors.accent.withValues(alpha: 0.14))
                            : colors.surfaceRaised,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: value == options[i].$2
                              ? (options[i].$2 == true
                                    ? colors.warning
                                    : colors.accent)
                              : colors.border.withValues(alpha: 0.6),
                          width: value == options[i].$2 ? 1.5 : 1,
                        ),
                      ),
                      child: Text(
                        options[i].$1,
                        style: AppTextStyles.bodyMediumBold(
                          color: value == options[i].$2
                              ? (options[i].$2 == true
                                    ? colors.warning
                                    : colors.accent)
                              : colors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  InputDecoration _inputDecoration(String label, String hint, AppColors colors) =>
      InputDecoration(
        labelText: label,
        hintText: hint,
        labelStyle: AppTextStyles.bodyMedium(color: colors.textSecondary),
        hintStyle: AppTextStyles.bodyMedium(color: colors.textDisabled),
        counterStyle: AppTextStyles.label(color: colors.textSecondary)
            .copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
        filled: true,
        fillColor: colors.surfaceRaised,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colors.border.withValues(alpha: 0.6)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colors.accent, width: 1.5),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final colors = _colorsOf(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return FutureBuilder<Map<String, dynamic>>(
      future: load,
      builder: (context, snapshot) {
        final data = snapshot.data;
        final hasExisting = data?['updatedAt'] != null;
        return Scaffold(
          backgroundColor: colors.background,
          appBar: AppBar(
            backgroundColor: colors.surface,
            elevation: 0,
            title: Text(
              'TRAINING JOURNAL',
              style: AppTextStyles.retroLabelLarge(color: colors.textPrimary),
            ),
            actions: [
              if (hasExisting)
                IconButton(
                  tooltip: 'Delete entry',
                  constraints: const BoxConstraints(
                    minWidth: 44,
                    minHeight: 44,
                  ),
                  icon: Icon(
                    Icons.delete_outline,
                    color: busy ? colors.textDisabled : colors.error,
                  ),
                  onPressed: busy ? null : () => _confirmDelete(colors),
                ),
            ],
          ),
          body: SafeArea(
            child: snapshot.hasError
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Text(
                        'Protected notes are unavailable.',
                        style: AppTextStyles.bodyLarge(
                          color: colors.textSecondary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : data == null
                ? Center(
                    child: CircularProgressIndicator(color: colors.accent),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.md,
                      AppSpacing.md,
                      AppSpacing.xl,
                    ),
                    children: [
                      _sectionLabel('CHECK-IN', colors, top: AppSpacing.xs),
                      _card(
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (
                              int i = 0;
                              i < TrainingJournal.scales.length;
                              i++
                            ) ...[
                              if (i > 0) ...[
                                const SizedBox(height: AppSpacing.md),
                                Divider(
                                  height: 1,
                                  color: colors.border.withValues(alpha: 0.5),
                                ),
                                const SizedBox(height: AppSpacing.md),
                              ],
                              _scaleRow(
                                TrainingJournal.scales[i],
                                data,
                                colors,
                                reduceMotion,
                              ),
                            ],
                            const SizedBox(height: AppSpacing.md),
                            Divider(
                              height: 1,
                              color: colors.border.withValues(alpha: 0.5),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            _discomfortSelector(data, colors, reduceMotion),
                          ],
                        ),
                        colors,
                      ),
                      _sectionLabel('NOTES & TAGS', colors),
                      _card(
                        Column(
                          children: [
                            TextFormField(
                              initialValue: data['notes'] as String?,
                              maxLength: 1000,
                              maxLines: 4,
                              style: AppTextStyles.bodyLarge(
                                color: colors.textPrimary,
                              ),
                              decoration: _inputDecoration(
                                'How did it feel?',
                                'Write optional notes about pacing, weather, or energy…',
                                colors,
                              ),
                              onChanged: (v) => data['notes'] = v,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            TextFormField(
                              initialValue: data['tags'] as String?,
                              maxLength: 100,
                              maxLines: 1,
                              style: AppTextStyles.bodyLarge(
                                color: colors.textPrimary,
                              ),
                              decoration: _inputDecoration(
                                'Tags',
                                'tempo, hills, morning',
                                colors,
                              ),
                              onChanged: (v) => data['tags'] = v,
                            ),
                          ],
                        ),
                        colors,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: colors.accent,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(double.infinity, 52),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          onPressed: busy ? null : () => submit(data),
                          child: busy
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  'Save entry',
                                  style: AppTextStyles.bodyLargeBold(
                                    color: Colors.white,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }
}
