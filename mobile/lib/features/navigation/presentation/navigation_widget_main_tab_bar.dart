import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_text_styles.dart';
import '../domain/navigation_entity_main_tab.dart';

class NavigationTabBar extends StatelessWidget {
  const NavigationTabBar({
    super.key,
    required this.selectedTab,
    required this.colors,
    required this.onTap,
    this.youAvatarPath,
  });

  final MainTab selectedTab;
  final AppColors colors;
  final ValueChanged<MainTab> onTap;
  final String? youAvatarPath;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _NavBarItem(
            isSelected: selectedTab == MainTab.home,
            label: 'Home',
            iconRegular: PhosphorIconsRegular.house,
            iconFill: PhosphorIconsFill.house,
            colors: colors,
            onTap: () => onTap(MainTab.home),
          ),
          const SizedBox(width: 4),
          _NavBarItem(
            isSelected: selectedTab == MainTab.record,
            label: 'Record',
            iconRegular: PhosphorIconsRegular.personSimpleRun,
            iconFill: PhosphorIconsFill.personSimpleRun,
            colors: colors,
            onTap: () => onTap(MainTab.record),
          ),
          const SizedBox(width: 4),
          _NavBarItem(
            isSelected: selectedTab == MainTab.you,
            label: 'You',
            iconRegular: PhosphorIconsRegular.user,
            iconFill: PhosphorIconsFill.user,
            avatarPath: youAvatarPath,
            colors: colors,
            onTap: () => onTap(MainTab.you),
          ),
        ],
      ),
    );
  }
}

class _NavBarItem extends StatefulWidget {
  const _NavBarItem({
    required this.isSelected,
    required this.label,
    required this.iconRegular,
    required this.iconFill,
    required this.colors,
    required this.onTap,
    this.avatarPath,
  });

  final bool isSelected;
  final String label;
  final IconData iconRegular;
  final IconData iconFill;
  final AppColors colors;
  final VoidCallback onTap;
  final String? avatarPath;

  @override
  State<_NavBarItem> createState() => _NavBarItemState();
}

class _NavBarItemState extends State<_NavBarItem>
    with SingleTickerProviderStateMixin {
  // Apple-style critically damped spring (dampingRatio: 1.0, response: 0.30s).
  static final _tabSpring = SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: 438.0,
    ratio: 1.0,
  );

  late final AnimationController _selectionController;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    _selectionController = AnimationController.unbounded(
      vsync: this,
      value: widget.isSelected ? 1.0 : 0.0,
    );
  }

  @override
  void didUpdateWidget(covariant _NavBarItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isSelected != widget.isSelected) {
      final target = widget.isSelected ? 1.0 : 0.0;
      if (MediaQuery.disableAnimationsOf(context)) {
        _selectionController.animateTo(
          target,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
        );
      } else {
        _selectionController.animateWith(
          SpringSimulation(
            _tabSpring,
            _selectionController.value,
            target,
            _selectionController.velocity,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _selectionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final onAccent =
        ThemeData.estimateBrightnessForColor(widget.colors.accent) ==
            Brightness.light
        ? Colors.black
        : Colors.white;

    return GestureDetector(
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) => setState(() => _isPressed = false),
      onTapCancel: () => setState(() => _isPressed = false),
      onTap: widget.onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedScale(
        scale: _isPressed ? 0.95 : 1.0,
        duration: const Duration(milliseconds: 100),
        curve: Curves.easeOut,
        child: AnimatedBuilder(
          animation: _selectionController,
          builder: (context, _) {
            final t = _selectionController.value.clamp(0.0, 1.0);
            final pillColor = Color.lerp(
              Colors.transparent,
              widget.colors.accent,
              t,
            );
            final contentColor = Color.lerp(
              widget.colors.textSecondary,
              onAccent,
              t,
            );
            final horizontalPadding = 18.0 + (2.0 * t);
            final hasAvatar =
                widget.avatarPath != null &&
                File(widget.avatarPath!).existsSync();
            final verticalPadding = hasAvatar ? (7.0 + 5.0 * t) : 12.0;

            return Container(
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPadding,
                vertical: verticalPadding,
              ),
              decoration: BoxDecoration(
                color: pillColor,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildLeading(contentColor, t, hasAvatar),
                  ClipRect(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      widthFactor: t,
                      child: Opacity(
                        opacity: t,
                        child: Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Text(
                            widget.label,
                            maxLines: 1,
                            softWrap: false,
                            style: AppTextStyles.bodyMediumBold(
                              color: contentColor,
                            ).copyWith(fontSize: 14),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildLeading(Color? contentColor, double t, bool hasAvatar) {
    final path = widget.avatarPath;
    if (hasAvatar && path != null) {
      final size = 32.0 - (10.0 * t);
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: contentColor ?? widget.colors.textSecondary,
            width: 1.5,
          ),
        ),
        child: ClipOval(
          child: Image.file(
            File(path),
            fit: BoxFit.cover,
            width: size,
            height: size,
          ),
        ),
      );
    }
    return PhosphorIcon(
      widget.isSelected ? widget.iconFill : widget.iconRegular,
      color: contentColor,
      size: 22,
    );
  }
}
