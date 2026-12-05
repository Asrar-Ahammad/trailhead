abstract interface class ProfilePhotoRepository {
  String? readPhotoPath();
  Future<String> savePhoto(String sourcePath);
  Future<void> clearPhoto();
}
