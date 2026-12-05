import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/profile_repository_photo.dart';
import 'profile_service_photo.dart';

class ProfilePhotoRepositoryImpl implements ProfilePhotoRepository {
  ProfilePhotoRepositoryImpl(this._preferences, this._service);

  static const preferenceKey = 'user_profile_photo_path';

  final SharedPreferences _preferences;
  final ProfilePhotoService _service;
  Future<void> _pending = Future.value();

  Future<T> _serialized<T>(Future<T> Function() action) {
    final next = _pending.then((_) => action());
    _pending = next.then((_) {}, onError: (_) {});
    return next;
  }

  @override
  String? readPhotoPath() {
    final path = _preferences.getString(preferenceKey);
    if (path == null || path.isEmpty) return null;
    if (!File(path).existsSync()) return null;
    return path;
  }

  @override
  Future<String> savePhoto(String sourcePath) => _serialized(() async {
    final previous = _preferences.getString(preferenceKey);
    final savedPath = await _service.persistPhoto(sourcePath);
    await _preferences.setString(preferenceKey, savedPath);
    if (previous != null && previous != savedPath) {
      await _service.deleteIfOwned(previous);
    }
    return savedPath;
  });

  @override
  Future<void> clearPhoto() => _serialized(() async {
    final previous = _preferences.getString(preferenceKey);
    await _preferences.remove(preferenceKey);
    await _service.deleteIfOwned(previous);
  });
}
