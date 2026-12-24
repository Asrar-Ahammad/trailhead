import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:trailhead_mobile/features/ai/state_management/milestone_cubit.dart';

import '../../../core/di/dependency_injection.dart';
import '../../../shared/navigation/app_navigator.dart';
import '../../../shared/state_management/global/ai_config_cubit.dart';
import '../../../shared/state_management/global/audio_cubit_ui_sounds.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/theme/app_text_styles.dart';
import '../../run_tracking/application/run_analysis_service.dart';
import '../data/coach_memory.dart';
import '../data/model_library.dart';
import '../data/nightly_memory_sync.dart';
import '../data/training_journal.dart';
import 'ai_setup.dart';
import 'dashboard_overview.dart';
import 'local_models.dart';
import 'memory_panel.dart';
import 'plan_screen.dart';
import 'privacy_panel.dart';
import 'report_screen.dart';
import 'voice_panel.dart';

Future<void> _pushScreen(BuildContext context, Widget screen) {
  return AppNavigator.push<void>(
    context,
    MediaQuery.disableAnimationsOf(context)
        ? PageRouteBuilder<void>(
            transitionDuration: Duration.zero,
            reverseTransitionDuration: Duration.zero,
            pageBuilder: (_, _, _) => screen,
          )
        : AppNavigator.materialPageRoute<void>(builder: (_) => screen),
  );
}

AppColors _colorsOf(BuildContext context) =>
    Theme.of(context).extension<AppColors>() ??
    (Theme.of(context).brightness == Brightness.dark
        ? AppColors.dark
        : AppColors.light);

void _playToggleSound(BuildContext context) {
  try {
    context.read<AudioCubit>().playToggleSwitch();
  } catch (_) {}
}

class IntelligenceEntry extends StatelessWidget {
  const IntelligenceEntry({super.key});

  @override
  Widget build(BuildContext context) {
    if (!getIt.isRegistered<ModelLibrary>()) return const SizedBox.shrink();
    final colors = _colorsOf(context);
    return BlocBuilder<ModelLibrary, LibraryState>(
      bloc: getIt<ModelLibrary>(),
      builder: (context, state) => ListTile(
        title: Text(
          'On-device intelligence',
          style: AppTextStyles.bodyLargeBold(color: colors.textPrimary),
        ),
        subtitle: Text(
          state.task == null
              ? state.active ?? 'Essential · No download'
              : '${state.task} · ${(state.progress * 100).round()}%',
          style: AppTextStyles.bodyMedium(color: colors.textSecondary).copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        trailing: Icon(Icons.chevron_right, color: colors.textSecondary),
        onTap: () => _pushScreen(
          context,
          IntelligenceScreen(resources: getIt<ModelLibrary>().resources),
        ),
      ),
    );
  }
}

class IntelligenceScreen extends StatelessWidget {
  const IntelligenceScreen({super.key, required this.resources});

  final Future<Map<String, dynamic>> Function() resources;

  Future<void> _clear(BuildContext context, bool journal) async {
    final colors = _colorsOf(context);
    final yes = await AppNavigator.dialog<bool>(
      context,
      (c) => AlertDialog(
        backgroundColor: colors.surface,
        title: Text(
          journal
              ? 'Clear all journal entries?'
              : 'Delete saved activity analyses?',
          style: AppTextStyles.title(color: colors.textPrimary),
        ),
        content: Text(
          'Activities and routes will remain. This cannot be undone.',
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
    if (yes != true) return;
    try {
      if (journal) {
        await getIt<TrainingJournal>().clear();
      } else {
        await getIt<RunAnalysisService>().clearAll();
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Deleted from this device.')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not complete deletion.')),
        );
      }
    }
  }

  Widget _buildSetupGroup(
    BuildContext context,
    AppColors colors,
    String assistantName,
  ) {
    final hasLibrary = getIt.isRegistered<ModelLibrary>();
    final hasAnalysis = getIt.isRegistered<RunAnalysisService>();
    final divider = _rowDivider(colors);

    return _SettingsCard(
      colors: colors,
      child: Column(
        children: [
          if (hasLibrary) ...[
            Builder(
              builder: (context) {
                final library = getIt<ModelLibrary>();
                return BlocBuilder<ModelLibrary, LibraryState>(
                  bloc: library,
                  builder: (context, libState) {
                    final subtitle = libState.task != null
                        ? '${libState.task} · ${(libState.progress * 100).round()}%'
                        : libState.active != null
                            ? '${libState.active} · ${library.power.label}'
                            : 'Essential · No download';
                    return _NavRow(
                      icon: Icons.memory_rounded,
                      title: 'On-device models',
                      subtitle: subtitle,
                      colors: colors,
                      tabularFigures: libState.task != null,
                      onTap: () =>
                          _pushScreen(context, const _LocalModelsScreen()),
                    );
                  },
                );
              },
            ),
            divider,
          ],
          _NavRow(
            icon: Icons.auto_awesome_rounded,
            title: 'Set up $assistantName',
            subtitle: 'Compatibility & provider options',
            colors: colors,
            onTap: () => _pushScreen(context, AiSetup(resources)),
          ),
          if (hasAnalysis) ...[
            divider,
            StatefulBuilder(
              builder: (context, update) {
                final analysis = getIt<RunAnalysisService>();
                return SwitchListTile(
                  secondary: _IconBadge(
                    icon: Icons.bolt_rounded,
                    color: colors.accent,
                    background: colors.accent.withValues(alpha: 0.14),
                  ),
                  title: Text(
                    'Auto-analyze activities',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.bodyLargeBold(
                      color: colors.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    'Analyze right after a workout finishes',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.bodyMedium(
                      color: colors.textSecondary,
                    ),
                  ),
                  activeThumbColor: colors.accent,
                  value: analysis.automatic,
                  onChanged: (value) async {
                    _playToggleSound(context);
                    await analysis.setAutomatic(value);
                    if (context.mounted) update(() {});
                  },
                );
              },
            ),
          ],
          if (hasLibrary) ...[
            divider,
            Builder(
              builder: (context) {
                final library = getIt<ModelLibrary>();
                return BlocBuilder<ModelLibrary, LibraryState>(
                  bloc: library,
                  builder: (context, libState) => StatefulBuilder(
                    builder: (context, update) => SwitchListTile(
                      secondary: _IconBadge(
                        icon: Icons.wifi_rounded,
                        color: colors.accent,
                        background: colors.accent.withValues(alpha: 0.14),
                      ),
                      title: Text(
                        'Wi-Fi only downloads',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodyLargeBold(
                          color: colors.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        'Models and offline voice downloads',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodyMedium(
                          color: colors.textSecondary,
                        ),
                      ),
                      activeThumbColor: colors.accent,
                      value: library.wifiOnly,
                      onChanged: libState.task != null || library.engine.busy
                          ? null
                          : (value) async {
                              _playToggleSound(context);
                              await library.preferences.setBool(
                                'ai_wifi_only',
                                value,
                              );
                              if (context.mounted) update(() {});
                            },
                    ),
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCoachingGroup(BuildContext context, AppColors colors) {
    final divider = _rowDivider(colors);
    return _SettingsCard(
      colors: colors,
      child: Column(
        children: [
          _NavRow(
            icon: Icons.insights_rounded,
            title: 'Training reports',
            subtitle: 'Weekly & monthly insights',
            colors: colors,
            onTap: () => _pushScreen(context, const ReportScreen()),
          ),
          divider,
          _NavRow(
            icon: Icons.calendar_month_rounded,
            title: 'Training plan',
            subtitle: 'Schedule & track sessions',
            colors: colors,
            onTap: () => _pushScreen(context, const PlanScreen()),
          ),
          divider,
          StatefulBuilder(
            builder: (context, refresh) {
              final coachMemory = getIt.isRegistered<CoachMemory>()
                  ? getIt<CoachMemory>()
                  : null;
              final nightly = getIt.isRegistered<NightlyMemorySync>()
                  ? getIt<NightlyMemorySync>()
                  : null;
              return _NavRow(
                icon: Icons.psychology_rounded,
                title: 'Coaching style & memory',
                subtitle: memoryStatusLabel(coachMemory, nightly),
                colors: colors,
                onTap: () async {
                  await _pushScreen(context, const MemoryScreen());
                  if (context.mounted) refresh(() {});
                },
              );
            },
          ),
          divider,
          BlocBuilder<MilestoneCubit, bool>(
            builder: (context, enabled) => SwitchListTile(
              secondary: _IconBadge(
                icon: Icons.flag_rounded,
                color: colors.accent,
                background: colors.accent.withValues(alpha: 0.14),
              ),
              title: Text(
                'Distance milestones',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.bodyLargeBold(color: colors.textPrimary),
              ),
              subtitle: Text(
                'Daily local summary, 8 am – 9 pm',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.bodyMedium(color: colors.textSecondary),
              ),
              activeThumbColor: colors.accent,
              value: enabled,
              onChanged: (value) async {
                _playToggleSound(context);
                final ok = await context.read<MilestoneCubit>().configure(
                  value,
                );
                if (!ok && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Check notification permissions and try again.',
                      ),
                    ),
                  );
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrivacyGroup(BuildContext context, AppColors colors) {
    return _SettingsCard(
      colors: colors,
      child: Column(
        children: [
          const PrivacyPanel(),
          Divider(
            height: 1,
            color: colors.border.withValues(alpha: 0.6),
          ),
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              leading: _IconBadge(
                icon: Icons.storage_rounded,
                color: colors.textSecondary,
                background: colors.surfaceRaised,
              ),
              iconColor: colors.textSecondary,
              collapsedIconColor: colors.textSecondary,
              title: Text(
                'Manage local data',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.bodyLargeBold(color: colors.textPrimary),
              ),
              subtitle: Text(
                'Backups, analyses & journal',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.bodyMedium(color: colors.textSecondary),
              ),
              childrenPadding: const EdgeInsets.only(bottom: AppSpacing.xs),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    0,
                    AppSpacing.md,
                    AppSpacing.sm,
                  ),
                  child: Text(
                    'Activity analyses are part of your activity backups. Journal entries and memory are included only in explicit AI exports.',
                    style: AppTextStyles.bodyMedium(
                      color: colors.textSecondary,
                    ),
                  ),
                ),
                ListTile(
                  minTileHeight: 48,
                  leading: Icon(Icons.delete_outline, color: colors.error),
                  title: Text(
                    'Delete saved analyses',
                    style: AppTextStyles.bodyLarge(color: colors.error),
                  ),
                  onTap: () => _clear(context, false),
                ),
                ListTile(
                  minTileHeight: 48,
                  leading: Icon(Icons.delete_sweep_outlined, color: colors.error),
                  title: Text(
                    'Clear training journal',
                    style: AppTextStyles.bodyLarge(color: colors.error),
                  ),
                  onTap: () => _clear(context, true),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = _colorsOf(context);
    final rawAssistant = context.watch<AiConfigCubit>().state.assistant.trim();
    final assistantName = rawAssistant.isEmpty ? 'Coach' : rawAssistant;

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: colors.surface,
        elevation: 0,
        title: Text(
          'INTELLIGENCE',
          style: AppTextStyles.retroLabelLarge(color: colors.textPrimary),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.xl,
          ),
          children: [
            _SettingsCard(colors: colors, child: const DashboardOverview()),
            _SectionHeader(title: 'SETUP & ENGINE', color: colors.accent),
            _buildSetupGroup(context, colors, assistantName),
            _SectionHeader(title: 'COACHING', color: colors.accent),
            _buildCoachingGroup(context, colors),
            _SectionHeader(title: 'VOICE', color: colors.accent),
            _SettingsCard(colors: colors, child: const VoicePanel()),
            _SectionHeader(title: 'PRIVACY & DATA', color: colors.accent),
            _buildPrivacyGroup(context, colors),
          ],
        ),
      ),
    );
  }
}

Divider _rowDivider(AppColors colors) => Divider(
  height: 1,
  indent: 64,
  endIndent: AppSpacing.md,
  color: colors.border.withValues(alpha: 0.6),
);

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.color});

  final String title;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.md,
      AppSpacing.lg,
      AppSpacing.md,
      AppSpacing.sm,
    ),
    child: Text(title, style: AppTextStyles.labelCaps(color: color)),
  );
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.colors, required this.child});

  final AppColors colors;
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    color: colors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(24),
      side: BorderSide(color: colors.border.withValues(alpha: 0.55)),
    ),
    clipBehavior: Clip.antiAlias,
    child: child,
  );
}

class _IconBadge extends StatelessWidget {
  const _IconBadge({
    required this.icon,
    required this.color,
    required this.background,
  });

  final IconData icon;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) => Container(
    width: 36,
    height: 36,
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Icon(icon, size: 18, color: color),
  );
}

class _NavRow extends StatelessWidget {
  const _NavRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.colors,
    required this.onTap,
    this.tabularFigures = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final AppColors colors;
  final VoidCallback onTap;
  final bool tabularFigures;

  @override
  Widget build(BuildContext context) {
    final baseSubtitle = AppTextStyles.bodyMedium(color: colors.textSecondary);
    return ListTile(
      minTileHeight: 56,
      leading: _IconBadge(
        icon: icon,
        color: colors.accent,
        background: colors.accent.withValues(alpha: 0.14),
      ),
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyles.bodyLargeBold(color: colors.textPrimary),
      ),
      subtitle: Text(
        subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: tabularFigures
            ? baseSubtitle.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              )
            : baseSubtitle,
      ),
      trailing: Icon(Icons.chevron_right, color: colors.textSecondary),
      onTap: onTap,
    );
  }
}

class _LocalModelsScreen extends StatelessWidget {
  const _LocalModelsScreen();

  @override
  Widget build(BuildContext context) {
    final colors = _colorsOf(context);
    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: colors.surface,
        elevation: 0,
        title: Text(
          'ON-DEVICE MODELS',
          style: AppTextStyles.retroLabelLarge(color: colors.textPrimary),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.xl,
          ),
          children: [
            _SettingsCard(colors: colors, child: const LocalModels()),
          ],
        ),
      ),
    );
  }
}
