import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:trailhead_mobile/features/stats/domain/stats_repository_personal_records.dart';
import '../async_value.dart';

class StatsRecordsCubit extends Cubit<AsyncValue<RecordGroup>> {
  StatsRecordsCubit(this.watch, {this.recompute})
    : super(const AsyncValue.loading()) {
    _subscription = watch().listen(
      (group) => emit(AsyncValue.data(group)),
      onError: (Object error, StackTrace trace) =>
          emit(AsyncValue.error(error, trace)),
    );
    unawaited(_initialize());
  }

  Future<void> _initialize() async {
    try {
      await recompute?.call(force: false);
    } catch (error, trace) {
      if (!isClosed) addError(error, trace);
    }
  }

  final Stream<RecordGroup> Function() watch;
  final Future<void> Function({required bool force})? recompute;

  Future<void> refresh() async {
    final before = state;
    try {
      await recompute?.call(force: true);
      final value = await watch().first;
      if (!isClosed && identical(state, before)) emit(AsyncValue.data(value));
    } catch (error, trace) {
      if (!isClosed && identical(state, before)) {
        emit(AsyncValue.error(error, trace));
      }
    }
  }

  late final StreamSubscription<RecordGroup> _subscription;
  @override
  Future<void> close() async {
    await _subscription.cancel();
    await super.close();
  }
}
