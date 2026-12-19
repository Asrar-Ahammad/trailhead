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
    this.hasRoutePoints = false,
  });

  final ShareActivityState state;
  final ValueChanged<ImageSource> onPickPhoto;
  final bool hasRoutePoints;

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
          Flexible(
            child: IndexedStack(
              index: _activeTab == _ShareStudioTab.photo ? 0 : 1,
              children: [
                _buildAnimatedTabPane(
                  isActive: _activeTab == _ShareStudioTab.photo,
                  inactiveOffset: const Offset(-0.04, 0),
                  reduceMotion: reduceMotion,
                  child: _buildPhotoTab(context, colors),
                ),
                _buildAnimatedTabPane(
                  isActive: _activeTab == _ShareStudioTab.stats,
                  inactiveOffset: const Offset(0.04, 0),
                  reduceMotion: reduceMotion,
                  child: _buildStatsTab(context, colors),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAnimatedTabPane({
    required bool isActive,
    required Offset inactiveOffset,
    required bool reduceMotion,
    required Widget child,
  }) {
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 220);
    return IgnorePointer(
      ignoring: !isActive,
      child: AnimatedOpacity(
        opacity: isActive ? 1.0 : 0.0,
        duration: duration,
        curve: Curves.easeOutCubic,
        child: AnimatedSlide(
          offset: (isActive || reduceMotion) ? Offset.zero : inactiveOffset,
          duration: duration,
          curve: Curves.easeOutCubic,
          child: SingleChildScrollView(primary: false, child: child),
        ),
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
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: selected ? colors.surface : colors.textSecondary,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    style: AppTextStyles.label(
                      color: selected ? colors.surface : colors.textSecondary,
                    ),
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
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: colors.border.withValues(alpha: 0.4)),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: AnimatedAlign(
              alignment: _activeTab == _ShareStudioTab.photo
                  ? Alignment.centerLeft
                  : Alignment.centerRight,
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              child: FractionallySizedBox(
                widthFactor: 0.5,
                heightFactor: 1.0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.accent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            ),
          ),
          Row(
            children: [
              tabButton(_ShareStudioTab.photo, PhosphorIcons.image, 'PHOTO'),
              tabButton(_ShareStudioTab.stats, PhosphorIcons.sliders, 'STATS'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoTab(BuildContext context, AppColors colors) {
    final bloc = context.read<ShareActivityBloc>();
    final hasPhoto = widget.state.backgroundPhoto != null;
    final hasMap = widget.state.useMapBackground;
    final hasCustomBackground = hasPhoto || hasMap;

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
            if (widget.hasRoutePoints) ...[
              const SizedBox(width: 8),
              Expanded(
                child: _buildActionChip(
                  colors: colors,
                  icon: PhosphorIcons.mapTrifoldFill,
                  label: 'Map',
                  isSelected: hasMap,
                  onTap: () {
                    context.read<AudioCubit>().playToggleSwitch();
                    context.read<HapticsCubit>().lightImpact();
                    bloc.add(ShareMapBackgroundSelected(!hasMap));
                  },
                ),
              ),
            ],
            if (hasCustomBackground) ...[
              const SizedBox(width: 8),
              Flexible(
                child: _buildActionChip(
                  colors: colors,
                  icon: PhosphorIcons.trash,
                  label: 'Clear',
                  isDestructive: true,
                  onTap: () {
                    context.read<HapticsCubit>().lightImpact();
                    bloc.add(const SharePhotoChanged(null));
                    bloc.add(const ShareMapBackgroundSelected(false));
                  },
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 6,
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
        if (hasMap) ...[
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            runSpacing: 6,
            children: [
              Text(
                'MAP STYLE',
                style: AppTextStyles.label(color: colors.textSecondary),
              ),
              Wrap(
                runSpacing: 6,
                children: ShareMapTheme.values.map((theme) {
                  final active = widget.state.mapTheme == theme;
                  return Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: _buildModePill(
                      context,
                      colors: colors,
                      label: theme.label,
                      active: active,
                      onTap: () {
                        context.read<AudioCubit>().playToggleSwitch();
                        bloc.add(ShareMapThemeChanged(theme));
                      },
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ],
        if (hasCustomBackground) ...[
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
    final isMapMode = widget.state.useMapBackground;

    return Column(
      key: const ValueKey('stats_tab'),
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!isMapMode) ...[
          // 1. Size
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            runSpacing: 6,
            children: [
              Text(
                'SIZE',
                style: AppTextStyles.label(color: colors.textSecondary),
              ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _buildSizePill(context, bloc, 'S', 0.70, colors),
                  _buildSizePill(context, bloc, 'M', 0.85, colors),
                  _buildSizePill(context, bloc, 'L', 1.00, colors),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),

          // 2. Overlay mode
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            runSpacing: 6,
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
                    label: 'Card',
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
        ],

        // 3. Accent color
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 6,
          children: [
            Text(
              'ACCENT',
              style: AppTextStyles.label(color: colors.textSecondary),
            ),
            Wrap(
              runSpacing: 6,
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

        // 4. Card background (shown for map layout or non-route-only overlay)
        if (isMapMode || !widget.state.routeOnly)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              runSpacing: 6,
              children: [
                Text(
                  'CARD',
                  style: AppTextStyles.label(color: colors.textSecondary),
                ),
                Wrap(
                  runSpacing: 6,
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
    bool isSelected = false,
  }) {
    final fg = isDestructive
        ? colors.error
        : isSelected
        ? colors.surface
        : colors.textPrimary;
    return Semantics(
      selected: isSelected,
      container: true,
      child: Material(
        color: isSelected ? colors.accent : colors.surfaceRaised,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isSelected
                    ? colors.accent
                    : colors.border.withValues(alpha: 0.45),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 17, color: fg),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.bodyMediumBold(color: fg),
                  ),
                ),
              ],
            ),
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
