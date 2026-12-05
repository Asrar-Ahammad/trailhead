import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../features/profile/domain/profile_repository_photo.dart';

class ProfilePhotoCubit extends Cubit<String?> {
  ProfilePhotoCubit(this._repository) : super(_repository.readPhotoPath());

  final ProfilePhotoRepository _repository;
  int _operationId = 0;

  Future<void> setPhoto(String sourcePath) async {
    final opId = ++_operationId;
    final savedPath = await _repository.savePhoto(sourcePath);
    if (!isClosed && opId == _operationId) emit(savedPath);
  }

  Future<void> removePhoto() async {
    final opId = ++_operationId;
    await _repository.clearPhoto();
    if (!isClosed && opId == _operationId) emit(null);
  }

  void reloadPreference() {
    _operationId++;
    if (!isClosed) emit(_repository.readPhotoPath());
  }
}
