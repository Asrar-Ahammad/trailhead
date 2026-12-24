import 'package:flutter_bloc/flutter_bloc.dart';
import '../domain/ai_privacy.dart';

class PrivacyCubit extends Cubit<PrivacySnapshot?> {
  PrivacyCubit(this.repository) : super(null);
  final PrivacyRepository repository;
  int _request = 0;
  Future<void> refresh() async {
    final id = ++_request;
    emit(null);
    final result = await repository.inspect();
    if (!isClosed && id == _request) emit(result);
  }

  Future<String> export() async {
    try {
      return await repository.export() ? 'AI data saved.' : 'Export cancelled.';
    } catch (_) {
      return 'Could not save AI data.';
    }
  }
}
