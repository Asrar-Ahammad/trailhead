import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/shared/navigation/app_navigator.dart';
import 'package:trailhead_mobile/shared/state_management/global/audio_cubit_ui_sounds.dart';
import 'package:trailhead_mobile/shared/state_management/global/distance_unit_cubit.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';
import 'package:trailhead_mobile/shared/widgets/app_bar_backdrop.dart';
import '../../../shared/state_management/global/shoes_cubit_inventory.dart';
import '../../run_tracking/application/run_format_utils.dart';
import '../domain/shoes_repository_inventory.dart';
import '../state_management/shoes_bloc_activity.dart';
import '../state_management/shoes_bloc_edit_gear.dart';
import 'shoe_activities_screen.dart';
import 'shoes_dialog_edit_gear.dart';
import 'widgets/shoes_widget_detail_hero.dart';
import 'widgets/shoes_widget_recent_activity_card.dart';
import 'widgets/shoes_widget_telemetry_grid.dart';
import 'widgets/shoes_widget_wear_card.dart';

enum _ShoeEditMenuAction { editDetails, updatePhoto }

class ShoeDashboardScreen extends StatelessWidget {
  const ShoeDashboardScreen({super.key, required this.shoe});
  final ShoeGear shoe;

  @override
  Widget build(BuildContext context) => MultiBlocProvider(
    providers: [
      BlocProvider(
        create: (_) =>
            context.read<CreateShoeActivityBloc>()(shoe.clientShoeId),
      ),
      BlocProvider(create: (_) => context.read<CreateShoeEditBloc>()()),
    ],
    child: _ShoeDashboardContent(shoe),
  );
}

class _ShoeDashboardContent extends StatelessWidget {
  const _ShoeDashboardContent(this.initialShoe);
  final ShoeGear initialShoe;

  Future<void> _pickImage(BuildContext context, int? id) async {
    if (id == null) return;
    context.read<HapticsCubit>().lightImpact();
    try {
      final photo = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (photo != null && context.mounted) {
        context.read<AudioCubit>().playToggleSwitch();
        context.read<ShoeEditBloc>().add(SetShoePhoto(id, photo.path));
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open the photo picker.')),
        );
      }
    }
  }

  Future<void> _editLimit(
    BuildContext context,
    ShoeGear shoe,
    bool useMiles,
  ) async {
    context.read<HapticsCubit>().lightImpact();
    final colors = Theme.of(context).extension<AppColors>()!;
    final unit = RunFormatUtils.getUnitString(useMiles);
    final initialDisplay = useMiles ? shoe.limitKm * 0.621371 : shoe.limitKm;
    final initialValue = initialDisplay % 1 == 0
        ? initialDisplay.toStringAsFixed(0)
        : double.parse(initialDisplay.toStringAsFixed(2)).toString();

    final savedValue = await showDialog<double>(
      context: context,
      builder: (_) => _ShoeLimitDialog(
        colors: colors,
        unit: unit,
        useMiles: useMiles,
        initialValue: initialValue,
      ),
    );

    if (savedValue != null && context.mounted) {
      context.read<AudioCubit>().playToggleSwitch();
      context.read<HapticsCubit>().mediumImpact();
      context.read<ShoeEditBloc>().add(SetShoeLimit(shoe, savedValue));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final runsAsync = context.watch<ShoeActivityBloc>().state;
    final inventory = context.watch<ShoesCubit>().state.valueOrNull;
    final shoe =
        inventory?.where((item) => item.id == initialShoe.id).firstOrNull ??
        initialShoe;
    final processing = context.select((ShoeEditBloc bloc) => bloc.state.busy);
    final useMiles = context.watch<DistanceUnitCubit>().state;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return BlocListener<ShoeEditBloc, ShoeEditState>(
      listener: (context, state) {
        if (state.error case final error?) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(error)));
        }
      },
      child: Scaffold(
        backgroundColor: colors.background,
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          backgroundColor: colors.background.withValues(alpha: 0.78),
          elevation: 0,
          scrolledUnderElevation: 0,
          flexibleSpace: const AppBarBackdrop(),
          leading: IconButton(
            icon: Icon(PhosphorIcons.arrowLeft, color: colors.textPrimary),
            onPressed: () {
              context.read<HapticsCubit>().lightImpact();
              AppNavigator.pop(context);
            },
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'GEAR LAB',
                style: AppTextStyles.retroLabel(
                  color: colors.accent,
                ).copyWith(fontSize: 10, letterSpacing: 1.4),
              ),
              Text(
                shoe.name ?? 'Gear Stats',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.title(color: colors.textPrimary),
              ),
            ],
          ),
          actions: [
            PopupMenuButton<_ShoeEditMenuAction>(
              tooltip: 'Shoe options',
              icon: Icon(
                PhosphorIcons.dotsThreeVertical,
                color: colors.textPrimary,
              ),
              color: colors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: colors.border),
              ),
              onSelected: (action) {
                context.read<HapticsCubit>().lightImpact();
                switch (action) {
                  case _ShoeEditMenuAction.editDetails:
                    showShoeEditor(context, shoe: shoe);
                  case _ShoeEditMenuAction.updatePhoto:
                    _pickImage(context, shoe.id);
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: _ShoeEditMenuAction.editDetails,
                  child: Row(
                    children: [
                      Icon(
                        PhosphorIcons.pencilSimple,
                        size: 18,
                        color: colors.textPrimary,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Edit Details',
                        style: AppTextStyles.bodyMedium(
                          color: colors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: _ShoeEditMenuAction.updatePhoto,
                  enabled: !processing,
                  child: Row(
                    children: [
                      Icon(
                        PhosphorIcons.camera,
                        size: 18,
                        color: processing
                            ? colors.textDisabled
                            : colors.accent,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        shoe.imageUrl == null ? 'Add Photo' : 'Update Photo',
                        style: AppTextStyles.bodyMedium(
                          color: processing
                              ? colors.textDisabled
                              : colors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
        body: runsAsync.when(
          data: (data) {
            final runs = data.runs;
            final totalRuns = data.summary.count;
            final maxDistanceM = data.summary.longestMeters;
            final totalDistanceM = data.runs.isNotEmpty
                ? data.summary.totalMeters
                : shoe.distanceM;
            final displayDistance = RunFormatUtils.distanceInUnit(
              totalDistanceM,
              useMiles,
            );
            final displayMaxDist = RunFormatUtils.distanceInUnit(
              maxDistanceM,
              useMiles,
            );
            final distUnit = RunFormatUtils.getUnitString(useMiles);
            final formattedAvgPace = RunFormatUtils.formatPace(
              totalDistanceM,
              data.summary.durationSeconds,
              useMiles,
            );
            final totalTime = RunFormatUtils.formatDuration(
              data.summary.durationSeconds,
            );

            final topPadding =
                MediaQuery.paddingOf(context).top + kToolbarHeight + 12;

            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                20,
                topPadding,
                20,
                MediaQuery.paddingOf(context).bottom + 32,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ShoeDetailHero(
                    shoe: shoe,
                    colors: colors,
                    processing: processing,
                  ),
                  const SizedBox(height: 16),
                  _StaggeredSection(
                    delayMs: 60,
                    reduceMotion: reduceMotion,
                    child: ShoeWearCard(
                      colors: colors,
                      displayDistance: displayDistance,
                      limitKm: shoe.limitKm,
                      unitLabel: distUnit,
                      useMiles: useMiles,
                      isActive: shoe.isActive,
                      onEditLimit: () => _editLimit(context, shoe, useMiles),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _StaggeredSection(
                    delayMs: 120,
                    reduceMotion: reduceMotion,
                    child: ShoeTelemetryGrid(
                      colors: colors,
                      totalRuns: totalRuns,
                      avgPaceLabel: '$formattedAvgPace /$distUnit',
                      longestRunLabel:
                          '${displayMaxDist.toStringAsFixed(1)} $distUnit',
                      totalTimeLabel: totalTime,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _StaggeredSection(
                    delayMs: 180,
                    reduceMotion: reduceMotion,
                    child: ShoeRecentActivityCard(
                      colors: colors,
                      runs: runs,
                      useMiles: useMiles,
                      onTap: () {
                        context.read<HapticsCubit>().lightImpact();
                        AppNavigator.push(
                          context,
                          AppNavigator.materialPageRoute(
                            builder: (_) => ShoeActivitiesScreen(shoe: shoe),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
          loading: () => Center(
            child: CircularProgressIndicator(color: colors.accent),
          ),
          error: (err, stack) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Error loading stats: $err',
                textAlign: TextAlign.center,
                style: AppTextStyles.bodyMedium(color: colors.error),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StaggeredSection extends StatelessWidget {
  const _StaggeredSection({
    required this.delayMs,
    required this.reduceMotion,
    required this.child,
  });

  final int delayMs;
  final bool reduceMotion;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (reduceMotion) return child;
    final totalMs = 280 + delayMs;
    final start = delayMs / totalMs;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: totalMs),
      builder: (context, value, _) {
        final t = CurvedAnimation(
          parent: AlwaysStoppedAnimation(value),
          curve: Interval(start, 1.0, curve: Curves.easeOutCubic),
        ).value;
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, (1.0 - t) * 14),
            child: child,
          ),
        );
      },
    );
  }
}

class _ShoeLimitDialog extends StatefulWidget {
  const _ShoeLimitDialog({
    required this.colors,
    required this.unit,
    required this.useMiles,
    required this.initialValue,
  });

  final AppColors colors;
  final String unit;
  final bool useMiles;
  final String initialValue;

  @override
  State<_ShoeLimitDialog> createState() => _ShoeLimitDialogState();
}

class _ShoeLimitDialogState extends State<_ShoeLimitDialog> {
  late final TextEditingController _controller;
  static const _presetsKm = [400.0, 500.0, 600.0, 800.0, 1000.0];

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    return AlertDialog(
      backgroundColor: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: colors.border),
      ),
      title: Text(
        'Edit Mileage Limit',
        style: AppTextStyles.title(color: colors.textPrimary),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            autofocus: true,
            style: AppTextStyles.headline(color: colors.textPrimary),
            decoration: InputDecoration(
              suffixText: widget.unit,
              suffixStyle: AppTextStyles.labelCaps(color: colors.textSecondary),
              filled: true,
              fillColor: colors.surfaceRaised,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: colors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: colors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: colors.accent),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final preset in _presetsKm)
                ActionChip(
                  backgroundColor: colors.surfaceRaised,
                  side: BorderSide(color: colors.border),
                  label: Text(
                    '${(widget.useMiles ? preset * 0.621371 : preset).round()} ${widget.unit}',
                    style: AppTextStyles.label(color: colors.textPrimary),
                  ),
                  onPressed: () {
                    final val = widget.useMiles ? preset * 0.621371 : preset;
                    _controller.text = val.round().toString();
                  },
                ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            'CANCEL',
            style: AppTextStyles.labelCaps(color: colors.textSecondary),
          ),
        ),
        TextButton(
          onPressed: () {
            final text = _controller.text.trim();
            if (text == widget.initialValue) {
              Navigator.of(context).pop();
              return;
            }
            final parsed = double.tryParse(text);
            if (parsed == null || !parsed.isFinite || parsed <= 0) return;
            final limitKm = widget.useMiles ? parsed / 0.621371 : parsed;
            Navigator.of(context).pop(limitKm);
          },
          child: Text(
            'SAVE',
            style: AppTextStyles.labelCaps(color: colors.accent),
          ),
        ),
      ],
    );
  }
}
