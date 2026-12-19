import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:latlong2/latlong.dart';
import '../../run_tracking/data/models/run_isar.dart';
import '../domain/heatmap_entity_route.dart';
import '../domain/heatmap_repository_routes.dart';
import '../domain/heatmap_use_case_build_heatmap.dart';

typedef CreateHeatmapBloc = HeatmapBloc Function();

typedef HeatmapState = ({
  bool loading,
  List<HeatmapRoute> allRoutes,
  HeatmapFilter filter,
  HeatmapData data,
  HeatmapRouteMatch? selectedRoute,
  LatLng? selectedPoint,
  String? error,
});

sealed class HeatmapEvent {
  const HeatmapEvent();
}

final class LoadHeatmap extends HeatmapEvent {
  const LoadHeatmap();
}

final class ChangeHeatmapRange extends HeatmapEvent {
  const ChangeHeatmapRange(this.range);
  final HeatmapTimeRange range;
}

final class ChangeHeatmapActivityType extends HeatmapEvent {
  const ChangeHeatmapActivityType(this.activityType);
  final HeatmapActivityType activityType;
}

final class SelectRouteAtPoint extends HeatmapEvent {
  const SelectRouteAtPoint(this.point, {this.toleranceMeters = 35.0});
  final LatLng point;
  final double toleranceMeters;
}

final class ClearSelectedRoute extends HeatmapEvent {
  const ClearSelectedRoute();
}

class HeatmapBloc extends Bloc<HeatmapEvent, HeatmapState> {
  HeatmapBloc(this._repository)
    : super((
        loading: true,
        allRoutes: const [],
        filter: const HeatmapFilter(),
        data: HeatmapData.empty,
        selectedRoute: null,
        selectedPoint: null,
        error: null,
      )) {
    on<LoadHeatmap>(_onLoad);
    on<ChangeHeatmapRange>(_onChangeRange);
    on<ChangeHeatmapActivityType>(_onChangeType);
    on<SelectRouteAtPoint>(_onSelectRoute);
    on<ClearSelectedRoute>(_onClearSelected);
  }

  final HeatmapRepository _repository;

  Future<List<RunIsar>> loadRunsForRoute(List<String> clientRunIds) =>
      _repository.loadRunsByIds(clientRunIds);

  Future<void> _onLoad(LoadHeatmap event, Emitter<HeatmapState> emit) async {
    emit((
      loading: true,
      allRoutes: state.allRoutes,
      filter: state.filter,
      data: state.data,
      selectedRoute: null,
      selectedPoint: null,
      error: null,
    ));
    try {
      final routes = await _repository.loadRoutes();
      emit((
        loading: false,
        allRoutes: routes,
        filter: state.filter,
        data: buildHeatmapData(routes, state.filter),
        selectedRoute: null,
        selectedPoint: null,
        error: null,
      ));
    } catch (_) {
      emit((
        loading: false,
        allRoutes: state.allRoutes,
        filter: state.filter,
        data: state.data,
        selectedRoute: null,
        selectedPoint: null,
        error: 'Could not load activity routes.',
      ));
    }
  }

  void _onChangeRange(ChangeHeatmapRange event, Emitter<HeatmapState> emit) {
    final nextFilter = state.filter.copyWith(range: event.range);
    emit((
      loading: false,
      allRoutes: state.allRoutes,
      filter: nextFilter,
      data: buildHeatmapData(state.allRoutes, nextFilter),
      selectedRoute: null,
      selectedPoint: null,
      error: null,
    ));
  }

  void _onChangeType(
    ChangeHeatmapActivityType event,
    Emitter<HeatmapState> emit,
  ) {
    final nextFilter = state.filter.copyWith(activityType: event.activityType);
    emit((
      loading: false,
      allRoutes: state.allRoutes,
      filter: nextFilter,
      data: buildHeatmapData(state.allRoutes, nextFilter),
      selectedRoute: null,
      selectedPoint: null,
      error: null,
    ));
  }

  void _onSelectRoute(
    SelectRouteAtPoint event,
    Emitter<HeatmapState> emit,
  ) {
    final match = findRoutesNearTap(
      event.point,
      state.allRoutes,
      state.filter,
      maxDistanceMeters: event.toleranceMeters,
    );
    emit((
      loading: state.loading,
      allRoutes: state.allRoutes,
      filter: state.filter,
      data: state.data,
      selectedRoute: match,
      selectedPoint: match != null ? event.point : null,
      error: null,
    ));
  }

  void _onClearSelected(
    ClearSelectedRoute event,
    Emitter<HeatmapState> emit,
  ) {
    if (state.selectedRoute == null && state.selectedPoint == null) return;
    emit((
      loading: state.loading,
      allRoutes: state.allRoutes,
      filter: state.filter,
      data: state.data,
      selectedRoute: null,
      selectedPoint: null,
      error: null,
    ));
  }
}
