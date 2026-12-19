import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_quick_video_encoder/flutter_quick_video_encoder.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_isar.dart';
import 'package:trailhead_mobile/features/run_tracking/application/run_format_utils.dart';
import '../state_management/history_bloc_flyover_playback.dart';

typedef ProgressCallback = void Function(double progress, String status);

/// Video resolution choices for 3D flyover export.
enum VideoRenderQuality {
  p720(
    width: 720,
    label: '720p HD',
    badge: '720p',
    subtitle: 'Faster render • Compact file size',
    bitrate: 2800000,
  ),
  p1080(
    width: 1080,
    label: '1080p Full HD',
    badge: '1080p',
    subtitle: 'Crisp detail • Best for Stories & Reels',
    bitrate: 5500000,
  );

  final int width;
  final String label;
  final String badge;
  final String subtitle;
  final int bitrate;

  const VideoRenderQuality({
    required this.width,
    required this.label,
    required this.badge,
    required this.subtitle,
    required this.bitrate,
  });
}

/// Exports the 3D Flyover animation as a hardware-accelerated H.264 MP4 video
/// and triggers the system share sheet.
class FlyoverVideoExporter {
  bool _isCancelled = false;

  void cancel() {
    _isCancelled = true;
  }

  Future<String?> recordAndExport({
    required GlobalKey repaintKey,
    required FlyoverPlaybackBloc controller,
    required RunIsar run,
    required ProgressCallback onProgress,
    VideoRenderQuality quality = VideoRenderQuality.p720,
    int targetFps = 24,
    double videoDurationSeconds = 12.0,
  }) async {
    _isCancelled = false;
    controller.pause();

    final boundary =
        repaintKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) {
      throw Exception('Recording boundary is not ready');
    }

    final totalFrames = (videoDurationSeconds * targetFps).round().clamp(
      60,
      360,
    );
    final tempDir = await getTemporaryDirectory();
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final outputPath = '${tempDir.path}/trailhead_flyover_$timestamp.mp4';

    final size = boundary.size;
    final scaleRatio = (quality.width / size.width).clamp(1.0, 3.5);
    // Flutter rounds up to physical pixels. H.264 needs even dimensions.
    final width = (size.width * scaleRatio).ceil();
    final height = (size.height * scaleRatio).ceil();
    final videoWidth = width - width % 2;
    final videoHeight = height - height % 2;
    var finished = false;
    var finishing = false;
    if (_isCancelled) return null;

    try {
      onProgress(0.0, 'Initializing video encoder (${quality.badge})...');
      await FlutterQuickVideoEncoder.setup(
        width: videoWidth,
        height: videoHeight,
        fps: targetFps,
        videoBitrate: quality.bitrate,
        profileLevel: ProfileLevel.any,
        audioChannels: 0,
        audioBitrate: 0,
        sampleRate: 0,
        filepath: outputPath,
      );

      for (int i = 0; i < totalFrames; i++) {
        if (_isCancelled) return null;
        final t = i / (totalFrames - 1);
        // Seek is a Bloc event. The first paint updates the HUD and schedules
        // the camera move; the next paint contains the new camera transform.
        final applied = controller.stream.firstWhere(
          (state) => state.progress == t,
        );
        controller.seek(t);
        await applied;
        await WidgetsBinding.instance.endOfFrame;
        await WidgetsBinding.instance.endOfFrame;
        if (_isCancelled) return null;
        // Keep the previous grace period when images are still loading.
        if (PaintingBinding.instance.imageCache.pendingImageCount > 0) {
          await Future<void>.delayed(const Duration(milliseconds: 35));
          await WidgetsBinding.instance.endOfFrame;
        }
        if (_isCancelled) return null;

        final image = await boundary.toImage(pixelRatio: scaleRatio);
        final ByteData? data;
        try {
          if (image.width != width || image.height != height) {
            throw StateError('Capture dimensions changed during export');
          }
          data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        } finally {
          image.dispose();
        }
        if (_isCancelled) return null;
        if (data == null) throw StateError('Could not read frame pixels');
        await FlutterQuickVideoEncoder.appendVideoFrame(
          evenFrameBytes(data, width, height),
        );

        final progressPct = (i + 1) / totalFrames;
        onProgress(
          progressPct,
          'Rendering frame ${i + 1}/$totalFrames (${(progressPct * 100).toInt()}%)',
        );
      }

      if (_isCancelled) return null;
      onProgress(1.0, 'Finalizing video...');
      finishing = true;
      await FlutterQuickVideoEncoder.finish();
      if (_isCancelled) return null;
      finished = true;
      return outputPath;
    } finally {
      if (!finished) {
        if (!finishing) {
          try {
            await FlutterQuickVideoEncoder.finish();
          } catch (_) {}
        }
        try {
          final partial = File(outputPath);
          if (await partial.exists()) await partial.delete();
        } on FileSystemException catch (error) {
          debugPrint('Could not remove partial video: $error');
        }
      }
    }
  }

  /// Trim only the last odd row or column, preserving the source row stride.
  /// The usual even-width path sends a view without copying the frame.
  static Uint8List evenFrameBytes(ByteData data, int width, int height) {
    final bytes = Uint8List.sublistView(data);
    final stride = width * 4;
    final targetStride = (width - width % 2) * 4;
    final rows = height - height % 2;
    if (stride != targetStride) {
      for (var y = 1; y < rows; y++) {
        bytes.setRange(
          y * targetStride,
          (y + 1) * targetStride,
          bytes,
          y * stride,
        );
      }
    }
    return Uint8List.sublistView(bytes, 0, rows * targetStride);
  }

  /// Shares the generated video using SharePlus.
  static Future<void> shareVideo({
    required String filePath,
    required RunIsar run,
  }) async {
    final file = File(filePath);
    if (!await file.exists()) {
      throw Exception('Video file not found at $filePath');
    }

    final title = RunFormatUtils.getRunTitle(
      run.title,
      run.startTime,
      activityType: run.activityType ?? 'run',
      distanceM: run.distanceM,
    );

    final xFile = XFile(filePath, mimeType: 'video/mp4');
    await Share.shareXFiles([
      xFile,
    ], text: 'Reliving my $title with Trailhead 3D Flyover! 🏃‍♂️⛰️');
  }
}
