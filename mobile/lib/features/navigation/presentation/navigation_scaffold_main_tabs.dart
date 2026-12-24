import 'dart:ui';
import 'dart:async';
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
import 'navigation_widget_genie_route.dart';
import 'navigation_widget_main_tab_bar.dart';
import 'navigation_widget_jelly_nav_action.dart';
import 'navigation_widget_retained_tabs.dart';

class MainScaffold extends StatefulWidget {
  const MainScaffold({super.key});

  @override
  State<MainScaffold> createState() => _MainScaffoldState();
}

class _MainScaffoldState extends State<MainScaffold>
    with TickerProviderStateMixin {
  // Underdamped jelly spring for the total navbar show/hide motion.
  static final _navBarSpring = SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: 210.0,
    ratio: 0.48,
  );
  static final _navBarJiggleSpring = SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: 290.0,
    ratio: 0.36,
  );

  bool _isAtBottom = false;
  final _confirmExit = ConfirmAppExit();
  OverlayEntry? _toastEntry;
  Timer? _toastTimer;
  late final AnimationController _navBarController;
  late final AnimationController _navBarJiggleController;
  bool _lastHideNavBar = false;
  final GlobalKey _fabKey = GlobalKey();
  int _fabJiggleToken = 0;

  @override
  void initState() {
    super.initState();
    _navBarController = AnimationController.unbounded(vsync: this, value: 1.0);
    _navBarJiggleController = AnimationController.unbounded(
      vsync: this,
      value: 0.0,
    );
  }

  @override
  void dispose() {
    _navBarController.dispose();
    _navBarJiggleController.dispose();
    _removeExitToast();
    super.dispose();
  }

  void _triggerNavBarJiggle({required int delta}) {
    if (!mounted || delta == 0 || MediaQuery.disableAnimationsOf(context)) {
      return;
    }
    final direction = delta.sign.toDouble();
    final magnitude = delta.abs().clamp(1, 2).toDouble();
    // Blend with live velocity so rapid tab switches carry momentum smoothly.
    final impulseVelocity =
        _navBarJiggleController.velocity * 0.35 +
        direction * (5.2 + 2.4 * (magnitude - 1.0));
    _navBarJiggleController.animateWith(
      SpringSimulation(
        _navBarJiggleSpring,
        _navBarJiggleController.value,
        0.0,
        impulseVelocity,
        snapToEnd: true,
      ),
    );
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
    final delta = tab.index - navigation.state.index;
    if (delta == 0) return;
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
    _triggerNavBarJiggle(delta: delta);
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
            child: RetainedTabs(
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
                animation: Listenable.merge([
                  _navBarController,
                  _navBarJiggleController,
                ]),
                builder: (context, child) {
                  final raw = _navBarController.value;
                  final progress = raw.clamp(0.0, 1.0);
                  final opacity = progress;
                  final dy = reduceMotion ? 0.0 : (1.0 - raw) * 1.25;
                  final jiggle = reduceMotion
                      ? 0.0
                      : _navBarJiggleController.value.clamp(-0.6, 0.6);
                  final energy = jiggle.abs();
                  final baseScale = reduceMotion
                      ? 1.0
                      : 0.94 + (0.06 * raw.clamp(0.0, 1.12));
                  final dx = jiggle * 14.0;
                  final scaleX = baseScale + energy * 0.08;
                  final scaleY = baseScale - energy * 0.065;
                  final skewX = -jiggle * 0.055;

                  return FractionalTranslation(
                    translation: Offset(0, dy),
                    child: Transform(
                      alignment: Alignment.bottomCenter,
                      transform: Matrix4.identity()
                        ..translateByDouble(dx, 0.0, 0.0, 1.0)
                        ..setEntry(0, 1, skewX)
                        ..scaleByDouble(scaleX, scaleY, 1.0, 1.0),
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
                              child: JellyNavAction(
                                buttonKey: _fabKey,
                                jiggleToken: _fabJiggleToken,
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
                                    _buildChatRouteFromFab(
                                      context,
                                      retroColors,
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

  Rect _fabRect(BuildContext context) {
    final screenSize = MediaQuery.sizeOf(context);
    final renderBox = _fabKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null ||
        !renderBox.hasSize ||
        screenSize.width == 0 ||
        screenSize.height == 0) {
      return Rect.fromLTWH(
        (screenSize.width - 84.0).clamp(0.0, screenSize.width),
        (screenSize.height - 96.0).clamp(0.0, screenSize.height),
        60.0,
        60.0,
      );
    }
    final topLeft = renderBox.localToGlobal(Offset.zero);
    return topLeft & renderBox.size;
  }

  void _triggerFabCatchJiggle() {
    if (!mounted) return;
    setState(() => _fabJiggleToken++);
  }

  PageRoute<void> _buildChatRouteFromFab(
    BuildContext context,
    AppColors fabColors,
  ) {
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final fabRect = _fabRect(context);
    var jiggledForClose = false;
    var isClosing = false;
    var statusListenerAttached = false;

    return PageRouteBuilder<void>(
      opaque: false,
      transitionDuration: reducedMotion
          ? Duration.zero
          : const Duration(milliseconds: 250),
      reverseTransitionDuration: reducedMotion
          ? Duration.zero
          : const Duration(milliseconds: 260),
      pageBuilder: (_, _, _) => const ChatScreen(),
      transitionsBuilder: (_, animation, _, child) {
        if (reducedMotion) {
          return GenieRouteTransition(
            animation: animation,
            targetRect: fabRect,
            reducedMotion: true,
            child: child,
          );
        }

        if (!statusListenerAttached) {
          statusListenerAttached = true;
          animation.addStatusListener((status) {
            if (status == AnimationStatus.reverse) {
              isClosing = true;
            } else if (status == AnimationStatus.forward) {
              isClosing = false;
              jiggledForClose = false;
            } else if (status == AnimationStatus.completed) {
              isClosing = false;
              jiggledForClose = false;
            } else if (status == AnimationStatus.dismissed &&
                !jiggledForClose) {
              jiggledForClose = true;
              _triggerFabCatchJiggle();
            }
          });
        }

        return AnimatedBuilder(
          animation: animation,
          builder: (_, transitionChild) {
            if (isClosing && !jiggledForClose && animation.value <= 0.14) {
              jiggledForClose = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                _triggerFabCatchJiggle();
              });
            }
            if (animation.value >= 1.0 ||
                (!isClosing && animation.value >= 0.50)) {
              return transitionChild!;
            }
            final fabOpacity = isClosing
                ? 1.0
                : Curves.easeOutCubic.transform(
                    (1.0 - (animation.value / 0.50)).clamp(0.0, 1.0),
                  );
            return Stack(
              fit: StackFit.expand,
              children: [
                transitionChild!,
                Positioned.fromRect(
                  rect: fabRect,
                  child: IgnorePointer(
                    child: Opacity(
                      opacity: fabOpacity,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: fabColors.accent,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          PhosphorIcons.sparkleFill,
                          color: fabColors.background,
                          size: 24,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
          child: GenieRouteTransition(
            animation: animation,
            targetRect: fabRect,
            child: child,
          ),
        );
      },
    );
  }
}
