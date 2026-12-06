import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Persists rendered share-card PNG bytes to a temp file and invokes the OS share sheet.
class ShareActivityService {
  Future<void> shareImage({
    required Uint8List pngBytes,
    required String activityType,
  }) async {
    final tempDir = await getTemporaryDirectory();
    final file = File(
      '${tempDir.path}/trailhead_activity_${DateTime.now().millisecondsSinceEpoch}.png',
    );
    try {
      await file.writeAsBytes(pngBytes);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/png')],
          text: 'Finished my ${activityType.toUpperCase()} with Trailhead!',
        ),
      );
    } finally {
      try {
        if (await file.exists()) {
          await file.delete();
        }
      } catch (_) {}
    }
  }
}
