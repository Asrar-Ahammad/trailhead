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
  });

  final MainTab selectedTab;
  final AppColors colors;
  final ValueChanged<MainTab> onTap;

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
  });

  final bool isSelected;
  final String label;
  final IconData iconRegular;
  final IconData iconFill;
  final AppColors colors;
  final VoidCallback onTap;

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

            return Container(
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPadding,
                vertical: 12,
              ),
              decoration: BoxDecoration(
                color: pillColor,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PhosphorIcon(
                    widget.isSelected ? widget.iconFill : widget.iconRegular,
                    color: contentColor,
                    size: 22,
                  ),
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
}
