import 'package:flutter/material.dart';
import 'package:trailhead_mobile/shared/navigation/app_navigator.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'home_widget_section_heading.dart';
import 'package:trailhead_mobile/features/stats/application/ai_coach_service.dart';
import 'package:trailhead_mobile/features/chat/presentation/chat_screen_coach_conversation.dart';

class HomeCoachCard extends StatelessWidget {
  final AiCoachData coachData;
  final AppColors colors;

  const HomeCoachCard({
    super.key,
    required this.coachData,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final hasFlag = coachData.fatigueFlag != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => AppNavigator.push(
              context,
              AppNavigator.materialPageRoute(
                builder: (_) => const ChatScreen(),
              ),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: HomeSectionHeading(
                'COACH',
                action: 'Ask Coach',
                actionIcon: PhosphorIcons.chatCircleDots,
                icon: PhosphorIcons.sparkleFill,
              ),
            ),
          ),
        ),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            Text(
              coachData.loadStatus,
              style: AppTextStyles.labelCaps(
                color: hasFlag ? colors.warning : colors.textPrimary,
              ),
            ),
            Text(
              coachData.isAiGenerated ? 'LLM ENHANCED' : 'LOCAL INTELLIGENCE',
              style: AppTextStyles.labelCaps(color: colors.textSecondary),
            ),
          ],
        ),
        if (hasFlag) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(PhosphorIcons.warningFill, color: colors.warning, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  coachData.fatigueFlag!,
                  style: AppTextStyles.bodyMediumBold(
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        _CoachAdvice(
          key: ValueKey(coachData.coachingFeedback),
          text: coachData.coachingFeedback,
          colors: colors,
        ),
      ],
    );
  }
}

class _CoachAdvice extends StatefulWidget {
  const _CoachAdvice({super.key, required this.text, required this.colors});
  final String text;
  final AppColors colors;
  @override
  State<_CoachAdvice> createState() => _CoachAdviceState();
}

class _CoachAdviceState extends State<_CoachAdvice> {
  bool expanded = false;
  @override
  Widget build(BuildContext context) {
    final style = AppTextStyles.bodyLarge(color: widget.colors.textSecondary);
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: widget.text, style: style),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 3,
        )..layout(maxWidth: constraints.maxWidth);
        final long = painter.didExceedMaxLines;
        painter.dispose();
        if (!long) return Text(widget.text, style: style);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AnimatedSize(
              alignment: Alignment.topLeft,
              curve: Curves.easeOutCubic,
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              child: Text(
                widget.text,
                style: style,
                maxLines: expanded ? null : 3,
                overflow: expanded
                    ? TextOverflow.visible
                    : TextOverflow.ellipsis,
              ),
            ),
            TextButton(
              onPressed: () => setState(() => expanded = !expanded),
              child: Text(
                expanded ? 'Show less' : 'Read more',
                style: AppTextStyles.bodyMediumBold(
                  color: widget.colors.textPrimary,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
