import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

class FormSheetNumberField extends StatelessWidget {
  const FormSheetNumberField({
    super.key,
    required this.label,
    required this.controller,
    required this.colors,
    this.allowDecimal = false,
  });

  final String label;
  final TextEditingController controller;
  final AppColors colors;
  final bool allowDecimal;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    keyboardType: TextInputType.numberWithOptions(decimal: allowDecimal),
    style: GoogleFonts.barlowCondensed(
      fontSize: 24,
      fontWeight: FontWeight.bold,
      color: colors.textPrimary,
    ),
    decoration: InputDecoration(
      labelText: label,
      labelStyle: AppTextStyles.label(color: colors.textSecondary),
      filled: true,
      fillColor: colors.surfaceRaised,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}
