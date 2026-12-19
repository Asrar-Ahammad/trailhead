import 'package:flutter/material.dart' show DateTimeRange;
import 'package:trailhead_mobile/features/run_tracking/application/run_format_utils.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_isar.dart';

enum ActivityTypeFilter {
  all('All'),
  run('Run'),
  walk('Walk');

  const ActivityTypeFilter(this.label);
  final String label;
}

enum ActivitySortOption {
  newest('Newest'),
  oldest('Oldest'),
  longestDistance('Longest'),
  shortestDistance('Shortest'),
  fastestPace('Fastest Pace'),
  longestDuration('Duration');

  const ActivitySortOption(this.label);
  final String label;

  bool get isChronological => this == newest || this == oldest;
}

class ActivityQuery {
  const ActivityQuery({
    this.searchText = '',
    this.typeFilter = ActivityTypeFilter.all,
    this.sortOption = ActivitySortOption.newest,
    this.dateRange,
  });

  final String searchText;
  final ActivityTypeFilter typeFilter;
  final ActivitySortOption sortOption;
  final DateTimeRange? dateRange;

  bool get hasNonDefaultOptions =>
      typeFilter != ActivityTypeFilter.all ||
      sortOption != ActivitySortOption.newest ||
      dateRange != null;

  bool get hasActiveFilters =>
      searchText.trim().isNotEmpty || hasNonDefaultOptions;

  ActivityQuery copyWith({
    String? searchText,
    ActivityTypeFilter? typeFilter,
    ActivitySortOption? sortOption,
    DateTimeRange? dateRange,
    bool clearDateRange = false,
  }) => ActivityQuery(
    searchText: searchText ?? this.searchText,
    typeFilter: typeFilter ?? this.typeFilter,
    sortOption: sortOption ?? this.sortOption,
    dateRange: clearDateRange ? null : (dateRange ?? this.dateRange),
  );
}

List<RunIsar> filterAndSortActivities(List<RunIsar> runs, ActivityQuery query) {
  final needle = query.searchText.trim().toLowerCase();

  final dateRange = query.dateRange;
  final startDay = dateRange != null
      ? DateTime(dateRange.start.year, dateRange.start.month, dateRange.start.day)
      : null;
  final endDay = dateRange != null
      ? DateTime(dateRange.end.year, dateRange.end.month, dateRange.end.day)
      : null;

  final filtered = runs.where((run) {
    final activityType = (run.activityType ?? 'run').toLowerCase();
    if (query.typeFilter == ActivityTypeFilter.run && activityType != 'run') {
      return false;
    }
    if (query.typeFilter == ActivityTypeFilter.walk && activityType != 'walk') {
      return false;
    }
    if (startDay != null && endDay != null) {
      final startTime = run.startTime?.toLocal();
      if (startTime == null) return false;
      final runDay = DateTime(startTime.year, startTime.month, startTime.day);
      if (runDay.isBefore(startDay) || runDay.isAfter(endDay)) return false;
    }
    if (needle.isNotEmpty) {
      final displayTitle = RunFormatUtils.getRunTitle(
        run.title,
        run.startTime,
        activityType: run.activityType ?? 'run',
        distanceM: run.distanceM,
        subjectiveEffort: run.subjectiveEffort,
        conditions: run.conditions,
      ).toLowerCase();
      final rawTitle = (run.title ?? '').toLowerCase();
      final conditions = (run.conditions ?? '').toLowerCase();
      final matches =
          displayTitle.contains(needle) ||
          rawTitle.contains(needle) ||
          activityType.contains(needle) ||
          conditions.contains(needle);
      if (!matches) return false;
    }
    return true;
  }).toList();

  filtered.sort((a, b) {
    switch (query.sortOption) {
      case ActivitySortOption.newest:
        return _compareStartTime(b.startTime, a.startTime);
      case ActivitySortOption.oldest:
        return _compareStartTime(a.startTime, b.startTime);
      case ActivitySortOption.longestDistance:
        return (b.distanceM ?? 0).compareTo(a.distanceM ?? 0);
      case ActivitySortOption.shortestDistance:
        return (a.distanceM ?? 0).compareTo(b.distanceM ?? 0);
      case ActivitySortOption.fastestPace:
        final aPace = _validPace(a.avgPaceSPerKm);
        final bPace = _validPace(b.avgPaceSPerKm);
        if (aPace == null && bPace == null) return 0;
        if (aPace == null) return 1;
        if (bPace == null) return -1;
        return aPace.compareTo(bPace);
      case ActivitySortOption.longestDuration:
        return (b.durationS ?? 0).compareTo(a.durationS ?? 0);
    }
  });

  return filtered;
}

int _compareStartTime(DateTime? first, DateTime? second) {
  if (first == null && second == null) return 0;
  if (first == null) return 1;
  if (second == null) return -1;
  return first.compareTo(second);
}

double? _validPace(double? pace) =>
    pace != null && pace.isFinite && pace > 0 ? pace : null;
