import 'dart:ui';
import 'dart:async';
import 'dart:math' as math;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/services.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/features/chat/presentation/chat_screen_coach_conversation.dart';
import 'package:trailhead_mobile/features/you/state_management/you_bloc_activity_actions.dart';
import 'package:trailhead_mobile/shared/navigation/app_navigator.dart';
import 'package:trailhead_mobile/shared/state_management/global/navigation_cubit_main_tab.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/state_management/global/audio_cubit_ui_sounds.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import 'package:trailhead_mobile/shared/state_management/global/profile_cubit_photo.dart';
import 'package:trailhead_mobile/features/run_tracking/presentation/active_run_screen.dart';
import 'package:trailhead_mobile/shared/state_management/global/run_tracking_cubit_live_session.dart';
import 'package:trailhead_mobile/shared/state_management/global/run_tracking_cubit_route_map.dart';
import 'package:trailhead_mobile/features/home/presentation/home_screen.dart';
import 'package:trailhead_mobile/features/you/presentation/you_screen.dart';
import '../domain/navigation_entity_main_tab.dart';
import '../domain/navigation_use_case_confirm_exit.dart';
import 'navigation_widget_exit_toast.dart';
import 'navigation_widget_main_tab_bar.dart';

class MainScaffold extends StatefulWidget {
  const MainScaffold({super.key});

  @override
  State<MainScaffold> createState() => _MainScaffoldState();
}

class _MainScaffoldState extends State<MainScaffold>
    with SingleTickerProviderStateMixin {
  // Apple-style critically damped spring (dampingRatio: 1.0, response: 0.35s).
  static final _navBarSpring = SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: 322.0,
    ratio: 1.0,
  );

  bool _isAtBottom = false;
  final _confirmExit = ConfirmAppExit();
  OverlayEntry? _toastEntry;
  Timer? _toastTimer;
  late final AnimationController _navBarController;
  bool _lastHideNavBar = false;

  @override
  void initState() {
    super.initState();
    _navBarController = AnimationController.unbounded(vsync: this, value: 1.0);
  }

  @override
  void dispose() {
    _navBarController.dispose();
    _removeExitToast();
    super.dispose();
  }

  void _syncNavBarVisibility(bool hideNavBar, bool reduceMotion) {
    if (hideNavBar == _lastHideNavBar) return;
    _lastHideNavBar = hideNavBar;
    final target = hideNavBar ? 0.0 : 1.0;
    if (reduceMotion) {
      _navBarController.animateTo(
        target,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
      return;
    }
    _navBarController.animateWith(
      SpringSimulation(
        _navBarSpring,
        _navBarController.value,
        target,
        _navBarController.velocity,
      ),
    );
  }

  void _removeExitToast() {
    _toastTimer?.cancel();
    final entry = _toastEntry;
    _toastEntry = null;
    entry?.remove();
    entry?.dispose();
  }

  void _showExitToast(BuildContext context) {
    _removeExitToast();
    final colors = Theme.of(context).extension<AppColors>()!;
    final overlayState = Overlay.of(context);

    final entry = OverlayEntry(
      builder: (_) => NavigationExitToast(colors: colors),
    );

    _toastEntry = entry;
    overlayState.insert(entry);

    _toastTimer = Timer(const Duration(milliseconds: 2200), _removeExitToast);
  }

  void _onTabChanged(BuildContext context, MainTab tab) {
    if (_isAtBottom) setState(() => _isAtBottom = false);
    final tracker = context.read<RunTrackerCubit>();
    if (tab == MainTab.record && tracker.state.status == 'idle') {
      context.read<RunRouteMapCubit>().recenter();
      unawaited(tracker.fetchInitialLocation(force: true));
    }
  }

  void _selectTab(MainTab tab) {
    final navigation = context.read<NavigationCubit>();
    if (navigation.state == tab) return;
    context.read<HapticsCubit>().lightImpact();
    final audio = context.read<AudioCubit>();
    switch (tab) {
      case MainTab.home:
        audio.playNavHome();
      case MainTab.record:
        audio.playNavRecord();
      case MainTab.you:
        audio.playNavYou();
    }
    navigation.selectTab(tab);
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => context.read<CreateYouBloc>()(),
      child: Builder(builder: _buildScaffold),
    );
  }

  Future<void> _pickAndImportGpxFiles(BuildContext context) async {
    final youBloc = context.read<YouBloc>();
    context.read<HapticsCubit>().mediumImpact();
    context.read<AudioCubit>().playButtonTap();
    try {
      final selection = await FilePicker.pickFiles(
        type: FileType.any,
        allowMultiple: true,
      );
      if (selection == null || !context.mounted) return;
      final paths = selection.files
          .map((file) => file.path)
          .whereType<String>()
          .toList(growable: false);
      if (paths.isEmpty) return;
      youBloc.add(ImportGpxActivitiesEvent(paths));
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open GPX files: $error')),
        );
      }
    }
  }

  Widget _buildScaffold(BuildContext context) {
    final tab = context.watch<NavigationCubit>().state;
    final isRunning = context.select(
      (RunTrackerCubit tracker) => tracker.state.status == 'running',
    );
    final profilePhotoPath = context.watch<ProfilePhotoCubit>().state;
    final youState = context.watch<YouBloc>().state;
    final showHomeFab = tab == MainTab.home;
    final showYouImportFab =
        tab == MainTab.you &&
        youState.tabIndex == 0 &&
        youState.selected.isEmpty;
    final showActionFab = showHomeFab || showYouImportFab;
    final retroColors = Theme.of(context).extension<AppColors>()!;
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final gradientOpacity = isDarkMode ? 0.15 : 0.04;

    return BlocListener<NavigationCubit, MainTab>(
      listener: _onTabChanged,
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) async {
          if (didPop) return;
          context.read<AudioCubit>().playSystemBack();
          if (!_confirmExit(DateTime.now())) {
            _showExitToast(context);
            return;
          }

          _removeExitToast();
          await SystemNavigator.pop();
        },
        child: Scaffold(
          extendBody: true,
          // Home's input sheets handle keyboard insets on their own routes.
          resizeToAvoidBottomInset: tab != MainTab.home,
          body: NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              if (notification.metrics.axis == Axis.vertical) {
                final isAtBottom = notification.metrics.extentAfter < 20.0;
                if (isAtBottom != _isAtBottom) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) {
                      setState(() {
                        _isAtBottom = isAtBottom;
                      });
                    }
                  });
                }
              }
              return false;
            },
            child: IndexedStack(
              index: tab.index,
              children: const [HomeScreen(), ActiveRunScreen(), YouScreen()],
            ),
          ),
          bottomNavigationBar: () {
            final hideNavBar = isRunning && tab == MainTab.record;
            final reduceMotion = MediaQuery.disableAnimationsOf(context);
            _syncNavBarVisibility(hideNavBar, reduceMotion);

            return IgnorePointer(
              ignoring: hideNavBar,
              child: AnimatedBuilder(
                animation: _navBarController,
                builder: (context, child) {
                  final progress = _navBarController.value.clamp(0.0, 1.0);
                  final opacity = progress;
                  final dy = reduceMotion ? 0.0 : (1.0 - progress) * 1.25;
                  final scale = reduceMotion ? 1.0 : 0.94 + (0.06 * progress);

                  return FractionalTranslation(
                    translation: Offset(0, dy),
                    child: Transform.scale(
                      scale: scale,
                      alignment: Alignment.bottomCenter,
                      child: Opacity(
                        opacity: opacity,
                        child: child,
                      ),
                    ),
                  );
                },
                child: RepaintBoundary(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [
                          (_isAtBottom || tab == MainTab.record)
                              ? Colors.transparent
                              : Colors.black.withValues(
                                  alpha: gradientOpacity,
                                ),
                          Colors.transparent,
                        ],
                      ),
                    ),
                    child: SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                        child: Center(
                          heightFactor: 1.0,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.center,
                            child: SizedBox(
                              height: 60,
                              child: _SpringNavActionFab(
                                visible: showActionFab,
                                busy: showYouImportFab && youState.importing,
                                colors: retroColors,
                                icon: showYouImportFab
                                    ? PhosphorIcons.downloadFill
                                    : PhosphorIcons.sparkleFill,
                                tooltip: showYouImportFab
                                    ? 'Import GPX activity files'
                                    : 'AI Coach',
                                onTap: () {
                                  if (showYouImportFab) {
                                    _pickAndImportGpxFiles(context);
                                    return;
                                  }
                                  context.read<HapticsCubit>().mediumImpact();
                                  context.read<AudioCubit>().playButtonTap();
                                  AppNavigator.push(
                                    context,
                                    AppNavigator.materialPageRoute(
                                      builder: (_) => const ChatScreen(),
                                    ),
                                  );
                                },
                                navBar: ClipRRect(
                                  borderRadius: BorderRadius.circular(999),
                                  child: BackdropFilter(
                                    filter: ImageFilter.blur(
                                      sigmaX: 20.0,
                                      sigmaY: 20.0,
                                    ),
                                    child: Container(
                                      height: 60,
                                      decoration: BoxDecoration(
                                        color: retroColors.surfaceRaised
                                            .withValues(
                                              alpha: isDarkMode ? 0.90 : 0.94,
                                            ),
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                        border: Border.all(
                                          color: retroColors.border.withValues(
                                            alpha: isDarkMode ? 0.65 : 0.85,
                                          ),
                                          width: 1,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withValues(
                                              alpha: isDarkMode ? 0.35 : 0.14,
                                            ),
                                            blurRadius: 20,
                                            offset: const Offset(0, 8),
                                          ),
                                        ],
                                      ),
                                      child: NavigationTabBar(
                                        selectedTab: tab,
                                        colors: retroColors,
                                        youAvatarPath: profilePhotoPath,
                                        onTap: _selectTab,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          }(),
        ),
      ),
    );
  }
}

class _SpringNavActionFab extends StatefulWidget {
  const _SpringNavActionFab({
    required this.visible,
    required this.colors,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    required this.navBar,
    this.busy = false,
  });

  final bool visible;
  final AppColors colors;
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Widget navBar;
  final bool busy;

  @override
  State<_SpringNavActionFab> createState() => _SpringNavActionFabState();
}

class _SpringNavActionFabState extends State<_SpringNavActionFab>
    with SingleTickerProviderStateMixin {
  static final _showSpring = SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: 360.0,
    ratio: 0.78,
  );
  static final _hideSpring = SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: 420.0,
    ratio: 0.94,
  );

  late final AnimationController _controller;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController.unbounded(
      vsync: this,
      value: widget.visible ? 1.0 : 0.0,
    );
  }

  @override
  void didUpdateWidget(covariant _SpringNavActionFab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.visible != widget.visible) {
      final target = widget.visible ? 1.0 : 0.0;
      if (MediaQuery.disableAnimationsOf(context)) {
        _controller.animateTo(
          target,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
        );
      } else {
        _controller.animateWith(
          SpringSimulation(
            widget.visible ? _showSpring : _hideSpring,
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
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final fabButton = Tooltip(
      message: widget.tooltip,
      child: GestureDetector(
        onTapDown: widget.busy ? null : (_) => setState(() => _pressed = true),
        onTapUp: widget.busy ? null : (_) => setState(() => _pressed = false),
        onTapCancel:
            widget.busy ? null : () => setState(() => _pressed = false),
        onTap: widget.busy ? null : widget.onTap,
        child: AnimatedScale(
          scale: (_pressed && !reduceMotion) ? 0.92 : 1.0,
          duration: const Duration(milliseconds: 100),
          curve: Curves.easeOut,
          child: Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: widget.colors.accent,
              shape: BoxShape.circle,
            ),
            child: widget.busy
                ? Center(
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        color: widget.colors.background,
                        strokeWidth: 2.5,
                      ),
                    ),
                  )
                : Icon(
                    widget.icon,
                    color: widget.colors.background,
                    size: 24,
                  ),
          ),
        ),
      ),
    );

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final rawT = _controller.value;
        if (rawT <= 0.001) {
          return widget.navBar;
        }

        final clampedT = rawT.clamp(0.0, 1.12);
        final normT = rawT.clamp(0.0, 1.0);
        final rightSpace = 72.0 * clampedT;
        final dx = -72.0 * (1.0 - clampedT);
        final stretch = math.sin(math.pi * normT);
        final scaleX =
            reduceMotion ? 1.0 : (0.72 + 0.28 * clampedT) + 0.16 * stretch;
        final scaleY =
            reduceMotion ? 1.0 : (0.72 + 0.28 * clampedT) - 0.09 * stretch;
        final visibilityOpacity = (normT / 0.14).clamp(0.0, 1.0);

        return Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.centerRight,
          children: [
            // Paint FAB + gooey gel bridge behind the blurred navbar pill.
            Positioned(
              right: 0,
              top: 0,
              bottom: 0,
              width: 60,
              child: IgnorePointer(
                ignoring: !widget.visible,
                child: Opacity(
                  opacity: visibilityOpacity,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      if (!reduceMotion && normT > 0.04 && normT < 0.88)
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _GooeyGelBridgePainter(
                              progress: normT,
                              fabOffsetX: dx,
                              color: widget.colors.accent,
                            ),
                          ),
                        ),
                      Transform.translate(
                        offset: Offset(dx, 0),
                        child: Transform.scale(
                          scaleX: scaleX,
                          scaleY: scaleY,
                          child: child,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Navbar sits on top so the FAB emerges from and tucks behind it.
            Padding(
              padding: EdgeInsets.only(right: rightSpace),
              child: widget.navBar,
            ),
          ],
        );
      },
      child: fabButton,
    );
  }
}

class _GooeyGelBridgePainter extends CustomPainter {
  const _GooeyGelBridgePainter({
    required this.progress,
    required this.fabOffsetX,
    required this.color,
  });

  final double progress;
  final double fabOffsetX;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final centerY = size.height / 2;
    final fabCenterX = (size.width / 2) + fabOffsetX;
    // Anchor inside the navbar pill's right edge so the bridge is occluded cleanly.
    const anchorX = -26.0;
    if (fabCenterX <= anchorX + 4) return;

    final pinch = (1.0 - ((progress - 0.12) / 0.76).clamp(0.0, 1.0));
    final neckHalfHeight = 20.0 * pinch;
    if (neckHalfHeight <= 0.5) return;

    final midX = (anchorX + fabCenterX) / 2;
    const anchorHalfHeight = 24.0;
    final fabHalfHeight = 26.0 * (0.75 + 0.25 * progress);

    final path = Path()
      ..moveTo(anchorX, centerY - anchorHalfHeight)
      ..cubicTo(
        midX,
        centerY - neckHalfHeight,
        midX,
        centerY - neckHalfHeight,
        fabCenterX,
        centerY - fabHalfHeight,
      )
      ..lineTo(fabCenterX, centerY + fabHalfHeight)
      ..cubicTo(
        midX,
        centerY + neckHalfHeight,
        midX,
        centerY + neckHalfHeight,
        anchorX,
        centerY + anchorHalfHeight,
      )
      ..close();

    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _GooeyGelBridgePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.fabOffsetX != fabOffsetX ||
      oldDelegate.color != color;
}
