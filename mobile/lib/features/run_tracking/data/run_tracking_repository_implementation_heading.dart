import '../domain/run_tracking_entity_heading.dart';
import '../domain/run_tracking_repository_heading.dart';
import 'run_tracking_service_heading.dart';

/// Repository implementation delegating live heading fusion to [RunHeadingService].
class RunHeadingRepositoryImpl implements RunHeadingRepository {
  RunHeadingRepositoryImpl(this._service);

  final RunHeadingService _service;

  @override
  Stream<HeadingData> watchHeading() => _service.watchHeading();
}
