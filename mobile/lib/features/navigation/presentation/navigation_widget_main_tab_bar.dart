import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_text_styles.dart';
import '../domain/navigation_entity_main_tab.dart';

class NavigationTabBar extends StatefulWidget {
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
  State<NavigationTabBar> createState() => _NavigationTabBarState();
}

class _NavigationTabBarState extends State<NavigationTabBar>
    with TickerProviderStateMixin {
  static final _leftSpring = SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: 255.0,
    ratio: 0.62,
  );
  static final _widthSpring = SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: 285.0,
    ratio: 0.64,
  );

  final GlobalKey _stackKey = GlobalKey();
  final List<GlobalKey> _itemKeys = List.generate(
    MainTab.values.length,
    (_) => GlobalKey(),
  );

  late final AnimationController _leftController;
  late final AnimationController _widthController;
  late final Listenable _pillListenable;
  bool _hasMeasured = false;
  double _targetLeft = 0.0;
  double _targetWidth = 0.0;
  bool _retargetScheduled = false;

  @override
  void initState() {
    super.initState();
    _leftController = AnimationController.unbounded(vsync: this, value: 0.0);
    _widthController = AnimationController.unbounded(vsync: this, value: 0.0);
    _pillListenable = Listenable.merge([_leftController, _widthController]);
    _schedulePillMeasure(animate: false);
  }

  @override
  void didUpdateWidget(covariant NavigationTabBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final tabChanged = oldWidget.selectedTab != widget.selectedTab;
    final avatarChanged = oldWidget.youAvatarPath != widget.youAvatarPath;
    if (tabChanged || avatarChanged) {
      _schedulePillMeasure(animate: tabChanged);
    }
  }

  @override
  void dispose() {
    _leftController.dispose();
    _widthController.dispose();
    super.dispose();
  }

  void _schedulePillMeasure({required bool animate}) {
    if (_retargetScheduled) return;
    _retargetScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _retargetScheduled = false;
      if (!mounted) return;
      _measureAndMovePill(animate: animate);
    });
  }

  Rect? _measureItemRect(int index) {
    final stackBox =
        _stackKey.currentContext?.findRenderObject() as RenderBox?;
    final itemBox =
        _itemKeys[index].currentContext?.findRenderObject() as RenderBox?;
    if (stackBox == null ||
        itemBox == null ||
        !stackBox.hasSize ||
        !itemBox.hasSize) {
      return null;
    }
    final topLeft = itemBox.localToGlobal(Offset.zero, ancestor: stackBox);
    return topLeft & itemBox.size;
  }

  void _measureAndMovePill({required bool animate}) {
    final rect = _measureItemRect(widget.selectedTab.index);
    if (rect == null) return;

    final left = rect.left;
    final width = rect.width;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    if (!_hasMeasured || !animate || reduceMotion) {
      _hasMeasured = true;
      _targetLeft = left;
      _targetWidth = width;
      _leftController.value = left;
      _widthController.value = width;
      return;
    }

    if ((left - _targetLeft).abs() < 0.5 &&
        (width - _targetWidth).abs() < 0.5) {
      return;
    }

    _targetLeft = left;
    _targetWidth = width;
    _leftController.animateWith(
      SpringSimulation(
        _leftSpring,
        _leftController.value,
        left,
        _leftController.velocity,
      ),
    );
    _widthController.animateWith(
      SpringSimulation(
        _widthSpring,
        _widthController.value,
        width,
        _widthController.velocity,
      ),
    );
  }

  double _pillCoverageForTab(int index) {
    if (!_hasMeasured || _widthController.value <= 0) {
      return widget.selectedTab.index == index ? 1.0 : 0.0;
    }
    final rect = _measureItemRect(index);
    if (rect == null || rect.width <= 0) {
      return widget.selectedTab.index == index ? 1.0 : 0.0;
    }
    final pillLeft = _leftController.value;
    final pillRight = pillLeft + _widthController.value.clamp(0.0, 400.0);
    final overlap =
        (math.min(pillRight, rect.right) - math.max(pillLeft, rect.left)).clamp(
          0.0,
          rect.width,
        );
    return (overlap / rect.width).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(6),
      child: Stack(
        key: _stackKey,
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: Listenable.merge([
                _leftController,
                _widthController,
              ]),
              builder: (context, _) {
                if (!_hasMeasured || _widthController.value <= 0) {
                  return const SizedBox.shrink();
                }
                final left = _leftController.value;
                final width = _widthController.value.clamp(0.0, 400.0);
                final velocity = _leftController.velocity.abs();
                final squash = MediaQuery.disableAnimationsOf(context)
                    ? 0.0
                    : (velocity / 3600.0).clamp(0.0, 0.07);

                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: left,
                      top: 0,
                      bottom: 0,
                      width: width,
                      child: Transform.scale(
                        scaleX: 1.0 + squash,
                        scaleY: 1.0 - squash * 0.85,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: widget.colors.accent,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _NavBarItem(
                key: _itemKeys[MainTab.home.index],
                tabIndex: MainTab.home.index,
                pillListenable: _pillListenable,
                pillCoverage: _pillCoverageForTab,
                isSelected: widget.selectedTab == MainTab.home,
                label: 'Home',
                iconRegular: PhosphorIconsRegular.house,
                iconFill: PhosphorIconsFill.house,
                colors: widget.colors,
                onTap: () => widget.onTap(MainTab.home),
                onLayoutChanged: () => _schedulePillMeasure(animate: true),
              ),
              const SizedBox(width: 4),
              _NavBarItem(
                key: _itemKeys[MainTab.record.index],
                tabIndex: MainTab.record.index,
                pillListenable: _pillListenable,
                pillCoverage: _pillCoverageForTab,
                isSelected: widget.selectedTab == MainTab.record,
                label: 'Record',
                iconRegular: PhosphorIconsRegular.personSimpleRun,
                iconFill: PhosphorIconsFill.personSimpleRun,
                colors: widget.colors,
                onTap: () => widget.onTap(MainTab.record),
                onLayoutChanged: () => _schedulePillMeasure(animate: true),
              ),
              const SizedBox(width: 4),
              _NavBarItem(
                key: _itemKeys[MainTab.you.index],
                tabIndex: MainTab.you.index,
                pillListenable: _pillListenable,
                pillCoverage: _pillCoverageForTab,
                isSelected: widget.selectedTab == MainTab.you,
                label: 'You',
                iconRegular: PhosphorIconsRegular.user,
                iconFill: PhosphorIconsFill.user,
                avatarPath: widget.youAvatarPath,
                colors: widget.colors,
                onTap: () => widget.onTap(MainTab.you),
                onLayoutChanged: () => _schedulePillMeasure(animate: true),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NavBarItem extends StatefulWidget {
  const _NavBarItem({
    super.key,
    required this.tabIndex,
    required this.pillListenable,
    required this.pillCoverage,
    required this.isSelected,
    required this.label,
    required this.iconRegular,
    required this.iconFill,
    required this.colors,
    required this.onTap,
    this.onLayoutChanged,
    this.avatarPath,
  });

  final int tabIndex;
  final Listenable pillListenable;
  final double Function(int index) pillCoverage;
  final bool isSelected;
  final String label;
  final IconData iconRegular;
  final IconData iconFill;
  final AppColors colors;
  final VoidCallback onTap;
  final VoidCallback? onLayoutChanged;
  final String? avatarPath;

  @override
  State<_NavBarItem> createState() => _NavBarItemState();
}

class _NavBarItemState extends State<_NavBarItem>
    with SingleTickerProviderStateMixin {
  // Gently underdamped spring matching the shared sliding pill.
  static final _tabSpring = SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: 265.0,
    ratio: 0.62,
  );

  late final AnimationController _selectionController;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    _selectionController = AnimationController.unbounded(
      vsync: this,
      value: widget.isSelected ? 1.0 : 0.0,
    )..addListener(_notifyLayout);
  }

  void _notifyLayout() {
    if (widget.isSelected) {
      widget.onLayoutChanged?.call();
    }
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
    _selectionController.removeListener(_notifyLayout);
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
          animation: Listenable.merge([
            _selectionController,
            widget.pillListenable,
          ]),
          builder: (context, _) {
            final t = _selectionController.value.clamp(0.0, 1.0);
            final reduceMotion = MediaQuery.disableAnimationsOf(context);
            final coverage = reduceMotion
                ? t
                : widget.pillCoverage(widget.tabIndex);
            final colorT = reduceMotion
                ? t
                : const Interval(
                    0.22,
                    0.85,
                    curve: Curves.easeOutCubic,
                  ).transform(coverage);
            final labelOpacity = reduceMotion
                ? t
                : const Interval(
                        0.40,
                        0.95,
                        curve: Curves.easeOutCubic,
                      ).transform(coverage) *
                      t;
            final contentColor = Color.lerp(
              widget.colors.textSecondary,
              onAccent,
              colorT,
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
                color: Colors.transparent,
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
                        opacity: labelOpacity,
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
