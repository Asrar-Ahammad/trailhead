import 'run_tracking_entity_heading.dart';

/// Contract for streaming smoothed user heading updates.
abstract class RunHeadingRepository {
  Stream<HeadingData> watchHeading();
}
