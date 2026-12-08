import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/features/navigation/presentation/navigation_scaffold_main_tabs.dart';
import 'package:trailhead_mobile/features/onboarding/presentation/widgets/onboarding_widget_steps.dart';
import 'package:trailhead_mobile/features/onboarding/state_management/onboarding_bloc_setup.dart';
import 'package:trailhead_mobile/features/onboarding/state_management/onboarding_cubit_setup.dart';
import 'package:trailhead_mobile/shared/navigation/app_navigator.dart';
import 'package:trailhead_mobile/shared/state_management/global/audio_cubit_ui_sounds.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';
import 'package:trailhead_mobile/shared/widgets/pressable_scale.dart';

class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context) => MultiBlocProvider(
    providers: [
      BlocProvider(
        create: (_) =>
            context.read<CreateOnboardingBloc>()()
              ..add(OnboardingAction.checkPermissions),
      ),
      BlocProvider(
        create: (_) =>
            context.read<CreateOnboardingSetupCubit>()()
              ..loadExistingPreferences(),
      ),
    ],
    child: const _OnboardingFlow(),
  );
}

class _OnboardingFlow extends StatefulWidget {
  const _OnboardingFlow();

  @override
  State<_OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends State<_OnboardingFlow>
    with WidgetsBindingObserver {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  bool _goingForward = true;

  static const int _totalSteps = 5;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pageController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      context.read<OnboardingBloc>().add(OnboardingAction.checkPermissions);
    }
  }

  void _onPageChanged(int index) {
    setState(() {
      _goingForward = index >= _currentPage;
      _currentPage = index;
    });
    context.read<HapticsCubit>().selectionClick();
  }

  void _previousPage() {
    if (_currentPage <= 0) return;
    context.read<HapticsCubit>().lightImpact();
    _pageController.previousPage(
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  void _nextPage() {
    context.read<AudioCubit>().playNavRecord();
    context.read<HapticsCubit>().lightImpact();
    if (_currentPage < _totalSteps - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 340),
        curve: Curves.easeOutCubic,
      );
    } else {
      _finishOnboarding();
    }
  }

  Future<void> _finishOnboarding({bool isSkip = false}) async {
    context.read<AudioCubit>().playRunStart();
    context.read<HapticsCubit>().mediumImpact();
    final onboardingBloc = context.read<OnboardingBloc>();
    final setupCubit = context.read<OnboardingSetupCubit>();
    if (!isSkip || setupCubit.hasChanges) {
      try {
        await setupCubit.persistPreferences();
      } catch (_) {
        // Proceed even if preference persistence hits a transient issue.
      }
    }
    if (mounted) {
      onboardingBloc.add(OnboardingAction.finish);
    }
  }

  void _requestPermissions(OnboardingAction action) {
    context.read<HapticsCubit>().lightImpact();
    context.read<OnboardingBloc>().add(action);
  }

  void _onStatusChanged(BuildContext context, OnboardingStatus status) {
    if (status == OnboardingStatus.finished && AppNavigator.canPop(context)) {
      AppNavigator.replace(
        context,
        AppNavigator.materialPageRoute(builder: (_) => const MainScaffold()),
      );
      return;
    }
    final message = switch (status) {
      OnboardingStatus.granted => 'Tracking permissions are ready.',
      OnboardingStatus.denied =>
        'Some permissions are still off. You can continue or enable them in Settings.',
      OnboardingStatus.saveFailed =>
        'Could not save onboarding state. Please try again.',
      _ => null,
    };
    if (message != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final isLastPage = _currentPage == _totalSteps - 1;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final permissionStatus = context.watch<OnboardingBloc>().state;

    return BlocListener<OnboardingBloc, OnboardingStatus>(
      listener: _onStatusChanged,
      child: Scaffold(
        backgroundColor: colors.background,
        body: SafeArea(
          child: Column(
            children: [
              // Top Navigation Bar (Back + Brand + Skip)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_currentPage > 0)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: IconButton(
                              onPressed: _previousPage,
                              visualDensity: VisualDensity.compact,
                              tooltip: 'Back',
                              icon: Icon(
                                PhosphorIcons.arrowLeftBold,
                                color: colors.textSecondary,
                                size: 18,
                              ),
                            ),
                          ),
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: colors.accent.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            PhosphorIcons.pathBold,
                            color: colors.accent,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'TRAILHEAD',
                          style: AppTextStyles.title(
                            color: colors.textPrimary,
                          ).copyWith(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 2.0,
                          ),
                        ),
                      ],
                    ),
                    Visibility(
                      visible: !isLastPage,
                      maintainSize: true,
                      maintainAnimation: true,
                      maintainState: true,
                      child: AnimatedOpacity(
                        opacity: isLastPage ? 0.0 : 1.0,
                        duration: reduceMotion
                            ? Duration.zero
                            : const Duration(milliseconds: 180),
                        child: TextButton(
                          onPressed: isLastPage
                              ? null
                              : () => _finishOnboarding(isSkip: true),
                          style: TextButton.styleFrom(
                            foregroundColor: colors.textSecondary,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                          ),
                          child: Text(
                            'SKIP',
                            style: AppTextStyles.labelCaps(
                              color: colors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Continuous Kinetic Progress Bar
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 6),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    height: 3,
                    width: double.infinity,
                    color: colors.surfaceRaised,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: AnimatedFractionallySizedBox(
                        duration: reduceMotion
                            ? Duration.zero
                            : const Duration(milliseconds: 280),
                        curve: Curves.easeOutCubic,
                        widthFactor: (_currentPage + 1) / _totalSteps,
                        child: Container(color: colors.accent),
                      ),
                    ),
                  ),
                ),
              ),

              // 5-Step Interactive Onboarding PageView
              Expanded(
                child: AnimatedBuilder(
                  animation: _pageController,
                  builder: (context, _) {
                    final page = _pageController.hasClients &&
                            _pageController.position.haveDimensions
                        ? (_pageController.page ?? _currentPage.toDouble())
                        : _currentPage.toDouble();
                    double offsetFor(int index) =>
                        (page - index).clamp(-1.0, 1.0);

                    return PageView(
                      controller: _pageController,
                      onPageChanged: _onPageChanged,
                      children: [
                        OnboardingWelcomeStep(
                          colors: colors,
                          isActive: _currentPage == 0,
                          pageOffset: offsetFor(0),
                          totalSteps: _totalSteps,
                        ),
                        OnboardingGoalStep(
                          colors: colors,
                          isActive: _currentPage == 1,
                          pageOffset: offsetFor(1),
                          totalSteps: _totalSteps,
                        ),
                        OnboardingTargetStep(
                          colors: colors,
                          isActive: _currentPage == 2,
                          pageOffset: offsetFor(2),
                          totalSteps: _totalSteps,
                        ),
                        OnboardingRoadmapStep(
                          colors: colors,
                          isActive: _currentPage == 3,
                          pageOffset: offsetFor(3),
                          totalSteps: _totalSteps,
                        ),
                        OnboardingPermissionsStep(
                          colors: colors,
                          isActive: _currentPage == 4,
                          pageOffset: offsetFor(4),
                          totalSteps: _totalSteps,
                          status: permissionStatus,
                          onRequest: () =>
                              _requestPermissions(OnboardingAction.requestPermissions),
                          onRequestBackground: () => _requestPermissions(
                            OnboardingAction.requestBackgroundPermission,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),

              // Bottom Action CTA
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                child: PressableScale(
                  onTap: _nextPage,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 56),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: colors.accent,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: colors.accent.withValues(alpha: 0.35),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: _buildSportyCtaContent(isLastPage, reduceMotion),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSportyCtaContent(bool isLastPage, bool reduceMotion) {
    final label = switch (_currentPage) {
      0 => 'GET STARTED',
      1 => 'SET MY TARGET',
      2 => 'PREVIEW MY PLAN',
      3 => 'ALMOST READY',
      _ => 'START RUNNING',
    };

    return SizedBox(
      width: double.infinity,
      child: ClipRect(
        child: AnimatedSwitcher(
          duration: reduceMotion
              ? const Duration(milliseconds: 140)
              : const Duration(milliseconds: 280),
          reverseDuration: reduceMotion
              ? const Duration(milliseconds: 140)
              : const Duration(milliseconds: 180),
          switchInCurve: Curves.easeOutExpo,
          switchOutCurve: Curves.easeInCubic,
          layoutBuilder: (currentChild, previousChildren) {
            return Stack(
              alignment: Alignment.center,
              children: [...previousChildren, ?currentChild],
            );
          },
          transitionBuilder: (child, animation) {
            if (reduceMotion) {
              return FadeTransition(opacity: animation, child: child);
            }
            final isIncoming = child.key == ValueKey(_currentPage);
            final dir = _goingForward ? 1.0 : -1.0;
            final beginOffset = isIncoming
                ? Offset(0.22 * dir, 0)
                : Offset(-0.22 * dir, 0);
            final fade = isIncoming
                ? CurvedAnimation(
                    parent: animation,
                    curve: const Interval(0.15, 1.0, curve: Curves.easeOut),
                  )
                : CurvedAnimation(
                    parent: animation,
                    curve: const Interval(0.35, 1.0, curve: Curves.easeIn),
                  );
            return FadeTransition(
              opacity: fade,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: beginOffset,
                  end: Offset.zero,
                ).animate(animation),
                child: ScaleTransition(
                  scale: isIncoming
                      ? Tween<double>(begin: 0.96, end: 1.0).animate(animation)
                      : const AlwaysStoppedAnimation(1.0),
                  child: child,
                ),
              ),
            );
          },
          child: Row(
            key: ValueKey(_currentPage),
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodyLargeBold(
                    color: Colors.white,
                  ).copyWith(letterSpacing: 1.0),
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                isLastPage
                    ? PhosphorIcons.navigationArrowFill
                    : PhosphorIcons.arrowRightBold,
                color: Colors.white,
                size: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
