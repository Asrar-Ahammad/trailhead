import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/shared/state_management/global/audio_cubit_ui_sounds.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';

import '../../domain/history_entity_share_config.dart';
import '../../state_management/history_bloc_share_activity.dart';

enum _ShareStudioTab { photo, stats }

/// Tabbed studio dock for customizing [ShareActivityScreen] canvas and overlay.
class ShareActivityToolbar extends StatefulWidget {
  const ShareActivityToolbar({
    super.key,
    required this.state,
    required this.onPickPhoto,
  });

  final ShareActivityState state;
  final ValueChanged<ImageSource> onPickPhoto;

  @override
  State<ShareActivityToolbar> createState() => _ShareActivityToolbarState();
}

class _ShareActivityToolbarState extends State<ShareActivityToolbar> {
  _ShareStudioTab _activeTab = _ShareStudioTab.photo;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        MediaQuery.of(context).padding.bottom + 12,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(
          top: BorderSide(color: colors.border.withValues(alpha: 0.5)),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildTabBar(colors, reduceMotion),
          const SizedBox(height: 14),
          ClipRect(
            child: AnimatedSize(
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: AnimatedSwitcher(
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 180),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                layoutBuilder: (currentChild, previousChildren) => Stack(
                  alignment: Alignment.topCenter,
                  children: [
                    ...previousChildren,
                    ?currentChild,
                  ],
                ),
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: child,
                ),
                child: switch (_activeTab) {
                  _ShareStudioTab.photo => _buildPhotoTab(context, colors),
                  _ShareStudioTab.stats => _buildStatsTab(context, colors),
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar(AppColors colors, bool reduceMotion) {
    Widget tabButton(_ShareStudioTab tab, IconData icon, String label) {
      final selected = _activeTab == tab;
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            if (selected) return;
            context.read<HapticsCubit>().lightImpact();
            context.read<AudioCubit>().playToggleSwitch();
            setState(() => _activeTab = tab);
          },
          child: AnimatedContainer(
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: selected ? colors.accent : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: selected ? colors.surface : colors.textSecondary,
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: AppTextStyles.label(
                    color: selected ? colors.surface : colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colors.surfaceRaised,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          tabButton(_ShareStudioTab.photo, PhosphorIcons.image, 'PHOTO'),
          tabButton(_ShareStudioTab.stats, PhosphorIcons.sliders, 'STATS'),
        ],
      ),
    );
  }

  Widget _buildPhotoTab(BuildContext context, AppColors colors) {
    final bloc = context.read<ShareActivityBloc>();
    final hasPhoto = widget.state.backgroundPhoto != null;

    return Column(
      key: const ValueKey('photo_tab'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: _buildActionChip(
                colors: colors,
                icon: PhosphorIcons.camera,
                label: 'Camera',
                onTap: () => widget.onPickPhoto(ImageSource.camera),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildActionChip(
                colors: colors,
                icon: PhosphorIcons.image,
                label: 'Gallery',
                onTap: () => widget.onPickPhoto(ImageSource.gallery),
              ),
            ),
            if (hasPhoto) ...[
              const SizedBox(width: 8),
              _buildActionChip(
                colors: colors,
                icon: PhosphorIcons.trash,
                label: 'Clear',
                isDestructive: true,
                onTap: () {
                  context.read<HapticsCubit>().lightImpact();
                  bloc.add(const SharePhotoChanged(null));
                },
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'CANVAS RATIO',
              style: AppTextStyles.label(color: colors.textSecondary),
            ),
            SegmentedButton<ShareAspectRatio>(
              segments: const [
                ButtonSegment(value: ShareAspectRatio.square, label: Text('1:1')),
                ButtonSegment(value: ShareAspectRatio.story, label: Text('9:16')),
              ],
              selected: {widget.state.aspectRatio},
              style: SegmentedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                backgroundColor: colors.surfaceRaised,
                selectedBackgroundColor: colors.accent,
                selectedForegroundColor: colors.surface,
                foregroundColor: colors.textSecondary,
              ),
              onSelectionChanged: (set) {
                context.read<AudioCubit>().playToggleSwitch();
                bloc.add(ShareAspectRatioChanged(set.first));
              },
            ),
          ],
        ),
        if (hasPhoto) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                'DIM',
                style: AppTextStyles.label(color: colors.textSecondary),
              ),
              Expanded(
                child: _buildSlider(
                  context,
                  colors,
                  value: widget.state.dimming,
                  min: 0.0,
                  max: 0.7,
                  onChanged: (val) => bloc.add(ShareDimmingChanged(val)),
                ),
              ),
              Text(
                '${(widget.state.dimming * 100).round()}%',
                style: AppTextStyles.label(color: colors.textPrimary),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildStatsTab(BuildContext context, AppColors colors) {
    final bloc = context.read<ShareActivityBloc>();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final animDuration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 220);

    return Column(
      key: const ValueKey('stats_tab'),
      mainAxisSize: MainAxisSize.min,
      children: [
        // 1. Size
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'SIZE',
              style: AppTextStyles.label(color: colors.textSecondary),
            ),
            Row(
              children: [
                _buildSizePill(context, bloc, 'S', 0.70, colors),
                const SizedBox(width: 6),
                _buildSizePill(context, bloc, 'M', 0.85, colors),
                const SizedBox(width: 6),
                _buildSizePill(context, bloc, 'L', 1.00, colors),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),

        // 2. Overlay mode
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'ROUTE',
              style: AppTextStyles.label(color: colors.textSecondary),
            ),
            Wrap(
              spacing: 6,
              children: [
                _buildModePill(
                  context,
                  colors: colors,
                  label: 'Show',
                  active: widget.state.showRoute && !widget.state.routeOnly,
                  onTap: () {
                    context.read<AudioCubit>().playToggleSwitch();
                    if (widget.state.routeOnly) {
                      bloc.add(const ShareRouteOnlyToggled());
                    } else {
                      bloc.add(const ShareRouteToggled());
                    }
                  },
                ),
                _buildModePill(
                  context,
                  colors: colors,
                  label: 'Route Only',
                  active: widget.state.routeOnly,
                  onTap: () {
                    context.read<AudioCubit>().playToggleSwitch();
                    bloc.add(const ShareRouteOnlyToggled());
                  },
                ),
                if (widget.state.routeOnly)
                  _buildModePill(
                    context,
                    colors: colors,
                    label: '+ Stats',
                    active: widget.state.showRouteOnlyStats,
                    onTap: () {
                      context.read<AudioCubit>().playToggleSwitch();
                      bloc.add(const ShareRouteOnlyStatsToggled());
                    },
                  ),
                if (widget.state.routeOnly && widget.state.showRouteOnlyStats)
                  _buildModePill(
                    context,
                    colors: colors,
                    label: 'Icons',
                    active: widget.state.showRouteOnlyStatIcons,
                    onTap: () {
                      context.read<AudioCubit>().playToggleSwitch();
                      bloc.add(const ShareRouteOnlyStatIconsToggled());
                    },
                  ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),

        // 3. Accent color
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'ACCENT',
              style: AppTextStyles.label(color: colors.textSecondary),
            ),
            Row(
              children: ShareCanvasPresets.routePalette.map((option) {
                final color = option.color;
                final isSelected = widget.state.routeColor == color;
                return Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Semantics(
                    button: true,
                    selected: isSelected,
                    label: '${option.label} accent',
                    child: Tooltip(
                      message: option.label,
                      child: GestureDetector(
                        onTap: () {
                          context.read<AudioCubit>().playToggleSwitch();
                          context.read<HapticsCubit>().lightImpact();
                          bloc.add(ShareRouteColorChanged(color));
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isSelected
                                  ? colors.textPrimary
                                  : colors.border,
                              width: isSelected ? 2.5 : 1,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),

        // 4. Card background (smoothly expands/collapses when toggling Route Only)
        AnimatedSize(
          duration: animDuration,
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: widget.state.routeOnly
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'CARD',
                        style: AppTextStyles.label(color: colors.textSecondary),
                      ),
                      Row(
                        children: ShareCardBackground.values.map((bg) {
                          final active = widget.state.cardBackground == bg;
                          return Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: _buildModePill(
                              context,
                              colors: colors,
                              label: bg == ShareCardBackground.none
                                  ? 'Clear'
                                  : bg.label,
                              active: active,
                              onTap: () {
                                context.read<AudioCubit>().playToggleSwitch();
                                bloc.add(ShareCardBackgroundChanged(bg));
                              },
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildModePill(
    BuildContext context, {
    required AppColors colors,
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return Semantics(
      button: true,
      selected: active,
      child: GestureDetector(
        onTap: () {
          context.read<HapticsCubit>().lightImpact();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: active ? colors.accent : colors.surfaceRaised,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: active ? colors.accent : colors.border.withValues(alpha: 0.5),
            ),
          ),
          child: Text(
            label,
            style: AppTextStyles.label(
              color: active ? colors.surface : colors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActionChip({
    required AppColors colors,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool isDestructive = false,
  }) {
    final fg = isDestructive ? colors.error : colors.textPrimary;
    return Material(
      color: colors.surfaceRaised,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colors.border.withValues(alpha: 0.45)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 17, color: fg),
              const SizedBox(width: 6),
              Text(label, style: AppTextStyles.bodyMediumBold(color: fg)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSizePill(
    BuildContext context,
    ShareActivityBloc bloc,
    String label,
    double scale,
    AppColors colors,
  ) {
    final isSelected = (widget.state.overlayScale - scale).abs() < 0.05;
    return Semantics(
      button: true,
      selected: isSelected,
      child: GestureDetector(
      onTap: () {
        context.read<AudioCubit>().playToggleSwitch();
        context.read<HapticsCubit>().lightImpact();
        bloc.add(ShareScaleChanged(scale));
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? colors.accent : colors.surfaceRaised,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: isSelected
                ? colors.accent
                : colors.border.withValues(alpha: 0.5),
          ),
        ),
          child: Text(
            label,
            style: AppTextStyles.label(
              color: isSelected ? colors.surface : colors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSlider(
    BuildContext context,
    AppColors colors, {
    required double value,
    required double min,
    required double max,
    required ValueChanged<double> onChanged,
  }) {
    return SliderTheme(
      data: SliderTheme.of(context).copyWith(
        activeTrackColor: colors.accent,
        inactiveTrackColor: colors.surfaceRaised,
        thumbColor: colors.accent,
        trackHeight: 3,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
      ),
      child: Slider(value: value, min: min, max: max, onChanged: onChanged),
    );
  }
}
