import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';

class SettingsSectionHeader extends StatelessWidget {
  const SettingsSectionHeader({
    super.key,
    required this.title,
    required this.colors,
  });

  final String title;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, top: 24, bottom: 10),
      child: Text(
        title,
        style: GoogleFonts.pixelifySans(
          fontSize: 13.5,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.2,
          color: colors.accent,
        ),
      ),
    );
  }
}

class SettingsCardGroup extends StatelessWidget {
  const SettingsCardGroup({
    super.key,
    required this.children,
    required this.colors,
  });

  final List<Widget> children;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      items.add(children[i]);
      if (i < children.length - 1) {
        items.add(
          Divider(
            color: colors.border.withValues(alpha: 0.4),
            height: 1,
            indent: 58,
            endIndent: 16,
          ),
        );
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: colors.border.withValues(alpha: 0.55),
          width: 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(23),
        child: Column(children: items),
      ),
    );
  }
}

class SettingsRowTile extends StatefulWidget {
  const SettingsRowTile({
    super.key,
    required this.icon,
    required this.title,
    required this.colors,
    this.subtitle,
    this.subtitleColor,
    this.trailing,
    this.showCaret = true,
    this.iconColor,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final AppColors colors;
  final String? subtitle;
  final Color? subtitleColor;
  final Widget? trailing;
  final bool showCaret;
  final Color? iconColor;
  final VoidCallback? onTap;

  @override
  State<SettingsRowTile> createState() => _SettingsRowTileState();
}

class _SettingsRowTileState extends State<SettingsRowTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final colors = widget.colors;
    final accentTint = widget.iconColor ?? colors.accent;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap == null ? null : (_) => setState(() => _pressed = true),
      onTapUp: widget.onTap == null ? null : (_) => setState(() => _pressed = false),
      onTapCancel: widget.onTap == null ? null : () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: (_pressed && !reduceMotion) ? 0.985 : 1.0,
        duration: const Duration(milliseconds: 100),
        curve: Curves.easeOut,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 100),
          color: _pressed
              ? colors.surfaceRaised.withValues(alpha: 0.6)
              : Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: accentTint.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(widget.icon, color: accentTint, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      style: AppTextStyles.bodyLargeBold(
                        color: colors.textPrimary,
                      ),
                    ),
                    if (widget.subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        widget.subtitle!,
                        style: AppTextStyles.bodyMedium(
                          color: widget.subtitleColor ?? colors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (widget.trailing != null) ...[
                const SizedBox(width: 8),
                widget.trailing!,
              ] else if (widget.showCaret) ...[
                const SizedBox(width: 8),
                Icon(
                  PhosphorIcons.caretRight,
                  color: colors.textSecondary,
                  size: 18,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class SettingsSwitchTile extends StatelessWidget {
  const SettingsSwitchTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    required this.colors,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    return SettingsRowTile(
      icon: icon,
      title: title,
      subtitle: subtitle,
      colors: colors,
      showCaret: false,
      onTap: () => onChanged(!value),
      trailing: Switch.adaptive(
        value: value,
        onChanged: onChanged,
        activeTrackColor: colors.accent,
        activeThumbColor: colors.background,
      ),
    );
  }
}

class SettingsSegmentedOption<T> {
  const SettingsSegmentedOption({
    required this.value,
    required this.label,
  });

  final T value;
  final String label;
}

class SettingsSegmentedPill<T> extends StatefulWidget {
  const SettingsSegmentedPill({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    required this.colors,
  });

  final T value;
  final List<SettingsSegmentedOption<T>> options;
  final ValueChanged<T> onChanged;
  final AppColors colors;

  @override
  State<SettingsSegmentedPill<T>> createState() =>
      _SettingsSegmentedPillState<T>();
}

class _SettingsSegmentedPillState<T> extends State<SettingsSegmentedPill<T>>
    with SingleTickerProviderStateMixin {
  // Critically damped Apple-style spring (dampingRatio: 1.0, response: 0.30s).
  static final _spring = SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: 438.0,
    ratio: 1.0,
  );

  late final AnimationController _controller;
  int? _pressedIndex;

  int get _selectedIndex {
    final idx = widget.options.indexWhere((o) => o.value == widget.value);
    return idx < 0 ? 0 : idx;
  }

  @override
  void initState() {
    super.initState();
    _controller = AnimationController.unbounded(
      vsync: this,
      value: _selectedIndex.toDouble(),
    );
  }

  @override
  void didUpdateWidget(covariant SettingsSegmentedPill<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      final target = _selectedIndex.toDouble();
      if (MediaQuery.disableAnimationsOf(context)) {
        _controller.animateTo(
          target,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
        );
      } else {
        _controller.animateWith(
          SpringSimulation(
            _spring,
            _controller.value,
            target,
            _controller.velocity,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final count = widget.options.length;
    final onAccent = colors.background;

    return Container(
      height: 38,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: colors.surfaceRaised,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: colors.border.withValues(alpha: 0.4),
          width: 1,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final segmentWidth = constraints.maxWidth / count;
          return Stack(
            children: [
              AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final pos = _controller.value.clamp(0.0, (count - 1).toDouble());
                  return Transform.translate(
                    offset: Offset(pos * segmentWidth, 0),
                    child: Container(
                      width: segmentWidth,
                      height: double.infinity,
                      decoration: BoxDecoration(
                        color: colors.accent,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  );
                },
              ),
              Row(
                children: [
                  for (var i = 0; i < count; i++)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapDown: (_) => setState(() => _pressedIndex = i),
                        onTapUp: (_) => setState(() => _pressedIndex = null),
                        onTapCancel: () => setState(() => _pressedIndex = null),
                        onTap: () => widget.onChanged(widget.options[i].value),
                        child: AnimatedScale(
                          scale: _pressedIndex == i ? 0.94 : 1.0,
                          duration: const Duration(milliseconds: 100),
                          curve: Curves.easeOut,
                          child: Center(
                            child: Text(
                              widget.options[i].label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.labelCaps(
                                color: i == _selectedIndex
                                    ? onAccent
                                    : colors.textSecondary,
                              ).copyWith(fontSize: 11),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class SettingsSpringReveal extends StatefulWidget {
  const SettingsSpringReveal({
    super.key,
    required this.visible,
    required this.child,
  });

  final bool visible;
  final Widget child;

  @override
  State<SettingsSpringReveal> createState() => _SettingsSpringRevealState();
}

class _SettingsSpringRevealState extends State<SettingsSpringReveal>
    with SingleTickerProviderStateMixin {
  static final _spring = SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: 322.0,
    ratio: 1.0,
  );

  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController.unbounded(
      vsync: this,
      value: widget.visible ? 1.0 : 0.0,
    );
  }

  @override
  void didUpdateWidget(covariant SettingsSpringReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.visible != widget.visible) {
      final target = widget.visible ? 1.0 : 0.0;
      if (MediaQuery.disableAnimationsOf(context)) {
        _controller.animateTo(
          target,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        );
      } else {
        _controller.animateWith(
          SpringSimulation(
            _spring,
            _controller.value,
            target,
            _controller.velocity,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = _controller.value.clamp(0.0, 1.0);
        if (t <= 0.001) return const SizedBox.shrink();
        return ClipRect(
          child: Align(
            alignment: Alignment.topCenter,
            heightFactor: t,
            child: Opacity(opacity: t, child: child),
          ),
        );
      },
      child: widget.child,
    );
  }
}
