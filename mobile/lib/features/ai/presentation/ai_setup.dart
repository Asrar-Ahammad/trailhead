import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../shared/state_management/global/ai_config_cubit.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/theme/app_text_styles.dart';
import '../domain/ai_config.dart';
import '../domain/ai_recommendation.dart';
import 'local_models.dart';
import 'memory_panel.dart';
import 'voice_panel.dart';
import 'privacy_panel.dart';

class AiSetup extends StatefulWidget {
  const AiSetup(this.resources, {super.key});
  final Future<Map<String, dynamic>> Function() resources;
  @override
  State<AiSetup> createState() => _SetupState();
}

class _SetupState extends State<AiSetup> {
  int step = 0;
  late final recommendation = widget
      .resources()
      .then(recommendedTier)
      .catchError((_) => 'Essential');
  static const labels = [
    'Private coaching',
    'Goals and memory',
    'Choose a model',
    'Workout voice',
    'Review your choices',
  ];
  @override
  Widget build(BuildContext context) {
    final colors =
        Theme.of(context).extension<AppColors>() ??
        (Theme.of(context).brightness == Brightness.dark
            ? AppColors.dark
            : AppColors.light);
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final config = context.watch<AiConfigCubit>().state;
    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: colors.surface,
        elevation: 0,
        title: Text(
          'Optional setup',
          style: AppTextStyles.title(color: colors.textPrimary),
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Close',
              style: AppTextStyles.bodyMediumBold(color: colors.textSecondary),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            LinearProgressIndicator(
              value: (step + 1) / labels.length,
              color: colors.accent,
              backgroundColor: colors.surfaceRaised,
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: reducedMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeOutCubic,
                child: ListView(
                  key: ValueKey(step),
                  padding: const EdgeInsets.all(AppSpacing.md),
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        labels[step],
                        style: AppTextStyles.headline(
                          color: colors.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        'Step ${step + 1} of ${labels.length} · Changes save as you go',
                        style: AppTextStyles.bodyMedium(
                          color: colors.textSecondary,
                        ).copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    if (step == 0) ...[
                      Text(
                        'Tracking works without AI. Local analysis keeps activity data on this device. Downloads start only when you choose them.',
                        style: AppTextStyles.bodyMedium(
                          color: colors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      if (config.mode != AiMode.local)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            style: TextButton.styleFrom(
                              minimumSize: const Size(44, 44),
                            ),
                            onPressed: () => context
                                .read<AiConfigCubit>()
                                .updateConfig(mode: AiMode.local),
                            child: Text(
                              'Use on-device processing',
                              style: AppTextStyles.bodyMediumBold(
                                color: colors.accent,
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: AppSpacing.sm),
                      TextFormField(
                        initialValue: config.assistant,
                        maxLength: 32,
                        style: AppTextStyles.bodyLarge(
                          color: colors.textPrimary,
                        ),
                        decoration: InputDecoration(
                          labelText: 'Assistant name',
                          labelStyle: AppTextStyles.bodyMedium(
                            color: colors.textSecondary,
                          ),
                          counterStyle: AppTextStyles.label(
                            color: colors.textSecondary,
                          ),
                        ),
                        onChanged: (v) => context
                            .read<AiConfigCubit>()
                            .updateConfig(
                              assistant: v.trim().isEmpty ? 'Coach' : v.trim(),
                            ),
                      ),
                    ],
                    if (step == 1) ...[
                      Text(
                        'Choose a coaching style. To save a goal, enable memory and select Fitness goals.',
                        style: AppTextStyles.bodyMedium(
                          color: colors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      const MemoryPanel(),
                    ],
                    if (step == 2) ...[
                      FutureBuilder<String>(
                        future: recommendation,
                        builder: (_, s) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            'Suggested · ${s.data ?? "Checking device…"}',
                            style: AppTextStyles.bodyLargeBold(
                              color: colors.textPrimary,
                            ),
                          ),
                          subtitle: Text(
                            'Based on current memory, storage and power status. Essential works without downloads.',
                            style: AppTextStyles.bodyMedium(
                              color: colors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                      const LocalModels(),
                    ],
                    if (step == 3) const VoicePanel(),
                    if (step == 4) ...[
                      Text(
                        'Assistant · ${config.assistant}',
                        style: AppTextStyles.bodyLargeBold(
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      const PrivacyPanel(),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'You can change these choices in AI configuration at any time.',
                        style: AppTextStyles.bodyMedium(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Container(
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border(top: BorderSide(color: colors.border)),
              ),
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  if (step > 0)
                    TextButton(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(44, 44),
                      ),
                      onPressed: () => setState(() => step--),
                      child: Text(
                        'Back',
                        style: AppTextStyles.bodyLargeBold(
                          color: colors.textSecondary,
                        ),
                      ),
                    ),
                  const Spacer(),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.accent,
                      foregroundColor: colors.surface,
                      minimumSize: const Size(96, 48),
                    ),
                    onPressed: () => step == labels.length - 1
                        ? Navigator.pop(context)
                        : setState(() => step++),
                    child: Text(
                      step == labels.length - 1 ? 'Done' : 'Next',
                      style: AppTextStyles.bodyLargeBold(color: colors.surface),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
