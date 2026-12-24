import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/di/dependency_injection.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/theme/app_text_styles.dart';
import '../data/model_library.dart';

AppColors _colorsOf(BuildContext context) =>
    Theme.of(context).extension<AppColors>() ??
    (Theme.of(context).brightness == Brightness.dark
        ? AppColors.dark
        : AppColors.light);

String _formatBytes(int bytes) {
  if (bytes >= 1000000000) {
    return '${(bytes / 1000000000).toStringAsFixed(2)} GB';
  }
  return '${(bytes / 1000000).ceil()} MB';
}

String _fallbackMinSpecs(int bytes) {
  final ramGb = ((bytes * 2 + 1500000000) / 1e9).toStringAsFixed(1);
  return 'Min: $ramGb GB RAM · ~${_formatBytes(bytes + 128000000)} storage';
}

const List<String> _liteOrder = [
  'gemma-3-270m-it',
  'Qwen3-0.6B',
  'Qwen3.5-0.8B',
  'LFM2.5-1.2B-Instruct',
  'granite-4.0-1b',
];

const List<String> _balancedOrder = [
  'Qwen3-1.7B',
  'SmolLM3-3B',
  'Phi-4-mini-instruct',
  'Qwen3.5-4B',
];

List<ModelArtifact> _sortedTier(
  Iterable<ModelArtifact> items,
  List<String> order,
) {
  final list = items.toList();
  list.sort((a, b) {
    final ai = order.indexOf(a.name);
    final bi = order.indexOf(b.name);
    if (ai != -1 && bi != -1) return ai.compareTo(bi);
    if (ai != -1) return -1;
    if (bi != -1) return 1;
    return a.bytes.compareTo(b.bytes);
  });
  return list;
}

class LocalModels extends StatelessWidget {
  const LocalModels({super.key});

  @override
  Widget build(BuildContext context) {
    if (!getIt.isRegistered<ModelLibrary>()) return const SizedBox.shrink();
    final library = getIt<ModelLibrary>();
    final colors = _colorsOf(context);
    return BlocBuilder<ModelLibrary, LibraryState>(
      bloc: library,
      builder: (context, state) {
        final enabled = !library.locked && !library.inWorkout;
        final builtIn = library.models.where((m) => m is! CustomModel);
        final liteModels = _sortedTier(
          builtIn.where((m) => m.tier.toLowerCase() == 'lite'),
          _liteOrder,
        );
        final balancedModels = _sortedTier(
          builtIn.where((m) => m.tier.toLowerCase() != 'lite'),
          _balancedOrder,
        );
        final customModel = library.custom;

        return Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _PowerModeCard(
                library: library,
                colors: colors,
                enabled: enabled,
              ),
              if (state.notice != null) ...[
                const SizedBox(height: AppSpacing.sm),
                _StatusBanner(
                  colors: colors,
                  text: state.notice!,
                  isWarning: true,
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              _SectionHeader(
                title: 'BUILTIN',
                subtitle: 'Verified statistics with zero downloads.',
                colors: colors,
              ),
              const SizedBox(height: AppSpacing.sm),
              _EssentialCard(
                colors: colors,
                isActive: state.active == null,
                enabled: enabled,
                onSelect: () => library.select(null),
              ),
              const SizedBox(height: AppSpacing.lg),
              _SectionHeader(
                title: 'LITE MODELS',
                subtitle: 'Compact and fast for everyday coaching replies.',
                colors: colors,
              ),
              const SizedBox(height: AppSpacing.sm),
              for (var i = 0; i < liteModels.length; i++) ...[
                if (i > 0) const SizedBox(height: AppSpacing.sm),
                _ModelCard(
                  model: liteModels[i],
                  library: library,
                  state: state,
                  colors: colors,
                  enabled: enabled,
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              _SectionHeader(
                title: 'BALANCED MODELS',
                subtitle: 'Smarter reasoning and tool use.',
                colors: colors,
              ),
              const SizedBox(height: AppSpacing.sm),
              for (var i = 0; i < balancedModels.length; i++) ...[
                if (i > 0) const SizedBox(height: AppSpacing.sm),
                _ModelCard(
                  model: balancedModels[i],
                  library: library,
                  state: state,
                  colors: colors,
                  enabled: enabled,
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              _SectionHeader(
                title: 'CUSTOM',
                subtitle: 'Bring your own Qwen3 Q4_K_M weights.',
                colors: colors,
              ),
              const SizedBox(height: AppSpacing.sm),
              if (customModel != null)
                _ModelCard(
                  model: customModel,
                  library: library,
                  state: state,
                  colors: colors,
                  enabled: enabled,
                )
              else
                _ImportCustomRow(
                  colors: colors,
                  checking: state.task == 'Checking import',
                  enabled: enabled && !library.inWorkout,
                  onTap: () => _custom(context, library),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.subtitle,
    required this.colors,
  });

  final String title;
  final String subtitle;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: AppTextStyles.labelCaps(color: colors.accent)),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: AppTextStyles.bodyMedium(color: colors.textSecondary),
        ),
      ],
    );
  }
}

class _PowerModeCard extends StatelessWidget {
  const _PowerModeCard({
    required this.library,
    required this.colors,
    required this.enabled,
  });

  final ModelLibrary library;
  final AppColors colors;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final power = library.power;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: colors.surfaceRaised,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border.withValues(alpha: 0.55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            child: Text(
              'PROCESSING MODE',
              style: AppTextStyles.labelCaps(color: colors.textSecondary),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              for (final mode in LocalPower.values) ...[
                if (mode != LocalPower.values.first)
                  const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: _PowerPill(
                    label: mode.label,
                    selected: mode == power,
                    enabled: enabled,
                    colors: colors,
                    onTap: () => library.setPower(mode),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            child: Text(
              power == LocalPower.saver
                  ? 'Statistics only. Live cues use cached audio or system speech.'
                  : 'Inference uses up to ${power.threads} CPU threads on device.',
              style: AppTextStyles.bodyMedium(color: colors.textSecondary)
                  .copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
            ),
          ),
        ],
      ),
    );
  }
}

class _PowerPill extends StatelessWidget {
  const _PowerPill({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.colors,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final AppColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = selected ? colors.accent : colors.surface;
    final fg = selected
        ? colors.background
        : (enabled ? colors.textPrimary : colors.textDisabled);
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: enabled ? onTap : null,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          alignment: Alignment.center,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: AppTextStyles.label(color: fg).copyWith(
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({
    required this.colors,
    required this.text,
    this.loading = false,
    this.isWarning = false,
  });

  final AppColors colors;
  final String text;
  final bool loading;
  final bool isWarning;

  @override
  Widget build(BuildContext context) {
    final tint = isWarning ? colors.warning : colors.accent;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tint.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          if (loading)
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: tint),
            )
          else
            Icon(Icons.info_outline_rounded, size: 18, color: tint),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              text,
              style: AppTextStyles.bodyMedium(
                color: isWarning ? colors.warning : colors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EssentialCard extends StatelessWidget {
  const _EssentialCard({
    required this.colors,
    required this.isActive,
    required this.enabled,
    required this.onSelect,
  });

  final AppColors colors;
  final bool isActive;
  final bool enabled;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    return _CardShell(
      colors: colors,
      highlighted: isActive,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Essential',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodyLargeBold(color: colors.textPrimary),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              _SizeBadge(label: '0 MB', colors: colors),
              if (isActive) ...[
                const SizedBox(width: AppSpacing.xs),
                _ActiveBadge(colors: colors),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Verified statistics and deterministic insights with no download.',
            style: AppTextStyles.bodyMedium(color: colors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.xs),
          _SpecsRow(text: 'Min: Any device · 0 MB storage', colors: colors),
          const SizedBox(height: AppSpacing.sm),
          Align(
            alignment: Alignment.centerRight,
            child: isActive
                ? _ActiveIndicator(colors: colors)
                : _PrimaryActionButton(
                    label: 'Use',
                    colors: colors,
                    enabled: enabled,
                    onPressed: onSelect,
                  ),
          ),
        ],
      ),
    );
  }
}

class _ImportCustomRow extends StatelessWidget {
  const _ImportCustomRow({
    required this.colors,
    required this.checking,
    required this.enabled,
    required this.onTap,
  });

  final AppColors colors;
  final bool checking;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _CardShell(
      colors: colors,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: enabled ? onTap : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: colors.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.file_open_rounded,
                  size: 18,
                  color: enabled ? colors.accent : colors.textDisabled,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Import custom weights',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodyLargeBold(
                        color: enabled
                            ? colors.textPrimary
                            : colors.textDisabled,
                      ),
                    ),
                    Text(
                      checking
                          ? 'Checking import…'
                          : 'Qwen3 · Lite or Balanced layout · Q4_K_M',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodyMedium(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: colors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModelCard extends StatelessWidget {
  const _ModelCard({
    required this.model,
    required this.library,
    required this.state,
    required this.colors,
    required this.enabled,
  });

  final ModelArtifact model;
  final ModelLibrary library;
  final LibraryState state;
  final AppColors colors;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final isActive = state.active == model.name;
    final working = state.task == model.name;
    final isBenchmarking =
        state.task == 'benchmark' && library.benchmarkingModel == model.name;
    final sizeLabel = _formatBytes(model.bytes);
    final specs = model.minSpecs.isNotEmpty
        ? model.minSpecs
        : _fallbackMinSpecs(model.bytes);
    final description = model is CustomModel
        ? 'Unverified custom weights · Qwen3 · Q4_K_M · ${(model as CustomModel).context} tokens'
        : model.description.isNotEmpty
        ? model.description
        : 'Qwen · Unsloth GGUF · Q4_K_M · Apache 2.0';

    return FutureBuilder<(bool, bool)>(
      future: library
          .file(model)
          .then(
            (f) async => (
              await f.exists(),
              await File('${f.path}.part').exists(),
            ),
          ),
      builder: (context, snapshot) {
        final installed = snapshot.data?.$1 ?? false;
        final paused = snapshot.data?.$2 ?? false;
        final bench = installed ? library.benchmarkResult(model) : null;

        return _CardShell(
          colors: colors,
          highlighted: isActive,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      model.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodyLargeBold(
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  _SizeBadge(label: sizeLabel, colors: colors),
                  if (isActive) ...[
                    const SizedBox(width: AppSpacing.xs),
                    _ActiveBadge(colors: colors),
                  ],
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.bodyMedium(color: colors.textSecondary),
              ),
              const SizedBox(height: AppSpacing.xs),
              _SpecsRow(text: specs, colors: colors),
              if (isBenchmarking) ...[
                const SizedBox(height: AppSpacing.xs),
                _StatusBanner(
                  colors: colors,
                  text: 'Timing synthetic analysis…',
                  loading: true,
                ),
              ] else if (bench != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  bench,
                  style: AppTextStyles.bodyMedium(color: colors.success)
                      .copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              if (working)
                _DownloadProgressRow(
                  progress: state.progress,
                  colors: colors,
                  onCancel: library.cancel,
                )
              else
                _ModelActionRow(
                  model: model,
                  library: library,
                  colors: colors,
                  installed: installed,
                  paused: paused,
                  isActive: isActive,
                  enabled: enabled,
                ),
            ],
          ),
        );
      },
    );
  }
}

class _DownloadProgressRow extends StatelessWidget {
  const _DownloadProgressRow({
    required this.progress,
    required this.colors,
    required this.onCancel,
  });

  final double progress;
  final AppColors colors;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final label = progress >= 1.0 ? 'Verifying…' : '${(progress * 100).round()}%';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 6,
            color: colors.accent,
            backgroundColor: colors.surface,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Row(
          children: [
            Text(
              label,
              style: AppTextStyles.label(color: colors.textSecondary).copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const Spacer(),
            TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
              onPressed: onCancel,
              child: Text(
                'Pause',
                style: AppTextStyles.bodyMediumBold(color: colors.accent),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ModelActionRow extends StatelessWidget {
  const _ModelActionRow({
    required this.model,
    required this.library,
    required this.colors,
    required this.installed,
    required this.paused,
    required this.isActive,
    required this.enabled,
  });

  final ModelArtifact model;
  final ModelLibrary library;
  final AppColors colors;
  final bool installed;
  final bool paused;
  final bool isActive;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final canBenchmark = enabled && library.power != LocalPower.saver;
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        if (!installed && model is! CustomModel) ...[
          if (paused)
            IconButton(
              tooltip: 'Remove partial download',
              onPressed: enabled ? () => _confirmRemove(context, model, library) : null,
              icon: Icon(
                Icons.delete_outline_rounded,
                color: enabled ? colors.error : colors.textDisabled,
              ),
            ),
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
            onPressed: enabled
                ? () async {
                    final picked = await FilePicker.pickFiles();
                    final path = picked?.files.single.path;
                    if (path != null) {
                      await library.install(model, imported: File(path));
                    }
                  }
                : null,
            child: Text(
              'Import',
              style: AppTextStyles.bodyMediumBold(
                color: enabled ? colors.textSecondary : colors.textDisabled,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          _PrimaryActionButton(
            label: paused ? 'Resume' : 'Download',
            colors: colors,
            enabled: enabled,
            onPressed: () => _confirmDownload(context, model, library),
          ),
        ] else ...[
          if (installed)
            IconButton(
              tooltip: 'Benchmark with sample activity',
              onPressed: canBenchmark ? () => library.benchmark(model) : null,
              icon: Icon(
                Icons.speed_rounded,
                color: canBenchmark ? colors.textSecondary : colors.textDisabled,
              ),
            ),
          if (installed || paused || model is CustomModel)
            IconButton(
              tooltip: 'Remove ${model.name}',
              onPressed: enabled
                  ? () => _confirmRemove(context, model, library)
                  : null,
              icon: Icon(
                Icons.delete_outline_rounded,
                color: enabled ? colors.error : colors.textDisabled,
              ),
            ),
          const SizedBox(width: AppSpacing.xs),
          if (installed && !isActive)
            _PrimaryActionButton(
              label: 'Use',
              colors: colors,
              enabled: enabled,
              onPressed: () async {
                try {
                  await library.select(model);
                } catch (_) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Model verification failed.'),
                      ),
                    );
                  }
                }
              },
            )
          else if (isActive)
            _ActiveIndicator(colors: colors),
        ],
      ],
    );
  }
}

class _CardShell extends StatelessWidget {
  const _CardShell({
    required this.colors,
    required this.child,
    this.highlighted = false,
  });

  final AppColors colors;
  final Widget child;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colors.surfaceRaised,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: highlighted
              ? colors.accent.withValues(alpha: 0.7)
              : colors.border.withValues(alpha: 0.5),
          width: highlighted ? 1.4 : 1.0,
        ),
      ),
      child: child,
    );
  }
}

class _SizeBadge extends StatelessWidget {
  const _SizeBadge({required this.label, required this.colors});

  final String label;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: colors.border.withValues(alpha: 0.55)),
      ),
      child: Text(
        label,
        style: AppTextStyles.label(color: colors.textSecondary).copyWith(
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

class _ActiveBadge extends StatelessWidget {
  const _ActiveBadge({required this.colors});

  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: colors.accent,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        'ACTIVE',
        style: AppTextStyles.label(color: colors.background).copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _ActiveIndicator extends StatelessWidget {
  const _ActiveIndicator({required this.colors});

  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 10,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.check_circle_rounded, size: 18, color: colors.accent),
          const SizedBox(width: 6),
          Text(
            'Active',
            style: AppTextStyles.bodyMediumBold(color: colors.accent),
          ),
        ],
      ),
    );
  }
}

class _SpecsRow extends StatelessWidget {
  const _SpecsRow({required this.text, required this.colors});

  final String text;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(Icons.memory_rounded, size: 15, color: colors.textSecondary),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.label(color: colors.textSecondary).copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

class _PrimaryActionButton extends StatelessWidget {
  const _PrimaryActionButton({
    required this.label,
    required this.colors,
    required this.enabled,
    required this.onPressed,
  });

  final String label;
  final AppColors colors;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: colors.accent,
        foregroundColor: colors.background,
        disabledBackgroundColor: colors.surface,
        disabledForegroundColor: colors.textDisabled,
        minimumSize: const Size(84, 44),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      onPressed: enabled ? onPressed : null,
      child: Text(
        label,
        style: AppTextStyles.bodyMediumBold(
          color: enabled ? colors.background : colors.textDisabled,
        ),
      ),
    );
  }
}

Future<void> _confirmDownload(
  BuildContext context,
  ModelArtifact model,
  ModelLibrary library,
) async {
  final colors = _colorsOf(context);
  final allow = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      backgroundColor: colors.surface,
      title: Text(
        'Download ${model.name}?',
        style: AppTextStyles.title(color: colors.textPrimary),
      ),
      content: Text(
        'Up to ${_formatBytes(model.bytes)} from Hugging Face. Data charges may apply. No activity information is sent.',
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
            'Download',
            style: AppTextStyles.bodyMediumBold(color: colors.accent),
          ),
        ),
      ],
    ),
  );
  if (allow == true) {
    await library.install(model);
  }
}

Future<void> _confirmRemove(
  BuildContext context,
  ModelArtifact model,
  ModelLibrary library,
) async {
  final colors = _colorsOf(context);
  final remove = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      backgroundColor: colors.surface,
      title: Text(
        'Remove ${model.name}?',
        style: AppTextStyles.title(color: colors.textPrimary),
      ),
      content: Text(
        'Your activities and saved analyses will stay on this device.',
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
            'Remove',
            style: AppTextStyles.bodyMediumBold(color: colors.error),
          ),
        ),
      ],
    ),
  );
  if (remove == true) {
    await library.remove(model);
  }
}

Future<void> _custom(BuildContext context, ModelLibrary library) async {
  try {
    final path = (await FilePicker.pickFiles())?.files.single.path;
    if (path == null) return;
    final source = File(path);
    final bytes = await CustomModel.inspect(source);
    if (!context.mounted) return;
    final colors = _colorsOf(context);
    var name = 'My model';
    var tokens = 2048;
    final accept = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, update) => AlertDialog(
          backgroundColor: colors.surface,
          title: Text(
            'Import unverified weights?',
            style: AppTextStyles.title(color: colors.textPrimary),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Qwen3 · Q4_K_M · ${(bytes / 1e6).ceil()} MB. Only import files you trust. The fixed Qwen template and tensor layout match a supported model. The weights are unverified.',
                  style: AppTextStyles.bodyMedium(color: colors.textSecondary),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  initialValue: name,
                  maxLength: 40,
                  style: AppTextStyles.bodyLarge(color: colors.textPrimary),
                  decoration: InputDecoration(
                    labelText: 'Model name',
                    labelStyle: AppTextStyles.bodyMedium(
                      color: colors.textSecondary,
                    ),
                    counterStyle: AppTextStyles.label(
                      color: colors.textSecondary,
                    ),
                  ),
                  onChanged: (v) => update(() => name = v),
                ),
                DropdownButton<int>(
                  value: tokens,
                  dropdownColor: colors.surface,
                  style: AppTextStyles.bodyLarge(color: colors.textPrimary),
                  items: [
                    for (final t in [1024, 2048])
                      DropdownMenuItem(value: t, child: Text('$t tokens')),
                  ],
                  onChanged: (v) => update(() => tokens = v ?? 2048),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
              onPressed: () => Navigator.pop(c),
              child: Text(
                'Cancel',
                style: AppTextStyles.bodyMediumBold(
                  color: colors.textSecondary,
                ),
              ),
            ),
            TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
              onPressed: name.trim().isEmpty
                  ? null
                  : () => Navigator.pop(c, true),
              child: Text(
                'Import',
                style: AppTextStyles.bodyMediumBold(
                  color: name.trim().isEmpty
                      ? colors.textDisabled
                      : colors.accent,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (accept == true) await library.importCustom(source, name, tokens);
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is FormatException
                ? e.message
                : e is StateError
                ? e.message
                : 'Import failed. Check file access and free space.',
          ),
        ),
      );
    }
  }
}
