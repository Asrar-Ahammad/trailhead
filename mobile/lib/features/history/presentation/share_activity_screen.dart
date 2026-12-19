import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_isar.dart';
import 'package:trailhead_mobile/shared/navigation/app_navigator.dart';
import 'package:trailhead_mobile/shared/state_management/global/audio_cubit_ui_sounds.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';
import 'package:trailhead_mobile/shared/widgets/app_bar_backdrop.dart';

import '../state_management/history_bloc_share_activity.dart';
import 'widgets/history_widget_share_canvas.dart';
import 'widgets/history_widget_share_toolbar.dart';

/// Studio editor screen for customizing and sharing an activity photo card.
class ShareActivityScreen extends StatefulWidget {
  const ShareActivityScreen({
    super.key,
    required this.run,
    required this.points,
    this.maxElevationM,
  });

  final RunIsar run;
  final List<LatLng> points;
  final double? maxElevationM;

  @override
  State<ShareActivityScreen> createState() => _ShareActivityScreenState();
}

class _ShareActivityScreenState extends State<ShareActivityScreen> {
  final GlobalKey _previewKey = GlobalKey();
  final ImagePicker _picker = ImagePicker();
  final ValueNotifier<bool> _mapTilesLoaded = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _mapTilesLoaded.dispose();
    super.dispose();
  }

  Future<void> _waitForMapTiles() async {
    if (_mapTilesLoaded.value) return;
    final completer = Completer<void>();
    late final VoidCallback listener;
    listener = () {
      if (_mapTilesLoaded.value && !completer.isCompleted) {
        completer.complete();
      }
    };
    _mapTilesLoaded.addListener(listener);
    final timer = Timer(const Duration(seconds: 3), () {
      if (!completer.isCompleted) completer.complete();
    });
    try {
      await completer.future;
    } finally {
      timer.cancel();
      _mapTilesLoaded.removeListener(listener);
    }
  }

  Future<void> _pickPhoto(BuildContext context, ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 2400,
        maxHeight: 2400,
        imageQuality: 92,
      );
      if (!context.mounted || picked == null) return;
      context.read<HapticsCubit>().lightImpact();
      context.read<ShareActivityBloc>().add(
        SharePhotoChanged(File(picked.path)),
      );
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open image: $error')),
        );
      }
    }
  }

  Future<void> _exportAndShare(
    BuildContext context,
    ShareActivityState state,
  ) async {
    if (state.isExporting) return;
    context.read<AudioCubit>().playActivityTap();
    if (state.backgroundPhoto == null &&
        state.useMapBackground &&
        widget.points.isNotEmpty) {
      await _waitForMapTiles();
      if (!context.mounted) return;
    }
    await WidgetsBinding.instance.endOfFrame;
    if (!context.mounted) return;

    final boundary =
        _previewKey.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
    if (boundary == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Canvas preview is not ready yet.')),
      );
      return;
    }

    ui.Image? image;
    try {
      image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (!context.mounted) return;
      if (byteData == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to encode share image.')),
        );
        return;
      }

      context.read<ShareActivityBloc>().add(
        ShareExportRequested(
          pngBytes: byteData.buffer.asUint8List(),
          activityType: widget.run.activityType ?? 'run',
        ),
      );
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to capture image: $error')),
        );
      }
    } finally {
      image?.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final createBloc = context.read<CreateShareActivityBloc>();
    return BlocProvider(
      create: (_) => createBloc(),
      child: BlocConsumer<ShareActivityBloc, ShareActivityState>(
        listenWhen: (prev, curr) =>
            curr.errorMessage != null && curr.errorMessage != prev.errorMessage,
        listener: (context, state) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.errorMessage!)),
          );
          context.read<ShareActivityBloc>().add(const ShareErrorCleared());
        },
        builder: (context, state) {
          final colors = Theme.of(context).extension<AppColors>()!;
          return Scaffold(
            backgroundColor: colors.background,
            appBar: AppBar(
              backgroundColor: colors.surface.withValues(alpha: 0.78),
              elevation: 0,
              flexibleSpace: const AppBarBackdrop(),
              title: Text(
                'SHARE ACTIVITY',
                style: AppTextStyles.labelCaps(color: colors.textPrimary),
              ),
              leading: IconButton(
                tooltip: 'Close',
                icon: Icon(PhosphorIcons.x, color: colors.textPrimary),
                onPressed: () => AppNavigator.pop(context),
              ),
              actions: [
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: TextButton.icon(
                    onPressed: state.isExporting
                        ? null
                        : () => _exportAndShare(context, state),
                    icon: state.isExporting
                        ? SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: colors.surface,
                            ),
                          )
                        : Icon(
                            PhosphorIcons.shareNetworkBold,
                            size: 16,
                            color: colors.surface,
                          ),
                    label: Text(
                      'SHARE',
                      style: AppTextStyles.labelCaps(color: colors.surface),
                    ),
                    style: TextButton.styleFrom(
                      backgroundColor: colors.accent,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            body: LayoutBuilder(
              builder: (context, bounds) => Column(
                children: [
                  Expanded(
                    child: RepaintBoundary(
                      child: ShareActivityCanvas(
                        previewKey: _previewKey,
                        run: widget.run,
                        points: widget.points,
                        maxElevationM: widget.maxElevationM,
                        state: state,
                        mapTilesLoadedNotifier: _mapTilesLoaded,
                      ),
                    ),
                  ),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      // Reserve the 160px card plus the canvas padding and border.
                      // On short displays let the scrollable dock use up to 55%.
                      maxHeight: (bounds.maxHeight - 206).clamp(
                        bounds.maxHeight * 0.55,
                        bounds.maxHeight,
                      ),
                    ),
                    child: ShareActivityToolbar(
                      state: state,
                      hasRoutePoints: widget.points.length >= 2,
                      onPickPhoto: (source) => _pickPhoto(context, source),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
