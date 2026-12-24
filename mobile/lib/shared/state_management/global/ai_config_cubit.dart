import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../features/ai/domain/ai_config.dart';
import '../../../features/ai/domain/ai_repository_configuration.dart';
import '../../../features/ai/domain/ai_use_case_select_provider.dart';

class AiConfigCubit extends Cubit<AiConfig> {
  AiConfigCubit(this._repository) : super(_repository.load());

  final AiConfigurationRepository _repository;
  Future<void> _pendingSave = Future<void>.value();
  bool _lastSaveFailed = false;

  Future<bool>? _removing;
  Future<bool> removeKeys() =>
      _removing ??= _erase().whenComplete(() => _removing = null);
  Future<bool> _erase() async {
    if (_repository is! ProviderCredentials) return false;
    final mode = state.mode == AiMode.disabled ? AiMode.disabled : AiMode.local;
    emit(
      AiConfig(
        mode: mode,
        assistant: state.assistant,
        provider: state.provider,
        model: state.model,
        apiKey: '',
      ),
    );
    try {
      await _pendingSave;
      await (_repository as ProviderCredentials).removeKeys(mode);
      return true;
    } catch (_) {
      return false;
    }
  }

  void reloadPreference() {
    if (!isClosed && _removing == null) emit(_repository.load());
  }

  Future<void> updateConfig({
    String? provider,
    String? model,
    String? apiKey,
    AiMode? mode,
    String? assistant,
  }) {
    if (_removing != null) return _removing!.then<void>((_) {});
    final next = AiConfig(
      mode: mode ?? state.mode,
      assistant: assistant ?? state.assistant,
      provider: provider ?? state.provider,
      model:
          model ??
          (provider == null
              ? state.model
              : AiProviderOptions.forProvider(provider).defaultModel),
      apiKey:
          apiKey ??
          (provider != null &&
                  provider != state.provider &&
                  _repository is ProviderCredentials
              ? (_repository as ProviderCredentials).keyFor(provider)
              : state.apiKey),
    );
    final unchanged =
        next.mode == state.mode &&
        next.assistant == state.assistant &&
        next.provider == state.provider &&
        next.model == state.model &&
        next.apiKey == state.apiKey;
    if (unchanged && !_lastSaveFailed) return _pendingSave;
    if (!unchanged) emit(next);
    _pendingSave = _pendingSave
        .then((_) async {
          await _repository.save(next);
          _lastSaveFailed = false;
        })
        .onError<Object>((error, trace) {
          _lastSaveFailed = true;
          if (!isClosed) addError(error, trace);
        });
    return _pendingSave;
  }
}
