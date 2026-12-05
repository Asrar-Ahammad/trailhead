import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class ProfilePhotoService {
  Future<String> persistPhoto(String sourcePath) async {
    final source = File(sourcePath);
    if (!await source.exists()) {
      throw const FileSystemException('Selected image file was not found.');
    }

    final docsDir = await getApplicationDocumentsDirectory();
    final photosDir = Directory(p.join(docsDir.path, 'profile_photos'));
    if (!await photosDir.exists()) {
      await photosDir.create(recursive: true);
    }

    final ext = p.extension(sourcePath).isNotEmpty
        ? p.extension(sourcePath)
        : '.jpg';
    final fileName = 'avatar_${DateTime.now().microsecondsSinceEpoch}$ext';
    final destination = File(p.join(photosDir.path, fileName));
    await source.copy(destination.path);
    return destination.path;
  }

  Future<void> deleteIfOwned(String? path) async {
    if (path == null || path.isEmpty) return;
    try {
      final docsDir = await getApplicationDocumentsDirectory();
      final photosDir = Directory(p.join(docsDir.path, 'profile_photos'));
      if (!await photosDir.exists()) return;
      final photosDirPath = p.canonicalize(
        await photosDir.resolveSymbolicLinks(),
      );
      final file = File(path);
      if (!await file.exists()) return;
      final resolvedTarget = await file.resolveSymbolicLinks();
      if (!p.isWithin(photosDirPath, p.canonicalize(resolvedTarget))) return;
      await file.delete();
    } catch (_) {}
  }
}
