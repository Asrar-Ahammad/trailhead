import '../../../core/di/dependency_injection.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'intelligence_screen.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../shared/state_management/async_value.dart';
import '../../../shared/state_management/global/ai_config_cubit.dart';
import '../../../shared/state_management/global/audio_cubit_ui_sounds.dart';
import '../../../shared/state_management/global/haptics_cubit_feedback.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/theme/app_text_styles.dart';
import '../domain/ai_config.dart';
import '../domain/ai_use_case_select_provider.dart';
import '../state_management/ai_bloc_check_connection.dart';

class AiConfigurationPanel extends StatelessWidget {
  const AiConfigurationPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final createBloc = context.read<CreateAiConnectionBloc>();
    return BlocProvider(
      create: (_) => createBloc(),
      child: const _ConfigurationFields(),
    );
  }
}

class _ConfigurationFields extends StatefulWidget {
  const _ConfigurationFields();

  @override
  State<_ConfigurationFields> createState() => _ConfigurationFieldsState();
}

class _ConfigurationFieldsState extends State<_ConfigurationFields> {
  late final TextEditingController _keyController;
  bool _obscureKey = true;

  @override
  void initState() {
    super.initState();
    _keyController = TextEditingController(
      text: context.read<AiConfigCubit>().state.apiKey,
    );
  }

  @override
  void dispose() {
    _keyController.dispose();
    super.dispose();
  }

  void _playToggleSound() {
    try {
      context.read<AudioCubit>().playToggleSwitch();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final colors =
        Theme.of(context).extension<AppColors>() ??
        (Theme.of(context).brightness == Brightness.dark
            ? AppColors.dark
            : AppColors.light);
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final config = context.watch<AiConfigCubit>().state;
    final options = AiProviderOptions.forProvider(config.provider);
    return BlocListener<AiConfigCubit, AiConfig>(
      listenWhen: (previous, current) => previous.apiKey != current.apiKey,
      listener: (_, config) {
        if (_keyController.text.trim() != config.apiKey) {
          _keyController.text = config.apiKey;
        }
      },
      child: AnimatedSize(
        duration: reducedMotion
            ? Duration.zero
            : const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: Column(
          children: [
            _dropdown(
              colors,
              'Processing',
              config.mode.name,
              const [
                DropdownMenuItem(value: 'local', child: Text('On this device')),
                DropdownMenuItem(
                  value: 'cloud',
                  child: Text('Cloud · own API key'),
                ),
                DropdownMenuItem(value: 'disabled', child: Text('AI off')),
              ],
              (value) {
                if (value != null) {
                  context.read<AiConfigCubit>().updateConfig(
                    mode: AiMode.values.byName(value),
                  );
                }
              },
            ),
            ListTile(
              title: Text(
                config.mode == AiMode.cloud
                    ? 'Cloud processing enabled'
                    : config.mode == AiMode.local
                    ? 'Private on this device'
                    : 'AI disabled',
                style: AppTextStyles.bodyLargeBold(color: colors.textPrimary),
              ),
              subtitle: Text(
                switch (config.mode) {
                  AiMode.cloud =>
                    'Activity summaries and messages may be sent to ${options.label}. Switch to on-device processing to stop future requests.',
                  AiMode.local =>
                    'Your activity stays here. Statistics work without a model or internet.',
                  AiMode.disabled =>
                    'Recording and statistics are still available.',
                },
                style: AppTextStyles.bodyMedium(color: colors.textSecondary),
              ),
            ),
            if (config.mode != AiMode.disabled)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                child: TextFormField(
                  initialValue: config.assistant,
                  maxLength: 32,
                  style: AppTextStyles.bodyLarge(color: colors.textPrimary),
                  decoration: InputDecoration(
                    labelText: 'Assistant name',
                    labelStyle: AppTextStyles.bodyMedium(
                      color: colors.textSecondary,
                    ),
                    counterStyle: AppTextStyles.label(
                      color: colors.textSecondary,
                    ),
                  ),
                  onChanged: (text) => context
                      .read<AiConfigCubit>()
                      .updateConfig(
                        assistant: text.trim().isEmpty ? 'Coach' : text.trim(),
                      ),
                ),
              ),
            const IntelligenceEntry(),
            if (config.mode == AiMode.cloud) ...[
              if (getIt.isRegistered<SharedPreferences>())
                SwitchListTile(
                  title: Text(
                    'Share age and gender',
                    style: AppTextStyles.bodyLarge(color: colors.textPrimary),
                  ),
                  subtitle: Text(
                    'Only for race prediction advice',
                    style: AppTextStyles.bodyMedium(
                      color: colors.textSecondary,
                    ),
                  ),
                  activeThumbColor: colors.accent,
                  value:
                      getIt<SharedPreferences>().getBool('ai_share_profile') ??
                      false,
                  onChanged: (v) async {
                    _playToggleSound();
                    await getIt<SharedPreferences>().setBool(
                      'ai_share_profile',
                      v,
                    );
                    if (mounted) setState(() {});
                  },
                ),
              _dropdown(
                colors,
                'AI Provider',
                config.provider,
                [
                  for (final provider in AiProviderOptions.all)
                    DropdownMenuItem(
                      value: provider.id,
                      child: Text(provider.label),
                    ),
                ],
                (value) =>
                    context.read<AiConfigCubit>().updateConfig(provider: value),
              ),
              _dropdown(
                colors,
                'AI Model',
                config.model,
                [
                  for (final model in options.includingSavedModel(config.model))
                    DropdownMenuItem(
                      value: model,
                      child: Text(
                        model,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                (value) =>
                    context.read<AiConfigCubit>().updateConfig(model: value),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                child: TextField(
                  controller: _keyController,
                  obscureText: _obscureKey,
                  autocorrect: false,
                  enableSuggestions: false,
                  style: AppTextStyles.bodyLarge(color: colors.textPrimary),
                  onChanged: (value) => context
                      .read<AiConfigCubit>()
                      .updateConfig(apiKey: value.trim()),
                  decoration: InputDecoration(
                    labelText: 'API Key',
                    labelStyle: AppTextStyles.bodyMedium(
                      color: colors.textSecondary,
                    ),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscureKey ? Icons.visibility_off : Icons.visibility,
                        color: colors.textSecondary,
                      ),
                      tooltip: _obscureKey ? 'Show API key' : 'Hide API key',
                      onPressed: () =>
                          setState(() => _obscureKey = !_obscureKey),
                    ),
                  ),
                ),
              ),
              BlocConsumer<AiConnectionBloc, AsyncValue<AiConnectionCheck?>>(
                listener: (context, state) {
                  final check = state.valueOrNull;
                  if (check == null ||
                      check.config != context.read<AiConfigCubit>().state) {
                    return;
                  }
                  final result = check.result;
                  final haptics = context.read<HapticsCubit>();
                  if (result.success) {
                    haptics.lightImpact();
                  } else {
                    haptics.mediumImpact();
                  }
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(result.message)));
                },
                builder: (context, state) {
                  final check = state.valueOrNull;
                  final result = check?.config == config ? check?.result : null;
                  return ListTile(
                    title: Text(
                      'Test API Key',
                      style: AppTextStyles.bodyLargeBold(
                        color: colors.textPrimary,
                      ),
                    ),
                    subtitle: Text(
                      state.isLoading
                          ? 'Testing connection…'
                          : result?.message ??
                                'Verify credentials with provider',
                      style: AppTextStyles.bodyMedium(
                        color: switch (result?.success) {
                          true => colors.success,
                          false => colors.error,
                          null => colors.textSecondary,
                        },
                      ),
                    ),
                    leading: Icon(
                      switch (result?.success) {
                        true => PhosphorIcons.checkCircle,
                        false => PhosphorIcons.warningCircle,
                        null => PhosphorIcons.lightning,
                      },
                      color: switch (result?.success) {
                        true => colors.success,
                        false => colors.error,
                        null => colors.accent,
                      },
                    ),
                    trailing: state.isLoading
                        ? SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: colors.accent,
                            ),
                          )
                        : TextButton(
                            style: TextButton.styleFrom(
                              minimumSize: const Size(44, 44),
                            ),
                            onPressed: () =>
                                context.read<AiConnectionBloc>().add(
                                  AiConnectionRequested(config),
                                ),
                            child: Text(
                              'Test',
                              style: AppTextStyles.bodyMediumBold(
                                color: colors.accent,
                              ),
                            ),
                          ),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _dropdown(
    AppColors colors,
    String label,
    String value,
    List<DropdownMenuItem<String>> items,
    ValueChanged<String?> onChanged,
  ) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.md,
      vertical: AppSpacing.sm,
    ),
    child: DropdownButtonFormField<String>(
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: AppTextStyles.bodyMedium(color: colors.textSecondary),
      ),
      initialValue: value,
      key: ValueKey((label, value)),
      dropdownColor: colors.surface,
      style: AppTextStyles.bodyLarge(color: colors.textPrimary),
      items: items,
      onChanged: onChanged,
    ),
  );
}
