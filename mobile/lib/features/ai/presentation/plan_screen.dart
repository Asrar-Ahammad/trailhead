import '../data/training_journal.dart';
import '../domain/training_insights.dart';
import 'package:isar/isar.dart';
import '../../../core/di/dependency_injection.dart';
import '../../run_tracking/data/models/run_isar.dart';
import '../domain/activity_evidence.dart';
import 'package:flutter/material.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_text_styles.dart';
import '../data/plan_store.dart';
import '../domain/training_plan.dart';

class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key});
  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  static const store = PlanStore();
  List<TrainingPlan> history = [];
  bool busy = true, failed = false;
  String goal = TrainingPlan.goals.first, activity = 'Walk', experience = 'New';
  final days = <int>{},
      distance = TextEditingController(),
      duration = TextEditingController();
  DateTime target = day(DateTime.now(), 28);
  @override
  void dispose() {
    distance.dispose();
    duration.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<PlanReview>? review;
  TrainingPlan? reviewed;
  Widget coaching(TrainingPlan p) {
    if (!getIt.isRegistered<Isar>() ||
        p.paused ||
        p.target.isBefore(day(DateTime.now()))) {
      return const SizedBox.shrink();
    }
    if (reviewed != p) {
      reviewed = p;
      review = recent.then(
        (rows) => PlanReview.build(
          p,
          rows,
          DateTime.now(),
          const TrainingJournal().read,
        ),
      );
    }
    return FutureBuilder<PlanReview>(
      future: review,
      builder: (context, result) {
        if (result.hasError) {
          return const Text('Review unavailable. Your schedule is unchanged.');
        }
        if (result.connectionState != ConnectionState.done || !result.hasData) {
          return const SizedBox.shrink();
        }
        final value = result.data!;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (value.reason != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(value.reason!),
              ),
            if (value.suggestedRest(p, DateTime.now()) case final date?)
              TextButton(
                onPressed: () =>
                    update(() => value.acceptRest(p, DateTime.now(), date)),
                child: Text('Make $date a rest day · remove one session'),
              ),
            if (value.matches.isNotEmpty)
              ExpansionTile(
                title: Text(
                  'Review matching activities (${value.matches.length})',
                ),
                children: [
                  Text(
                    'Recorded on the scheduled date for at least ${p.minutes} minutes. Confirm to mark complete.',
                  ),
                  for (final key in value.matches)
                    TextButton(
                      onPressed: () =>
                          update(() => p.change(key, DateTime.now())),
                      child: Text('Confirm $key'),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }

  late final recent = readRecent();
  Future<List<RunIsar>> readRecent() async {
    final today = day(DateTime.now());
    return getIt<Isar>().runIsars
        .where()
        .startTimeBetween(day(today, -28), DateTime.now())
        .filter()
        .statusEqualTo('completed')
        .findAll();
  }

  Widget baseline() => FutureBuilder<List<RunIsar>>(
    future: recent,
    builder: (context, result) {
      if (!result.hasData) {
        return const SizedBox.shrink();
      }
      final seen = <String>{};
      final times = <int>[];
      for (final r in result.data!) {
        if (!r.startTime!.isBefore(day(DateTime.now()))) continue;
        if (!ActivityEvidence.valid(r) ||
            (activity != 'Run / walk' &&
                (r.activityType == 'walk') != (activity == 'Walk'))) {
          continue;
        }
        final id = r.clientRunId;
        if (id != null && id.isNotEmpty && !seen.add(id)) {
          continue;
        }
        times.add(r.durationS!);
      }
      if (times.isEmpty) {
        return const Text('No matching sessions in the previous 28 days.');
      }
      times.sort();
      final median =
          (times[(times.length - 1) ~/ 2] + times[times.length ~/ 2]) / 120;
      return Text(
        'Previous 28 days · ${times.length} sessions · ${(times.length / 4).toStringAsFixed(1)} per week · median ${median.toStringAsFixed(1)} min',
      );
    },
  );
  Future<void> editMinutes(TrainingPlan p) async {
    var value = p.minutes.toString();
    final result = await showDialog<int>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Remaining sessions'),
        content: TextFormField(
          initialValue: value,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Minutes per session'),
          onChanged: (v) => value = v,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, int.tryParse(value) ?? 0),
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    if (result != null && result != p.minutes && mounted) {
      update(() => p.revise(minutes: result));
    }
  }

  Future<void> load() async {
    try {
      history = await store.read();
      failed = false;
    } catch (_) {
      failed = true;
    }
    if (mounted) setState(() => busy = false);
  }

  void message(String s) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
  Future<void> save(List<TrainingPlan> Function() next) async {
    if (busy || !mounted) return;
    setState(() => busy = true);
    try {
      final revisions = next().take(8).toList();
      await store.write(revisions);
      history = revisions;
    } on ArgumentError catch (e) {
      if (mounted) message(e.message.toString());
    } catch (_) {
      if (mounted) message('Could not save this change.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void update(TrainingPlan Function() f) => save(() => [f(), ...history]);
  Future<void> cancel() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete plan and all revisions?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) await save(() => []);
  }

  Widget choices(
    List<String> items,
    String selected,
    ValueChanged<String> change,
  ) => Wrap(
    spacing: 6,
    children: [
      for (final item in items)
        ChoiceChip(
          label: Text(item),
          selected: selected == item,
          onSelected: (_) => setState(() => change(item)),
        ),
    ],
  );
  Widget create(DateTime today) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      const Text('Goal'),
      choices(TrainingPlan.goals, goal, (v) => goal = v),
      if (goal == 'Custom distance')
        TextField(
          controller: distance,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Distance in km'),
        ),
      const Text('Activity'),
      choices(['Walk', 'Run', 'Run / walk'], activity, (v) => activity = v),
      baseline(),
      const Text('Experience'),
      choices(
        ['New', 'Regular', 'Experienced'],
        experience,
        (v) => experience = v,
      ),
      TextField(
        controller: duration,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(labelText: 'Minutes per session'),
      ),
      const SizedBox(height: 20),
      const Text('Training days · Other days are rest days'),
      Wrap(
        spacing: 6,
        children: [
          for (int i = 1; i <= 7; i++)
            FilterChip(
              label: Text(
                ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][i - 1],
              ),
              selected: days.contains(i),
              onSelected: (v) => setState(() {
                if (v) {
                  days.add(i);
                } else {
                  days.remove(i);
                }
              }),
            ),
        ],
      ),
      ListTile(
        title: const Text('Target date'),
        subtitle: Text(dayKey(target)),
        trailing: const Icon(Icons.calendar_today),
        onTap: () async {
          final date = await showDatePicker(
            context: context,
            initialDate: target,
            firstDate: today,
            lastDate: day(today, 366),
          );
          if (date != null && mounted) setState(() => target = date);
        },
      ),
      const Text(
        'You set the duration. Missed days stay on the calendar until you move them.',
      ),
      FilledButton(
        onPressed: () => update(() {
          final km = double.tryParse(distance.text);
          if (goal == 'Custom distance' &&
              (km == null || !km.isFinite || km <= 0)) {
            throw ArgumentError('Enter a positive distance');
          }
          if (days.isEmpty) throw ArgumentError('Choose a training day');
          return TrainingPlan.create(
            goal: goal == 'Custom distance' ? '$km km' : goal,
            activity: activity,
            experience: experience,
            minutes: int.tryParse(duration.text) ?? 0,
            start: today,
            target: target,
            weekdays: days,
          );
        }),
        child: const Text('Create schedule'),
      ),
    ],
  );
  Widget calendar(TrainingPlan p, DateTime today) {
    final keys = p.sessions.keys.toList()..sort();
    final done = p.sessions.values.where((v) => v).length;
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: keys.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${p.goal} · ${p.activity} · ${p.experience}'),
              Text(
                '$done of ${keys.length} complete · Target ${dayKey(p.target)}',
              ),
              LinearProgressIndicator(value: done / keys.length),
              const Text('Unlisted dates are rest days.'),
              if (done < keys.length) coaching(p),
              Wrap(
                children: [
                  TextButton(
                    onPressed: () => update(() => p.revise(paused: !p.paused)),
                    child: Text(p.paused ? 'Resume' : 'Pause'),
                  ),
                  if (done < keys.length)
                    TextButton(
                      onPressed: () => editMinutes(p),
                      child: const Text('Edit minutes'),
                    ),
                  if (history.length > 1)
                    TextButton(
                      onPressed: () => save(() => history.sublist(1)),
                      child: Text('Undo (${history.length - 1})'),
                    ),
                  TextButton(
                    onPressed: cancel,
                    child: const Text('Delete plan'),
                  ),
                ],
              ),
            ],
          );
        }
        final key = keys[i - 1],
            date = DateTime.parse(key),
            complete = p.sessions[key]!;
        return ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Checkbox(
            value: complete,
            onChanged: p.paused || date.isAfter(today)
                ? null
                : (_) => update(() => p.change(key, today)),
          ),
          title: Text(key),
          subtitle: Text(
            complete
                ? 'Completed'
                : '${p.minutes} min · ${p.paused
                      ? "Paused"
                      : date.isBefore(today)
                      ? "Missed"
                      : "Scheduled"}',
          ),
          trailing: complete || p.paused || p.target.isBefore(today)
              ? null
              : IconButton(
                  tooltip: 'Move session',
                  icon: const Icon(Icons.edit_calendar),
                  onPressed: () async {
                    final moved = await showDatePicker(
                      context: context,
                      firstDate: today,
                      lastDate: p.target,
                    );
                    if (mounted && moved != null) {
                      update(() => p.change(key, today, moveTo: moved));
                    }
                  },
                ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final today = day(DateTime.now());
    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        title: Text(
          'TRAINING',
          style: AppTextStyles.retroLabelLarge(color: colors.textPrimary),
        ),
      ),
      body: SafeArea(
        child: AbsorbPointer(
          absorbing: busy,
          child: failed
              ? Center(
                  child: TextButton(
                    onPressed: load,
                    child: const Text('Could not load · Retry'),
                  ),
                )
              : busy && history.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : history.isEmpty
              ? create(today)
              : calendar(history.first, today),
        ),
      ),
    );
  }
}
