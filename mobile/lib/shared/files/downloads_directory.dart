import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

const MethodChannel _downloadsChannel = MethodChannel('trailhead/downloads');

Future<Directory> resolveDownloadsDirectory() async {
  if (Platform.isIOS) {
    // With UIFileSharingEnabled + LSSupportsOpeningDocumentsInPlace in Info.plist,
    // Documents/ is exposed directly in the iOS Files app under "On My iPhone > Trailhead".
    return getApplicationDocumentsDirectory();
  }
  if (!Platform.isAndroid) {
    return await getDownloadsDirectory() ??
        await getApplicationDocumentsDirectory();
  }

  final publicDownloads = Directory('/storage/emulated/0/Download');
  if (await publicDownloads.exists()) return publicDownloads;

  try {
    final directories = await getExternalStorageDirectories(
      type: StorageDirectory.downloads,
    );
    if (directories != null && directories.isNotEmpty) return directories.first;
  } catch (_) {
    // Some devices do not expose an app-specific Downloads directory.
  }
  return await getExternalStorageDirectory() ??
      await getApplicationDocumentsDirectory();
}

/// Saves a text file (such as `.gpx`) into user-visible device storage:
/// - Android 10+: public `Downloads/<subDir>/` via MediaStore
/// - Android <= 9: public `Downloads/<subDir>/` + MediaScanner
/// - iOS: `Files > On My iPhone > Trailhead > <subDir>/`
Future<File> saveTextFileToDownloads({
  required String fileName,
  required String content,
  String subDir = 'Trailhead_GPX',
  String mimeType = 'application/gpx+xml',
}) async {
  if (Platform.isAndroid) {
    final savedPath = await _downloadsChannel.invokeMethod<String>(
      'saveToDownloads',
      <String, dynamic>{
        'fileName': fileName,
        'content': content,
        'subDir': subDir,
        'mimeType': mimeType,
      },
    );
    if (savedPath != null && savedPath.isNotEmpty) {
      return File(savedPath);
    }
  }

  final downloadDir = await resolveDownloadsDirectory();
  final targetDir = Directory('${downloadDir.path}/$subDir');
  if (!await targetDir.exists()) {
    await targetDir.create(recursive: true);
  }
  final file = File('${targetDir.path}/$fileName');
  await file.writeAsString(content);
  return file;
}
