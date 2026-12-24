import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/di/dependency_injection.dart';
import '../../../shared/state_management/global/audio_cubit_ui_sounds.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/theme/app_text_styles.dart';
import '../data/coach_memory.dart';
import '../data/nightly_memory_sync.dart';
import '../domain/user_memory_snapshot.dart';

String memoryStatusLabel(CoachMemory? store, NightlyMemorySync? nightly) {
  final hasNightly =
      (nightly?.enabled ?? false) || nightly?.lastUpdatedAt != null;
  final hasCustom = store?.enabled ?? false;
  final status = switch ((hasNightly, hasCustom)) {
    (true, true) => 'Memory & notes on',
    (true, false) => 'Auto memory on',
    (false, true) => 'Custom notes on',
    (false, false) => 'Memory off',
  };
  return store != null ? '${store.style} · $status' : status;
}

class _SavedMemoryEntry {
  const _SavedMemoryEntry({
    required this.index,
    required this.category,
    required this.value,
    required this.updatedDate,
  });

  final int index;
  final String category;
  final String value;
  final String updatedDate;
}

class MemoryScreen extends StatelessWidget {
  const MemoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors =
        Theme.of(context).extension<AppColors>() ??
        (Theme.of(context).brightness == Brightness.dark
            ? AppColors.dark
            : AppColors.light);
    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: colors.surface,
        elevation: 0,
        title: Text(
          'MEMORY',
          style: AppTextStyles.retroLabelLarge(color: colors.textPrimary),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.xl,
          ),
          children: const [MemoryPanel(embedded: true)],
        ),
      ),
    );
  }
}

class MemoryPanel extends StatefulWidget {
  const MemoryPanel({super.key, this.embedded = false});
  final bool embedded;
  @override
  State<MemoryPanel> createState() => _MemoryPanelState();
}

class _MemoryPanelState extends State<MemoryPanel> {
  final store = getIt<CoachMemory>();
  late final NightlyMemorySync? nightly =
      getIt.isRegistered<NightlyMemorySync>() ? getIt<NightlyMemorySync>() : null;

  bool _syncing = false;
  bool _loadingMemories = false;
  List<_SavedMemoryEntry> _savedNotes = const [];
  UserMemorySnapshot? _snapshot;

  @override
  void initState() {
    super.initState();
    _loadMemories();
  }

  void _playToggleSound() {
    try {
      context.read<AudioCubit>().playToggleSwitch();
    } catch (_) {}
  }

  AppColors _colorsOf(BuildContext context) =>
      Theme.of(context).extension<AppColors>() ??
      (Theme.of(context).brightness == Brightness.dark
          ? AppColors.dark
          : AppColors.light);

  TextStyle _tabularLabel(Color color) => AppTextStyles.label(
    color: color,
  ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

  TextStyle _tabularBody(Color color) => AppTextStyles.bodyMedium(
    color: color,
  ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

  Future<void> _loadMemories() async {
    if (_loadingMemories) return;
    _loadingMemories = true;
    try {
      final notes = <_SavedMemoryEntry>[];
      for (var i = 0; i < CoachMemory.categories.length; i++) {
        try {
          final existing = await store.read(i);
          final value = (existing?['value'] as String?)?.trim();
          if (value == null || value.isEmpty) continue;
          final rawDate = existing?['updatedAt']?.toString() ?? '';
          final updatedDate = rawDate.contains('T')
              ? rawDate.split('T').first
              : rawDate;
          notes.add(
            _SavedMemoryEntry(
              index: i,
              category: CoachMemory.categories[i],
              value: value,
              updatedDate: updatedDate,
            ),
          );
        } catch (_) {
          continue;
        }
      }
      final snap = await nightly?.loadSnapshot();
      if (!mounted) return;
      setState(() {
        _savedNotes = notes;
        _snapshot = snap;
      });
    } finally {
      _loadingMemories = false;
    }
  }

  Future<void> perform(Future<void> Function() task) async {
    try {
      await task();
      if (mounted) {
        setState(() {});
        await _loadMemories();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is FormatException
                  ? error.message
                  : 'Could not update protected notes.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _updateNightlyNow() async {
    final sync = nightly;
    if (sync == null || _syncing) return;
    setState(() => _syncing = true);
    try {
      final snap = await sync.refreshNow();
      if (!mounted) return;
      setState(() => _snapshot = snap);
      await _loadMemories();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Memory updated.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not update memory.')),
      );
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _viewSnapshotDialog() async {
    final colors = _colorsOf(context);
    final snap = await nightly?.loadSnapshot() ?? _snapshot;
    if (!mounted) return;
    if (snap != null) {
      setState(() => _snapshot = snap);
    }
    final content = snap != null
        ? snap.toPromptContext(maxChars: 2400)
        : 'No memory snapshot yet.';
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: colors.surface,
        title: Text(
          'Memory snapshot',
          style: AppTextStyles.title(color: colors.textPrimary),
        ),
        content: SingleChildScrollView(
          child: SelectableText(
            content,
            style: _tabularBody(colors.textSecondary),
          ),
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
            onPressed: () => Navigator.pop(c),
            child: Text(
              'Close',
              style: AppTextStyles.bodyMediumBold(color: colors.accent),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDateTime(DateTime dt) {
    final local = dt.toLocal();
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    final hour24 = local.hour;
    final period = hour24 >= 12 ? 'PM' : 'AM';
    final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
    final min = local.minute.toString().padLeft(2, '0');
    return '$y-$m-$d $hour12:$min $period';
  }

  String _formatDist(double meters, String unit) {
    final safe = meters.isFinite && meters >= 0 ? meters : 0.0;
    if (unit == 'mi') return '${(safe / 1609.344).toStringAsFixed(1)} mi';
    return '${(safe / 1000.0).toStringAsFixed(1)} km';
  }

  String _formatDuration(int totalSeconds) {
    final s = totalSeconds < 0 ? 0 : totalSeconds;
    final h = s ~/ 3600;
    final m = (s % 3600) ~/ 60;
    if (h > 0) return '${h}h ${m}m';
    return '${m}m';
  }

  String _formatPace(double secPerKm, String unit) {
    if (!secPerKm.isFinite || secPerKm <= 0) return '--';
    final perUnit = unit == 'mi' ? secPerKm * 1.609344 : secPerKm;
    final rounded = perUnit.round();
    final min = rounded ~/ 60;
    final sec = (rounded % 60).toString().padLeft(2, '0');
    return '$min:$sec/$unit';
  }

  Widget _buildStoredMemoriesSection(AppColors colors) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Stored memories',
            style: AppTextStyles.bodyLargeBold(color: colors.textPrimary),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Personal notes saved on this device.',
            style: AppTextStyles.bodyMedium(color: colors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (_savedNotes.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: colors.surfaceRaised,
                borderRadius: BorderRadius.circular(AppSpacing.sm),
                border: Border.all(color: colors.border),
              ),
              child: Text(
                'No saved personal notes yet.',
                style: AppTextStyles.bodyMedium(color: colors.textSecondary),
              ),
            )
          else
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: colors.surfaceRaised,
                borderRadius: BorderRadius.circular(AppSpacing.sm),
                border: Border.all(color: colors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var idx = 0; idx < _savedNotes.length; idx++) ...[
                    if (idx > 0)
                      Divider(height: 1, color: colors.border),
                    _buildSavedNoteRow(_savedNotes[idx], colors),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSavedNoteRow(_SavedMemoryEntry entry, AppColors colors) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  entry.category.toUpperCase(),
                  style: AppTextStyles.label(color: colors.accent),
                ),
              ),
              if (entry.updatedDate.isNotEmpty)
                Text(
                  entry.updatedDate,
                  style: _tabularLabel(colors.textSecondary),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            entry.value,
            style: AppTextStyles.bodyMedium(color: colors.textPrimary),
          ),
        ],
      ),
    );
  }

  Widget _buildNightlySection(AppColors colors, {bool showTopDivider = true}) {
    final sync = nightly;
    if (sync == null) return const SizedBox.shrink();
    final lastUpdated = sync.lastUpdatedAt;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showTopDivider)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Divider(height: AppSpacing.lg, color: colors.border),
          )
        else
          const SizedBox(height: AppSpacing.md),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Text(
            'Automatic memory update',
            style: AppTextStyles.bodyLargeBold(color: colors.textPrimary),
          ),
        ),
        SwitchListTile(
          title: Text(
            'Update automatically after each activity',
            style: AppTextStyles.bodyLarge(color: colors.textPrimary),
          ),
          subtitle: Text(
            'Builds a private on-device summary from your runs, walks, goals, and notes.',
            style: AppTextStyles.bodyMedium(color: colors.textSecondary),
          ),
          activeThumbColor: colors.accent,
          value: sync.enabled,
          onChanged: (v) {
            _playToggleSound();
            perform(() => sync.setEnabled(v));
          },
        ),
        SwitchListTile(
          title: Text(
            'Store recent activities in memory',
            style: AppTextStyles.bodyLarge(color: colors.textPrimary),
          ),
          subtitle: Text(
            'Off fetches matching activities directly from your database when you chat.',
            style: AppTextStyles.bodyMedium(color: colors.textSecondary),
          ),
          activeThumbColor: colors.accent,
          value: sync.includeRecentActivities,
          onChanged: (v) {
            _playToggleSound();
            perform(() async {
              await sync.setIncludeRecentActivities(v);
              if (sync.enabled) {
                await sync.refreshNow();
              }
            });
          },
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                lastUpdated != null
                    ? 'Last updated: ${_formatDateTime(lastUpdated)}'
                    : 'Last updated: Not yet synced',
                style: _tabularLabel(colors.textSecondary),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Updated automatically after each activity',
                style: _tabularLabel(colors.textSecondary),
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(44, 44),
                      side: BorderSide(color: colors.accent),
                      foregroundColor: colors.accent,
                    ),
                    onPressed: _syncing ? null : _updateNightlyNow,
                    child: _syncing
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: colors.accent,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Text(
                                'Updating...',
                                style: AppTextStyles.bodyMediumBold(
                                  color: colors.accent,
                                ),
                              ),
                            ],
                          )
                        : Text(
                            'Update now',
                            style: AppTextStyles.bodyMediumBold(
                              color: colors.accent,
                            ),
                          ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(44, 44),
                    ),
                    onPressed: _viewSnapshotDialog,
                    child: Text(
                      'View snapshot',
                      style: AppTextStyles.bodyMediumBold(
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (_snapshot != null) ...[
          const SizedBox(height: AppSpacing.md),
          _buildSnapshotInlineCard(_snapshot!, colors),
        ],
        const SizedBox(height: AppSpacing.sm),
      ],
    );
  }

  Widget _buildSnapshotInlineCard(UserMemorySnapshot snap, AppColors colors) {
    final unit = snap.distanceUnit;
    final profileParts = <String>[
      if (snap.profile.preferredName != null) snap.profile.preferredName!,
      if (snap.profile.age != null) '${snap.profile.age} yrs',
      if (snap.profile.gender != null) snap.profile.gender!,
    ];

    final lifetimeText =
        '${snap.lifetime.runCount} runs (${_formatDist(snap.lifetime.runDistanceM, unit)}, '
        '${_formatDuration(snap.lifetime.runDurationS)}) · '
        '${snap.lifetime.walkCount} walks (${_formatDist(snap.lifetime.walkDistanceM, unit)}, '
        '${_formatDuration(snap.lifetime.walkDurationS)}) · '
        '${snap.lifetime.totalSteps} steps';

    final recent7dText = _formatWindowLine(snap.recent7d, unit);
    final recent28dText = _formatWindowLine(snap.recent28d, unit);

    final journal = snap.journalSummary;
    final journalParts = <String>[
      '${journal.entryCount} entries',
      if (journal.avgEffort != null)
        'effort ${journal.avgEffort!.toStringAsFixed(1)}/5',
      if (journal.avgEnergy != null)
        'energy ${journal.avgEnergy!.toStringAsFixed(1)}/5',
      if (journal.avgMood != null)
        'mood ${journal.avgMood!.toStringAsFixed(1)}/5',
      if (journal.avgSleep != null)
        'sleep ${journal.avgSleep!.toStringAsFixed(1)}/5',
      if (journal.avgSatisfaction != null)
        'satisfaction ${journal.avgSatisfaction!.toStringAsFixed(1)}/5',
      if (journal.discomfortCount > 0)
        'discomfort ${journal.discomfortCount}',
    ];

    final rows = <Widget>[
      if (profileParts.isNotEmpty)
        _buildFactRow('Profile', profileParts.join(' · '), colors),
      _buildFactRow('Lifetime', lifetimeText, colors),
      _buildFactRow('Last 7 days', recent7dText, colors),
      _buildFactRow('Last 28 days', recent28dText, colors),
      if (snap.personalRecords.isNotEmpty)
        _buildListFactRow('Personal records', snap.personalRecords, colors),
      if (snap.goals.isNotEmpty)
        _buildListFactRow('Goals', snap.goals, colors),
      if (snap.shoes.isNotEmpty)
        _buildListFactRow('Shoes', snap.shoes, colors),
      if (snap.trainingPlan != null && snap.trainingPlan!.trim().isNotEmpty)
        _buildFactRow('Training plan', snap.trainingPlan!.trim(), colors),
      if (journal.entryCount > 0)
        _buildFactRow('Journal summary', journalParts.join(' · '), colors),
      if (snap.recentActivities.isNotEmpty)
        _buildListFactRow('Recent activities', snap.recentActivities, colors)
      else
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Text(
            'Recent activities: fetched on demand from database',
            style: AppTextStyles.bodyMedium(color: colors.textSecondary),
          ),
        ),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: colors.surfaceRaised,
          borderRadius: BorderRadius.circular(AppSpacing.sm),
          border: Border.all(color: colors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'SYNCED USER MEMORY',
                      style: AppTextStyles.label(color: colors.accent),
                    ),
                  ),
                  Text(
                    snap.dateKey,
                    style: _tabularLabel(colors.textSecondary),
                  ),
                ],
              ),
            ),
            for (final row in rows) ...[
              Divider(height: 1, color: colors.border),
              row,
            ],
          ],
        ),
      ),
    );
  }

  String _formatWindowLine(UserMemoryWindow w, String unit) {
    final pace = w.avgRunPaceSPerKm;
    final paceText = pace != null && pace.isFinite && pace > 0
        ? ' · avg ${_formatPace(pace, unit)}'
        : '';
    return '${w.runCount} runs (${_formatDist(w.runDistanceM, unit)}) · '
        '${w.walkCount} walks (${_formatDist(w.walkDistanceM, unit)})$paceText';
  }

  Widget _buildFactRow(String label, String value, AppColors colors) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: AppTextStyles.label(color: colors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(value, style: _tabularBody(colors.textPrimary)),
        ],
      ),
    );
  }

  Widget _buildListFactRow(
    String label,
    List<String> items,
    AppColors colors,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: AppTextStyles.label(color: colors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.xs),
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Text(
                '• $item',
                style: _tabularBody(colors.textPrimary),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> edit(int i) async {
    final existing = await store.read(i);
    if (!mounted) return;
    final colors = _colorsOf(context);
    String value = existing?['value'] ?? '';
    bool expires = existing?['expiresAt'] != null;
    final result = await showDialog<String>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, refresh) => AlertDialog(
          backgroundColor: colors.surface,
          title: Text(
            CoachMemory.categories[i],
            style: AppTextStyles.title(color: colors.textPrimary),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Only notes you save are remembered. Do not enter passwords or API keys.',
                  style: AppTextStyles.bodyMedium(color: colors.textSecondary),
                ),
                if (existing != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Added by you · ${existing["updatedAt"].toString().split("T").first}',
                    style: AppTextStyles.label(color: colors.textSecondary)
                        .copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  initialValue: value,
                  maxLength: i == 0 ? 32 : 300,
                  maxLines: 3,
                  style: AppTextStyles.bodyLarge(color: colors.textPrimary),
                  decoration: InputDecoration(
                    counterStyle: AppTextStyles.label(
                      color: colors.textSecondary,
                    ),
                  ),
                  onChanged: (v) => value = v,
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  activeColor: colors.accent,
                  title: Text(
                    'Expire 30 days after saving',
                    style: AppTextStyles.bodyMedium(color: colors.textPrimary),
                  ),
                  value: expires,
                  onChanged: (v) => refresh(() => expires = v ?? false),
                ),
              ],
            ),
          ),
          actions: [
            if (existing != null)
              TextButton(
                style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
                onPressed: () => Navigator.pop(c, 'delete'),
                child: Text(
                  'Delete',
                  style: AppTextStyles.bodyMediumBold(color: colors.error),
                ),
              ),
            TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
              onPressed: () => Navigator.pop(c),
              child: Text(
                'Cancel',
                style: AppTextStyles.bodyMediumBold(
                  color: colors.textSecondary,
                ),
              ),
            ),
            TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
              onPressed: () => Navigator.pop(c, 'save'),
              child: Text(
                existing == null ? 'Save' : 'Replace',
                style: AppTextStyles.bodyMediumBold(color: colors.accent),
              ),
            ),
          ],
        ),
      ),
    );
    if (result == 'delete') await store.remove(i);
    if (result == 'save') {
      await store.save(
        i,
        value,
        expiresAt: expires
            ? DateTime.now().add(const Duration(days: 30))
            : null,
      );
    }
  }

  Widget _buildStyleTile(AppColors colors) {
    return ListTile(
      title: Text(
        'Style',
        style: AppTextStyles.bodyLarge(color: colors.textPrimary),
      ),
      trailing: DropdownButton<String>(
        value: store.style,
        dropdownColor: colors.surface,
        style: AppTextStyles.bodyLarge(color: colors.textPrimary),
        items: [
          for (final s in CoachMemory.styles)
            DropdownMenuItem(value: s, child: Text(s)),
        ],
        onChanged: (v) => perform(() async {
          if (v != null) await store.prefs.setString('ai_personality', v);
        }),
      ),
    );
  }

  Widget _buildLocalMemorySwitch(AppColors colors) {
    return SwitchListTile(
      title: Text(
        'Use local memory',
        style: AppTextStyles.bodyLarge(color: colors.textPrimary),
      ),
      subtitle: Text(
        'Saved only on this device. Turning off memory keeps notes until you clear them.',
        style: AppTextStyles.bodyMedium(color: colors.textSecondary),
      ),
      activeThumbColor: colors.accent,
      value: store.enabled,
      onChanged: (v) {
        _playToggleSound();
        perform(() => store.enable(v));
      },
    );
  }

  List<Widget> _buildCategoryTiles(AppColors colors) {
    if (!store.enabled) return const [];
    return [
      for (int i = 0; i < CoachMemory.categories.length; i++)
        ListTile(
          title: Text(
            CoachMemory.categories[i],
            style: AppTextStyles.bodyLarge(color: colors.textPrimary),
          ),
          leading: Switch(
            activeThumbColor: colors.accent,
            value: store.allowed(i),
            onChanged: (v) {
              _playToggleSound();
              perform(() => store.allow(i, v));
            },
          ),
          trailing: store.allowed(i)
              ? Icon(Icons.edit_outlined, color: colors.textSecondary)
              : null,
          onTap: store.allowed(i) ? () => perform(() => edit(i)) : null,
        ),
    ];
  }

  Widget _buildClearMemoryButton(AppColors colors) {
    return TextButton(
      style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
      onPressed: () => perform(() async {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            backgroundColor: colors.surface,
            title: Text(
              'Clear all remembered notes?',
              style: AppTextStyles.title(color: colors.textPrimary),
            ),
            content: Text(
              'This cannot be undone. Recorded activities will stay.',
              style: AppTextStyles.bodyMedium(color: colors.textSecondary),
            ),
            actions: [
              TextButton(
                style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
                onPressed: () => Navigator.pop(c),
                child: Text(
                  'Cancel',
                  style: AppTextStyles.bodyMediumBold(
                    color: colors.textSecondary,
                  ),
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
                onPressed: () => Navigator.pop(c, true),
                child: Text(
                  'Clear',
                  style: AppTextStyles.bodyMediumBold(color: colors.error),
                ),
              ),
            ],
          ),
        );
        if (confirmed == true) {
          await store.clear();
          await nightly?.clear();
        }
      }),
      child: Text(
        'Clear memory',
        style: AppTextStyles.bodyMediumBold(color: colors.error),
      ),
    );
  }

  Widget _buildSurfaceCard(AppColors colors, Widget child) {
    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }

  Widget _buildSectionLabel(AppColors colors, String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: Text(text, style: AppTextStyles.labelCaps(color: colors.accent)),
    );
  }

  Widget _buildEmbeddedContent(AppColors colors) {
    final categoryTiles = _buildCategoryTiles(colors);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSurfaceCard(
          colors,
          Column(
            children: [
              _buildStyleTile(colors),
              Divider(height: 1, color: colors.border),
              _buildLocalMemorySwitch(colors),
              for (final tile in categoryTiles) ...[
                Divider(height: 1, color: colors.border),
                tile,
              ],
            ],
          ),
        ),
        _buildSectionLabel(colors, 'STORED MEMORIES'),
        _buildSurfaceCard(
          colors,
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: _buildStoredMemoriesSection(colors),
          ),
        ),
        if (nightly != null) ...[
          _buildSectionLabel(colors, 'MEMORY SYNC'),
          _buildSurfaceCard(
            colors,
            _buildNightlySection(colors, showTopDivider: false),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        _buildSurfaceCard(
          colors,
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Center(child: _buildClearMemoryButton(colors)),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = _colorsOf(context);
    if (widget.embedded) {
      return _buildEmbeddedContent(colors);
    }
    return ExpansionTile(
      shape: const Border(),
      collapsedShape: const Border(),
      iconColor: colors.textSecondary,
      collapsedIconColor: colors.textSecondary,
      title: Text(
        'Coaching style and memory',
        style: AppTextStyles.bodyLargeBold(color: colors.textPrimary),
      ),
      subtitle: Text(
        memoryStatusLabel(store, nightly),
        style: AppTextStyles.bodyMedium(color: colors.textSecondary),
      ),
      children: [
        _buildStyleTile(colors),
        _buildLocalMemorySwitch(colors),
        ..._buildCategoryTiles(colors),
        _buildStoredMemoriesSection(colors),
        _buildNightlySection(colors),
        _buildClearMemoryButton(colors),
        const SizedBox(height: AppSpacing.xs),
      ],
    );
  }
}
