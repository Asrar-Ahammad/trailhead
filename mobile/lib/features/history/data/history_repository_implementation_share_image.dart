import 'dart:typed_data';

import '../domain/history_repository_share_image.dart';
import 'history_service_share_image.dart';

class ShareActivityRepositoryImpl implements ShareActivityRepository {
  ShareActivityRepositoryImpl(this._service);

  final ShareActivityService _service;

  @override
  Future<void> shareImage({
    required Uint8List pngBytes,
    required String activityType,
  }) => _service.shareImage(pngBytes: pngBytes, activityType: activityType);
}
