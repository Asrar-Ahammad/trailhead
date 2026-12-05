import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../features/profile/domain/profile_repository_photo.dart';

class ProfilePhotoCubit extends Cubit<String?> {
  ProfilePhotoCubit(this._repository) : super(_repository.readPhotoPath());

  final ProfilePhotoRepository _repository;

  Future<void> setPhoto(String sourcePath) async {
    final savedPath = await _repository.savePhoto(sourcePath);
    if (!isClosed) emit(savedPath);
  }

  Future<void> removePhoto() async {
    await _repository.clearPhoto();
    if (!isClosed) emit(null);
  }

  void reloadPreference() {
    if (!isClosed) emit(_repository.readPhotoPath());
  }
}
