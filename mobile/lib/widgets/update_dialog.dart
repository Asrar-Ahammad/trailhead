import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:ota_update/ota_update.dart';
import 'package:trailhead_mobile/services/update_service.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';
import 'package:url_launcher/url_launcher.dart';

enum _UpdatePhase {
  available,
  downloading,
  installing,
  error,
}

/// Material 3 modal dialog for displaying release notes, downloading APK
/// updates in-app, and launching the Android package installer.
class UpdateDialog extends StatefulWidget {
  const UpdateDialog({
    super.key,
    required this.info,
    required this.updateService,
    this.onLater,
  });

  final UpdateInfo info;
  final UpdateService updateService;
  final VoidCallback? onLater;

  /// Presents [UpdateDialog] as a modal dialog.
  static Future<void> show(
    BuildContext context, {
    required UpdateInfo info,
    required UpdateService updateService,
    VoidCallback? onLater,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => UpdateDialog(
        info: info,
        updateService: updateService,
        onLater: onLater,
      ),
    );
  }

  @override
  State<UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<UpdateDialog> {
  _UpdatePhase _phase = _UpdatePhase.available;
  StreamSubscription<OtaEvent>? _subscription;
  int? _progress;
  String _errorMessage = 'Update failed. Try again.';

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  void _startDownload() {
    final apkUrl = widget.info.apkUrl;
    if (apkUrl == null) {
      _openReleasePage();
      return;
    }

    _subscription?.cancel();
    setState(() {
      _phase = _UpdatePhase.downloading;
      _progress = null;
    });

    _subscription = widget.updateService.startDownload(apkUrl).listen(
      _handleOtaEvent,
      onError: (_) {
        if (!mounted) return;
        setState(() {
          _phase = _UpdatePhase.error;
          _errorMessage = 'Update failed. Try again.';
        });
      },
    );
  }

  void _handleOtaEvent(OtaEvent event) {
    if (!mounted) return;

    switch (event.status) {
      case OtaStatus.DOWNLOADING:
        // Android can emit many identical integer percentages per second.
        // Keep the bar moving while waiting for a measurable first percent.
        final parsed = int.tryParse(event.value ?? '');
        if (parsed == null || parsed <= 0 || parsed > 100 ||
            parsed == _progress) {
          return;
        }
        setState(() {
          _phase = _UpdatePhase.downloading;
          _progress = parsed;
        });
      case OtaStatus.INSTALLING:
        setState(() {
          _phase = _UpdatePhase.installing;
        });
      case OtaStatus.INSTALLATION_DONE:
        Navigator.of(context).pop();
      case OtaStatus.CANCELED:
        setState(() {
          _phase = _UpdatePhase.available;
          _progress = null;
        });
      case OtaStatus.PERMISSION_NOT_GRANTED_ERROR:
        setState(() {
          _phase = _UpdatePhase.error;
          _errorMessage =
              'Allow Trailhead to install apps in settings, then retry.';
        });
      case OtaStatus.ALREADY_RUNNING_ERROR:
        setState(() {
          _phase = _UpdatePhase.error;
          _errorMessage = 'An update download is already in progress.';
        });
      case OtaStatus.CHECKSUM_ERROR:
        setState(() {
          _phase = _UpdatePhase.error;
          _errorMessage = 'Downloaded file verification failed. Try again.';
        });
      case OtaStatus.DOWNLOAD_ERROR:
      case OtaStatus.INTERNAL_ERROR:
      case OtaStatus.INSTALLATION_ERROR:
        setState(() {
          _phase = _UpdatePhase.error;
          _errorMessage = 'Update failed. Try again.';
        });
    }
  }

  Future<void> _cancelDownload() async {
    await _subscription?.cancel();
    _subscription = null;
    await widget.updateService.cancelDownload();
    if (!mounted) return;
    setState(() {
      _phase = _UpdatePhase.available;
      _progress = null;
    });
  }

  Future<void> _openReleasePage() async {
    final uri = Uri.tryParse(widget.info.htmlUrl);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  void _dismissLater() {
    widget.onLater?.call();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final canPop =
        _phase != _UpdatePhase.downloading && _phase != _UpdatePhase.installing;

    return PopScope(
      canPop: canPop,
      child: Dialog(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: colors.border),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
          child: SingleChildScrollView(
            child: AnimatedSwitcher(
              duration: disableAnimations
                  ? Duration.zero
                  : const Duration(milliseconds: 200),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              child: switch (_phase) {
                _UpdatePhase.available => _buildAvailable(context, colors),
                _UpdatePhase.downloading => _buildDownloading(context, colors),
                _UpdatePhase.installing => _buildInstalling(context, colors),
                _UpdatePhase.error => _buildError(context, colors),
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAvailable(BuildContext context, AppColors colors) {
    final hasApk = widget.info.apkUrl != null;
    final maxNotesHeight = MediaQuery.sizeOf(context).height * 0.45;

    return Column(
      key: const ValueKey('available'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Update ${widget.info.version} available',
          style: AppTextStyles.title(color: colors.textPrimary),
        ),
        const SizedBox(height: 16),
        Text(
          "WHAT'S NEW",
          style: AppTextStyles.labelCaps(color: colors.accent),
        ),
        const SizedBox(height: 8),
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxNotesHeight),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colors.surfaceRaised,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: colors.border),
            ),
            child: SingleChildScrollView(
              child: MarkdownBody(
                data: widget.info.notes,
                selectable: false,
                onTapLink: (_, href, _) {
                  if (href == null) return;
                  final uri = Uri.tryParse(href);
                  if (uri != null) {
                    launchUrl(uri, mode: LaunchMode.externalApplication);
                  }
                },
                styleSheet: MarkdownStyleSheet(
                  p: AppTextStyles.bodyMedium(color: colors.textSecondary),
                  strong: AppTextStyles.bodyMediumBold(
                    color: colors.textPrimary,
                  ),
                  em: AppTextStyles.bodyMedium(
                    color: colors.textSecondary,
                  ).copyWith(fontStyle: FontStyle.italic),
                  h1: AppTextStyles.title(color: colors.textPrimary),
                  h2: AppTextStyles.bodyLargeBold(color: colors.textPrimary),
                  h3: AppTextStyles.bodyMediumBold(color: colors.textPrimary),
                  listBullet: AppTextStyles.bodyMedium(color: colors.accent),
                  a: AppTextStyles.bodyMedium(color: colors.accent).copyWith(
                    decoration: TextDecoration.underline,
                    decorationColor: colors.accent,
                  ),
                  code: AppTextStyles.label(color: colors.textPrimary).copyWith(
                    backgroundColor: colors.surface,
                  ),
                  codeblockDecoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: colors.border),
                  ),
                  blockquoteDecoration: BoxDecoration(
                    border: Border(
                      left: BorderSide(color: colors.accent, width: 3),
                    ),
                  ),
                  horizontalRuleDecoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(color: colors.border),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: _SecondaryActionButton(
                label: 'Later',
                colors: colors,
                onTap: _dismissLater,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: _PrimaryActionButton(
                label: hasApk ? 'Download update' : 'Open release page',
                colors: colors,
                onTap: hasApk ? _startDownload : _openReleasePage,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDownloading(BuildContext context, AppColors colors) {
    final pct = _progress;
    final progressValue = pct != null ? pct / 100.0 : null;
    final label = pct != null ? 'Downloading… $pct%' : 'Downloading…';

    return Column(
      key: const ValueKey('downloading'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Updating to ${widget.info.version}',
          style: AppTextStyles.title(color: colors.textPrimary),
        ),
        const SizedBox(height: 18),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: progressValue,
            semanticsLabel: 'Downloading update',
            minHeight: 8,
            color: colors.accent,
            backgroundColor: colors.surfaceRaised,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          label,
          style: AppTextStyles.bodyMediumBold(color: colors.textSecondary)
              .copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
        ),
        const SizedBox(height: 20),
        _SecondaryActionButton(
          label: 'Cancel',
          colors: colors,
          onTap: _cancelDownload,
        ),
      ],
    );
  }

  Widget _buildInstalling(BuildContext context, AppColors colors) {
    return Column(
      key: const ValueKey('installing'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Update ready',
          style: AppTextStyles.title(color: colors.textPrimary),
        ),
        const SizedBox(height: 18),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            minHeight: 8,
            color: colors.accent,
            backgroundColor: colors.surfaceRaised,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Opening installer…',
          style: AppTextStyles.bodyMedium(color: colors.textSecondary),
        ),
      ],
    );
  }

  Widget _buildError(BuildContext context, AppColors colors) {
    return Column(
      key: const ValueKey('error'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Update failed',
          style: AppTextStyles.title(color: colors.error),
        ),
        const SizedBox(height: 12),
        Text(
          _errorMessage,
          style: AppTextStyles.bodyMedium(color: colors.textSecondary),
        ),
        const SizedBox(height: 20),
        _PrimaryActionButton(
          label: 'Retry',
          colors: colors,
          onTap: _startDownload,
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _SecondaryActionButton(
                label: 'Open in browser',
                colors: colors,
                onTap: _openReleasePage,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _SecondaryActionButton(
                label: 'Close',
                colors: colors,
                onTap: () => Navigator.of(context).pop(),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _PrimaryActionButton extends StatelessWidget {
  const _PrimaryActionButton({
    required this.label,
    required this.colors,
    required this.onTap,
  });

  final String label;
  final AppColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = Theme.of(context).brightness == Brightness.dark
        ? colors.background
        : colors.textPrimary;
    return FilledButton(
      onPressed: () {
        context.read<HapticsCubit>().lightImpact();
        onTap();
      },
      style: FilledButton.styleFrom(
        backgroundColor: colors.accent,
        foregroundColor: foreground,
        minimumSize: const Size.fromHeight(48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        textStyle: AppTextStyles.bodyMediumBold(color: foreground),
      ),
      child: Text(label, textAlign: TextAlign.center),
    );
  }
}

class _SecondaryActionButton extends StatelessWidget {
  const _SecondaryActionButton({
    required this.label,
    required this.colors,
    required this.onTap,
  });

  final String label;
  final AppColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: () {
        context.read<HapticsCubit>().lightImpact();
        onTap();
      },
      style: OutlinedButton.styleFrom(
        backgroundColor: colors.surfaceRaised,
        foregroundColor: colors.textPrimary,
        minimumSize: const Size.fromHeight(48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        side: BorderSide(color: colors.border),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        textStyle: AppTextStyles.bodyMediumBold(color: colors.textPrimary),
      ),
      child: Text(label, textAlign: TextAlign.center),
    );
  }
}
