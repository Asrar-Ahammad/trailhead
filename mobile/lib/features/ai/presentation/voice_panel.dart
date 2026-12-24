import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/di/dependency_injection.dart';
import '../../../shared/state_management/global/audio_cubit_ui_sounds.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/theme/app_text_styles.dart';
import '../application/voice_coach.dart';
import '../data/voice_assets.dart';

class VoicePanel extends StatefulWidget {
  const VoicePanel({super.key});
  @override
  State<VoicePanel> createState() => _VoicePanelState();
}

class _VoicePanelState extends State<VoicePanel> {
  final coach = getIt<VoiceCoach>();
  late double rate = coach.speed, volume = coach.volume;
  bool previewing = false;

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

  Future<void> change(bool installed) async {
    final colors = _colorsOf(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: colors.surface,
        title: Text(
          installed ? 'Remove offline voice?' : 'Download English voices?',
          style: AppTextStyles.title(color: colors.textPrimary),
        ),
        content: Text(
          installed
              ? 'This also clears cached speech. Your system voice remains available.'
              : coach.library.wifiOnly
              ? '110 MB from the Sherpa-ONNX project on GitHub. Allow 520 MB for installation. Wi-Fi only is enabled.'
              : '110 MB from the Sherpa-ONNX project on GitHub. Allow 520 MB for installation.',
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
              installed ? 'Remove' : 'Download',
              style: AppTextStyles.bodyMediumBold(
                color: installed ? colors.error : colors.accent,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      if (installed) {
        await coach.remove();
      } else {
        await coach.install();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not update the offline voice.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = _colorsOf(context);
    return BlocBuilder<VoiceCoach, String>(
      bloc: coach,
      builder: (context, state) => ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        iconColor: colors.textSecondary,
        collapsedIconColor: colors.textSecondary,
        title: Text(
          'Workout voice',
          style: AppTextStyles.bodyLargeBold(color: colors.textPrimary),
        ),
        subtitle: Text(
          state.isEmpty
              ? coach.enabled
                    ? 'Kokoro · ${speakers[coach.speaker]}'
                    : 'Download Kokoro for natural offline updates'
              : state,
          style: AppTextStyles.bodyMedium(color: colors.textSecondary),
        ),
        childrenPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        children: [
          if (coach.installing)
            TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
              onPressed: coach.cancelInstall,
              child: Text(
                'Cancel installation',
                style: AppTextStyles.bodyMediumBold(color: colors.error),
              ),
            )
          else
            FutureBuilder<bool>(
              future: coach.installed(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return Text(
                    snapshot.hasError
                        ? 'Storage unavailable'
                        : 'Checking voices…',
                    style: AppTextStyles.bodyMedium(
                      color: snapshot.hasError
                          ? colors.error
                          : colors.textSecondary,
                    ),
                  );
                }
                final installed = snapshot.data!;
                return Column(
                  children: [
                    if (installed) ...[
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          'Use Kokoro during activities',
                          style: AppTextStyles.bodyLarge(
                            color: colors.textPrimary,
                          ),
                        ),
                        subtitle: Text(
                          coach.library.preferences.getBool(
                                    'audio_cues_enabled',
                                  ) ==
                                  false
                              ? 'Turn on audio cues in workout settings to hear updates.'
                              : 'Choose distance splits or timed pace updates.',
                          style: AppTextStyles.bodyMedium(
                            color: colors.textSecondary,
                          ),
                        ),
                        activeThumbColor: colors.accent,
                        value: coach.enabled,
                        onChanged: (v) async {
                          _playToggleSound();
                          await coach.configure(active: v);
                          if (mounted) setState(() {});
                        },
                      ),
                      if (coach.enabled)
                        DropdownButton<int>(
                          isExpanded: true,
                          value: coach.intervalMinutes,
                          dropdownColor: colors.surface,
                          style: AppTextStyles.bodyLarge(
                            color: colors.textPrimary,
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 0,
                              child: Text('Use workout distance splits'),
                            ),
                            DropdownMenuItem(
                              value: 5,
                              child: Text('Every 5 minutes'),
                            ),
                            DropdownMenuItem(
                              value: 10,
                              child: Text('Every 10 minutes'),
                            ),
                          ],
                          onChanged: (minutes) async {
                            await coach.configure(minutes: minutes);
                            if (mounted) setState(() {});
                          },
                        ),
                      DropdownButton<int>(
                        isExpanded: true,
                        value: coach.speaker,
                        dropdownColor: colors.surface,
                        style: AppTextStyles.bodyLarge(
                          color: colors.textPrimary,
                        ),
                        items: [
                          for (final e in speakers.entries)
                            DropdownMenuItem(value: e.key, child: Text(e.value)),
                        ],
                        onChanged: (v) async {
                          await coach.configure(id: v);
                          if (mounted) setState(() {});
                        },
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Speed · ${rate.toStringAsFixed(2)}×',
                          style: AppTextStyles.label(
                            color: colors.textSecondary,
                          ).copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      Slider(
                        value: rate,
                        min: 0.75,
                        max: 1.25,
                        divisions: 10,
                        activeColor: colors.accent,
                        inactiveColor: colors.surfaceRaised,
                        onChanged: (v) => setState(() => rate = v),
                        onChangeEnd: (v) => coach.configure(rate: v),
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Volume · ${(100 * volume).round()}%',
                          style: AppTextStyles.label(
                            color: colors.textSecondary,
                          ).copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      Slider(
                        value: volume,
                        min: 0,
                        max: 1,
                        divisions: 10,
                        activeColor: colors.accent,
                        inactiveColor: colors.surfaceRaised,
                        onChanged: (v) => setState(() => volume = v),
                        onChangeEnd: (v) => coach.configure(level: v),
                      ),
                      Wrap(
                        spacing: AppSpacing.sm,
                        children: [
                          TextButton(
                            style: TextButton.styleFrom(
                              minimumSize: const Size(44, 44),
                            ),
                            onPressed: previewing
                                ? null
                                : () async {
                                    setState(() => previewing = true);
                                    final ok = await coach.speak(
                                      spokenSplit(1, 360),
                                    );
                                    if (!mounted || !context.mounted) return;
                                    setState(() => previewing = false);
                                    if (!ok) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text('Preview unavailable.'),
                                        ),
                                      );
                                    }
                                  },
                            child: Text(
                              previewing ? 'Preparing…' : 'Preview',
                              style: AppTextStyles.bodyMediumBold(
                                color: previewing
                                    ? colors.textDisabled
                                    : colors.accent,
                              ),
                            ),
                          ),
                          TextButton(
                            style: TextButton.styleFrom(
                              minimumSize: const Size(44, 44),
                            ),
                            onPressed: coach.stop,
                            child: Text(
                              'Stop',
                              style: AppTextStyles.bodyMediumBold(
                                color: colors.textPrimary,
                              ),
                            ),
                          ),
                          TextButton(
                            style: TextButton.styleFrom(
                              minimumSize: const Size(44, 44),
                            ),
                            onPressed: coach.clearCache,
                            child: Text(
                              'Clear audio cache',
                              style: AppTextStyles.bodyMediumBold(
                                color: colors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    TextButton(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(44, 44),
                      ),
                      onPressed: () => change(installed),
                      child: Text(
                        installed ? 'Remove voices' : 'Download Kokoro · 110 MB',
                        style: AppTextStyles.bodyMediumBold(
                          color: installed ? colors.error : colors.accent,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}
