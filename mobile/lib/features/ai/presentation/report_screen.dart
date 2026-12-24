import 'package:flutter/material.dart';
import 'package:isar/isar.dart';
import '../../../core/di/dependency_injection.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_text_styles.dart';
import '../../run_tracking/data/models/run_isar.dart';
import '../domain/activity_evidence.dart';
import '../domain/training_plan.dart';
import '../domain/training_insights.dart';
import '../domain/pace_forecast.dart';

class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key, this.source});
  final Future<List<RunIsar>> Function()? source;
  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  bool monthly = false;
  String type = 'Run';
  final now = DateTime.now();
  Future<List<RunIsar>> read() =>
      widget.source?.call() ??
      getIt<Isar>().runIsars
          .where()
          .startTimeBetween(day(now, -181), now)
          .filter()
          .statusEqualTo('completed')
          .findAll();
  late Future<List<RunIsar>> data = read();
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        title: Text(
          'REPORTS',
          style: AppTextStyles.retroLabelLarge(color: colors.textPrimary),
        ),
      ),
      body: SafeArea(
        child: FutureBuilder<List<RunIsar>>(
          future: data,
          builder: (context, result) {
            if (result.hasError) {
              return Center(
                child: TextButton(
                  onPressed: () => setState(() => data = read()),
                  child: const Text('Could not load reports · Retry'),
                ),
              );
            }
            if (!result.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final report = TrainingReport(
                  result.data!,
                  now,
                  type,
                  monthly: monthly,
                ),
                stats = report.current;
            final forecast = PaceForecast.forecast(
              usableActivities(result.data!, day(now, -181), now, type),
            );
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Wrap(
                  spacing: 8,
                  children: [
                    for (final m in [false, true])
                      ChoiceChip(
                        label: Text(m ? 'Last month' : 'Last week'),
                        selected: m == monthly,
                        onSelected: (_) => setState(() => monthly = m),
                      ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final t in ['Run', 'Walk'])
                      ChoiceChip(
                        label: Text(t),
                        selected: t == type,
                        onSelected: (_) => setState(() => type = t),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  '${dayKey(report.from)} – ${dayKey(day(report.until, -1))}',
                  style: AppTextStyles.labelCaps(color: colors.accent),
                ),
                Card(
                  color: colors.surface,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(report.observation),
                        if(report.workload case final text?) Text(text),
                        if (stats.rows.isNotEmpty) ...[
                          const Divider(),
                          Text(
                            '${stats.activeDays} active ${stats.activeDays == 1 ? "day" : "days"} · ${stats.rows.length} ${stats.rows.length == 1 ? "session" : "sessions"}',
                          ),
                          Text(
                            '${stats.distance} · ${ActivityEvidence.clock(stats.seconds)} · ${stats.pace}',
                          ),
                          if (report.previous.rows.isNotEmpty)
                            Text(
                              'Previous ${monthly ? "month" : "week"} · ${report.previous.activeDays} active days · ${report.previous.distance} · ${report.previous.pace}',
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (stats.rows.isNotEmpty)
                  ExpansionTile(
                    key: ValueKey('$monthly$type'),
                    title: const Text('How this was calculated'),
                    subtitle: stats.rows.length > 30
                        ? const Text(
                            'Showing the latest 30 sessions. Totals include all qualifying sessions.',
                          )
                        : null,
                    children: [
                      const ListTile(
                        subtitle: Text(
                          'Completed sessions of at least 20 m with recorded time. Pace uses total time divided by total distance.',
                        ),
                      ),
                      for (final r in stats.rows.take(30))
                        ListTile(
                          title: Text(dayKey(r.startTime!.toLocal())),
                          subtitle: Text(
                            '${r.distanceM!.round()} m · ${ActivityEvidence.clock(r.durationS!)}',
                          ),
                        ),
                    ],
                  ),
                const SizedBox(height: 20),
                Text(
                  'CURRENT PACE OUTLOOK',
                  style: AppTextStyles.labelCaps(color: colors.accent),
                ),
                Text(forecast),
                const Text(
                  'Uses recent comparable sessions, independent of the report period.',
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
