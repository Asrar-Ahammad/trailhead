import 'package:flutter/material.dart' show DateTimeRange;
import 'package:flutter_bloc/flutter_bloc.dart';
import '../domain/you_use_case_filter_activities.dart';

sealed class YouActivityFilterEvent {
  const YouActivityFilterEvent();
}

final class UpdateActivitySearch extends YouActivityFilterEvent {
  const UpdateActivitySearch(this.query);
  final String query;
}

final class UpdateActivityTypeFilter extends YouActivityFilterEvent {
  const UpdateActivityTypeFilter(this.filter);
  final ActivityTypeFilter filter;
}

final class UpdateActivitySortOption extends YouActivityFilterEvent {
  const UpdateActivitySortOption(this.option);
  final ActivitySortOption option;
}

final class UpdateActivityDateRange extends YouActivityFilterEvent {
  const UpdateActivityDateRange(this.range);
  final DateTimeRange? range;
}

final class ResetActivityFilters extends YouActivityFilterEvent {
  const ResetActivityFilters();
}

class YouActivityFilterBloc extends Bloc<YouActivityFilterEvent, ActivityQuery> {
  YouActivityFilterBloc() : super(const ActivityQuery()) {
    on<UpdateActivitySearch>(
      (event, emit) => emit(state.copyWith(searchText: event.query)),
    );
    on<UpdateActivityTypeFilter>(
      (event, emit) => emit(state.copyWith(typeFilter: event.filter)),
    );
    on<UpdateActivitySortOption>(
      (event, emit) => emit(state.copyWith(sortOption: event.option)),
    );
    on<UpdateActivityDateRange>(
      (event, emit) => emit(
        event.range == null
            ? state.copyWith(clearDateRange: true)
            : state.copyWith(dateRange: event.range),
      ),
    );
    on<ResetActivityFilters>(
      (event, emit) => emit(const ActivityQuery()),
    );
  }
}
