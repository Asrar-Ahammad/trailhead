import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../navigation/app_navigator.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'inset_sheet_body.dart';

class FormBottomSheet extends StatelessWidget {
  const FormBottomSheet({
    super.key,
    required this.colors,
    required this.title,
    required this.closeTooltip,
    required this.submitLabel,
    required this.onSubmit,
    required this.children,
  });

  final AppColors colors;
  final String title;
  final String closeTooltip;
  final String submitLabel;
  final VoidCallback? onSubmit;
  final List<Widget> children;

  static Future<T?> show<T>(
    BuildContext context, {
    required AppColors colors,
    required WidgetBuilder builder,
  }) => AppNavigator.bottomSheet<T>(
    context,
    builder,
    backgroundColor: colors.surface,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
  );

  @override
  Widget build(BuildContext context) => InsetSheetBody(
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: colors.textSecondary.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.8,
                  color: colors.textPrimary,
                ),
              ),
            ),
            IconButton(
              tooltip: closeTooltip,
              onPressed: () => AppNavigator.pop(context),
              icon: Icon(
                PhosphorIcons.x,
                color: colors.textSecondary,
                size: 20,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        ...children,
        const SizedBox(height: 24),
        ElevatedButton(
          onPressed: onSubmit,
          style: ElevatedButton.styleFrom(
            backgroundColor: colors.accent,
            foregroundColor: colors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
          child: Text(submitLabel, textAlign: TextAlign.center),
        ),
      ],
    ),
  );
}

class FormSheetSectionLabel extends StatelessWidget {
  const FormSheetSectionLabel(this.label, {super.key, required this.colors});

  final String label;
  final AppColors colors;

  @override
  Widget build(BuildContext context) => Text(
    label,
    style: AppTextStyles.labelCaps(
      color: colors.textSecondary,
    ).copyWith(fontSize: 10),
  );
}
