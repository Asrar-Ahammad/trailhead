import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../../shared/navigation/app_navigator.dart';
import '../../../shared/state_management/global/haptics_cubit_feedback.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_text_styles.dart';
import '../../profile/presentation/widgets/profile_widget_settings_primitives.dart';
import '../domain/data_management_repository_backups.dart';
import '../state_management/data_management_bloc_backups.dart';

class DataManagementPanel extends StatelessWidget {
  const DataManagementPanel({
    super.key,
    required this.onRestored,
    required this.onExportComplete,
  });

  final VoidCallback onRestored;
  final VoidCallback onExportComplete;

  @override
  Widget build(BuildContext context) {
    final createBloc = context.read<CreateDataManagementBloc>();
    final colors = Theme.of(context).extension<AppColors>()!;
    return BlocProvider(
      create: (_) => createBloc(),
      child: BlocConsumer<DataManagementBloc, DataManagementState>(
        listener: _showResult,
        builder: (context, state) {
          final busy = state is DataManagementBusy;
          return Column(
            children: [
              SettingsSpringReveal(
                visible: busy,
                child: LinearProgressIndicator(
                  color: colors.accent,
                  backgroundColor: colors.surfaceRaised,
                  minHeight: 2.5,
                ),
              ),
              SettingsRowTile(
                icon: PhosphorIcons.export,
                title: 'Export Data',
                subtitle:
                    'Save all activities, profile, API keys, shoes, and settings.',
                colors: colors,
                onTap: busy ? null : () => _startExport(context),
              ),
              Divider(
                color: colors.border.withValues(alpha: 0.4),
                height: 1,
                indent: 58,
                endIndent: 16,
              ),
              SettingsRowTile(
                icon: PhosphorIcons.mapTrifold,
                title: 'Export GPX Routes',
                subtitle: 'Save all completed GPS runs as GPX files.',
                colors: colors,
                onTap: busy ? null : () => _startExportRoutes(context),
              ),
              Divider(
                color: colors.border.withValues(alpha: 0.4),
                height: 1,
                indent: 58,
                endIndent: 16,
              ),
              SettingsRowTile(
                icon: PhosphorIcons.downloadSimple,
                title: 'Import Data',
                subtitle: 'Restore from a backup file (overwrites current data).',
                colors: colors,
                onTap: busy ? null : () => _chooseBackup(context),
              ),
            ],
          );
        },
      ),
    );
  }

  void _startExport(BuildContext context) {
    context.read<HapticsCubit>().lightImpact();
    context.read<DataManagementBloc>().add(
      const ExportBackup(BackupDestination.downloads),
    );
  }

  void _startExportRoutes(BuildContext context) {
    context.read<HapticsCubit>().lightImpact();
    context.read<DataManagementBloc>().add(const ExportRoutes());
  }

  Future<void> _chooseBackup(BuildContext context) async {
    context.read<HapticsCubit>().lightImpact();
    final colors = Theme.of(context).extension<AppColors>()!;
    try {
      final selection = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      final path = selection?.files.single.path;
      if (path == null || !context.mounted) return;

      final confirmed = await AppNavigator.dialog<bool>(
        context,
        (dialogContext) => AlertDialog(
          backgroundColor: colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: colors.border.withValues(alpha: 0.5)),
          ),
          title: Text(
            'Overwrite Existing Data?',
            style: AppTextStyles.title(color: colors.textPrimary),
          ),
          content: Text(
            'Importing this backup will overwrite all current activities, shoes, goals, profile details, API keys, and settings.',
            style: AppTextStyles.bodyMedium(color: colors.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => AppNavigator.pop(dialogContext, false),
              child: Text(
                'Cancel',
                style: AppTextStyles.bodyMediumBold(color: colors.textSecondary),
              ),
            ),
            TextButton(
              onPressed: () => AppNavigator.pop(dialogContext, true),
              child: Text(
                'Import & Overwrite',
                style: AppTextStyles.bodyMediumBold(color: colors.error),
              ),
            ),
          ],
        ),
      );
      if (confirmed != true || !context.mounted) return;
      context.read<DataManagementBloc>().add(
        RestoreBackup(path, BackupRestoreMode.overwrite),
      );
    } catch (error) {
      if (context.mounted) {
        _showMessage(context, 'Could not open backup: $error');
      }
    }
  }

  Future<void> _showResult(
    BuildContext context,
    DataManagementState state,
  ) async {
    switch (state) {
      case BackupExported(:final file, :final destination):
        if (destination == BackupDestination.share) {
          await _share(context, file.path);
          return;
        }
        onExportComplete();
        _showMessage(
          context,
          'Exported backup: ${file.name}',
          action: SnackBarAction(
            label: 'Share',
            onPressed: () => _share(context, file.path),
          ),
        );
      case RoutesExported(:final count):
        onExportComplete();
        _showMessage(
          context,
          count == 0
              ? 'No completed GPS runs found.'
              : 'Exported $count GPX routes.',
        );
      case BackupRestored(:final backup):
        onRestored();
        _showMessage(
          context,
          'Imported ${backup.runs} runs and ${backup.shoes} shoes.',
        );
      case DataManagementFailed(:final message):
        _showMessage(context, 'Data operation failed: $message');
      case DataManagementIdle() || DataManagementBusy():
        break;
    }
  }

  Future<void> _share(BuildContext context, String path) async {
    try {
      await SharePlus.instance.share(
        ShareParams(files: [XFile(path)], text: 'Trailhead Data Export'),
      );
    } catch (error) {
      if (context.mounted) {
        _showMessage(context, 'Could not share backup: $error');
      }
    }
  }

  void _showMessage(
    BuildContext context,
    String message, {
    SnackBarAction? action,
  }) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message), action: action));
  }
}
