import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../shared/state_management/global/ai_config_cubit.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/theme/app_text_styles.dart';
import '../domain/ai_config.dart';
import '../domain/ai_privacy.dart';
import '../state_management/ai_privacy_cubit.dart';

class PrivacyPanel extends StatelessWidget {
  const PrivacyPanel({super.key});

  String size(int? bytes) => bytes == null
      ? 'Unavailable'
      : bytes == 0
      ? '0 B'
      : bytes < 100000
      ? '$bytes B'
      : '${(bytes / 1000000).toStringAsFixed(1)} MB';

  AppColors _colorsOf(BuildContext context) =>
      Theme.of(context).extension<AppColors>() ??
      (Theme.of(context).brightness == Brightness.dark
          ? AppColors.dark
          : AppColors.light);

  Future<void> _removeKeys(BuildContext context) async {
    final colors = _colorsOf(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: colors.surface,
        title: Text(
          'Remove all provider keys?',
          style: AppTextStyles.title(color: colors.textPrimary),
        ),
        content: Text(
          'Cloud processing and profile sharing will turn off. You will need to re-enter each key to use it again. This does not revoke keys at the provider.',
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
              'Remove keys',
              style: AppTextStyles.bodyMediumBold(color: colors.error),
            ),
          ),
        ],
      ),
    );
    if (yes != true || !context.mounted) return;
    final ok = await context.read<AiConfigCubit>().removeKeys();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? 'Provider keys removed.'
                : 'Could not confirm removal. Please retry.',
          ),
        ),
      );
    }
  }

  Future<void> _export(BuildContext context) async {
    final colors = _colorsOf(context);
    final approved = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: colors.surface,
        title: Text(
          'Export AI data?',
          style: AppTextStyles.title(color: colors.textPrimary),
        ),
        content: Text(
          'The JSON file includes private journal entries, memories, training plans, activity analyses and usage totals. Anyone with the file can read it. Choose a trusted location.',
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
              'Choose location',
              style: AppTextStyles.bodyMediumBold(color: colors.accent),
            ),
          ),
        ],
      ),
    );
    if (!context.mounted || approved != true) return;
    final message = await context.read<PrivacyCubit>().export();
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = _colorsOf(context);
    final config = context.watch<AiConfigCubit>().state;
    final location = switch (config.mode) {
      AiMode.disabled => 'AI disabled',
      AiMode.local => 'On this device',
      AiMode.cloud =>
        config.isConfigured
            ? 'Cloud · ${config.provider}'
            : 'Cloud · missing API key',
    };
    TextStyle numericBody() => AppTextStyles.bodyMedium(
      color: colors.textSecondary,
    ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    return BlocProvider(
      create: (context) => PrivacyCubit(context.read<PrivacyRepository>()),
      child: Builder(
        builder: (context) => ExpansionTile(
          shape: const Border(),
          collapsedShape: const Border(),
          iconColor: colors.textSecondary,
          collapsedIconColor: colors.textSecondary,
          title: Text(
            'Processing and storage',
            style: AppTextStyles.bodyLargeBold(color: colors.textPrimary),
          ),
          subtitle: Text(
            location,
            style: AppTextStyles.bodyMedium(color: colors.textSecondary),
          ),
          onExpansionChanged: (open) {
            if (open) context.read<PrivacyCubit>().refresh();
          },
          children: [
            BlocBuilder<PrivacyCubit, PrivacySnapshot?>(
              builder: (context, s) {
                if (s == null) {
                  return LinearProgressIndicator(
                    color: colors.accent,
                    backgroundColor: colors.surfaceRaised,
                  );
                }
                final date = s.lastCloud;
                final locale = MaterialLocalizations.of(context);
                return Column(
                  children: [
                    ListTile(
                      title: Text(
                        'Model files',
                        style: AppTextStyles.bodyLarge(
                          color: colors.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        [
                          if (s.models.isNotEmpty) s.models.join(', '),
                          '${size(s.modelBytes)} installed · ${size(s.partialBytes)} unfinished',
                        ].join('\n'),
                        style: numericBody(),
                      ),
                    ),
                    ListTile(
                      title: Text(
                        'Workout voice',
                        style: AppTextStyles.bodyLarge(
                          color: colors.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        '${size(s.voiceBytes)} assets · ${size(s.cacheBytes)} cached',
                        style: numericBody(),
                      ),
                    ),
                    ListTile(
                      title: Text(
                        'Personal data',
                        style: AppTextStyles.bodyLarge(
                          color: colors.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        '${s.memories ?? "Unknown"} memories · ${s.analyses ?? "Unknown"} analyses\nChat stays in session memory. Reports are calculated on demand.',
                        style: numericBody(),
                      ),
                    ),
                    if (s.permissions.isNotEmpty)
                      ListTile(
                        title: Text(
                          'Workout permissions',
                          style: AppTextStyles.bodyLarge(
                            color: colors.textPrimary,
                          ),
                        ),
                        subtitle: Text(
                          s.permissions.join('\n'),
                          style: AppTextStyles.bodyMedium(
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                    ListTile(
                      title: Text(
                        'Model usage since this update',
                        style: AppTextStyles.bodyLarge(
                          color: colors.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        '${s.local} validated local analyses · ${s.cloud} cloud replies\nLast cloud reply: ${date == null ? "None recorded" : "${locale.formatMediumDate(date)} ${locale.formatTimeOfDay(TimeOfDay.fromDateTime(date))}"}',
                        style: numericBody(),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    TextButton(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(44, 44),
                      ),
                      onPressed: context.read<PrivacyCubit>().refresh,
                      child: Text(
                        'Refresh totals',
                        style: AppTextStyles.bodyMediumBold(
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(44, 44),
                      ),
                      onPressed: () => _export(context),
                      child: Text(
                        'Export AI data',
                        style: AppTextStyles.bodyMediumBold(
                          color: colors.accent,
                        ),
                      ),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(44, 44),
                      ),
                      onPressed: () => _removeKeys(context),
                      child: Text(
                        'Remove all provider keys',
                        style: AppTextStyles.bodyMediumBold(
                          color: colors.error,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
