import 'dart:typed_data';

/// Contract for exporting and sharing rendered activity share cards.
abstract class ShareActivityRepository {
  Future<void> shareImage({
    required Uint8List pngBytes,
    required String activityType,
  });
}
