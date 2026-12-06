import 'package:flutter/material.dart';
import 'package:trailhead_mobile/features/onboarding/presentation/widgets/onboarding_widget_kinetic_headline.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';

/// Individual onboarding tour slide with kinetic display typography,
/// staggered copy reveal, and parallax preview container.
class OnboardingSlide extends StatelessWidget {
  const OnboardingSlide({
    super.key,
    required this.colors,
    required this.badge,
    required this.kineticLines,
    required this.description,
    required this.preview,
    required this.slideIndex,
    required this.totalSlides,
    required this.isActive,
    this.pageOffset = 0.0,
  });

  final AppColors colors;
  final String badge;
  final List<OnboardingKineticLine> kineticLines;
  final String description;
  final Widget preview;
  final int slideIndex;
  final int totalSlides;
  final bool isActive;
  final double pageOffset;

  @override
  Widget build(BuildContext context) {
    final stepNumber = (slideIndex + 1).toString().padLeft(2, '0');
    final totalNumber = totalSlides.toString().padLeft(2, '0');

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxHeight < 620;
        final headlineSize = isCompact ? 40.0 : 48.0;

        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(height: isCompact ? 8 : 14),
                    // Telemetry badge + editorial index
                    OnboardingKineticReveal(
                      isActive: isActive,
                      pageOffset: pageOffset,
                      parallaxFactor: 10,
                      offsetY: 10,
                      duration: const Duration(milliseconds: 320),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: colors.accentMuted,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: colors.accent.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Text(
                              badge,
                              style: AppTextStyles.retroLabel(
                                color: colors.accent,
                              ),
                            ),
                          ),
                          Text(
                            '$stepNumber / $totalNumber',
                            style: AppTextStyles.retroLabel(
                              color: colors.textSecondary,
                            ).copyWith(
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: isCompact ? 14 : 18),
                    // Kinetic display headline
                    OnboardingKineticHeadline(
                      lines: kineticLines,
                      colors: colors,
                      isActive: isActive,
                      pageOffset: pageOffset,
                      fontSize: headlineSize,
                    ),
                  ],
                ),
                SizedBox(height: isCompact ? 16 : 22),
                // Preview Card with subtle depth parallax
                Center(
                  child: OnboardingKineticReveal(
                    isActive: isActive,
                    delay: const Duration(milliseconds: 110),
                    duration: const Duration(milliseconds: 440),
                    offsetY: 18,
                    pageOffset: pageOffset,
                    parallaxFactor: 26,
                    child: preview,
                  ),
                ),
                SizedBox(height: isCompact ? 16 : 22),
                // Supporting editorial copy
                OnboardingKineticReveal(
                  isActive: isActive,
                  delay: const Duration(milliseconds: 180),
                  duration: const Duration(milliseconds: 400),
                  offsetY: 12,
                  pageOffset: pageOffset,
                  parallaxFactor: 12,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      description,
                      style: AppTextStyles.bodyMedium(
                        color: colors.textSecondary,
                      ).copyWith(height: 1.55),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
