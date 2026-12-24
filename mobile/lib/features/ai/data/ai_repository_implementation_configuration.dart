import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/ai_config.dart';
import '../domain/ai_repository_configuration.dart';
import '../domain/ai_use_case_select_provider.dart';

class AiConfigurationRepositoryImplementation
    implements AiConfigurationRepository, ProviderCredentials {
  AiConfigurationRepositoryImplementation(
    this._preferences, {
    FlutterSecureStorage? storage,
  }) : _vault = storage ?? const FlutterSecureStorage();
  final FlutterSecureStorage _vault;
  final _keys = <String, String>{};
  bool _ready = false;
  @override
  String keyFor(String provider) => _keys[provider] ?? '';
  String _slot(String provider) => "trailhead.ai.key.$provider";
  Future<void>? _initializing;
  @override
  Future<void> initialize() =>
      _initializing ??= _loadVault().whenComplete(() => _initializing = null);
  Future<void> _loadVault() async {
    if (_ready) return;
    for (final option in AiProviderOptions.all) {
      _keys[option.id] = await _vault.read(key: _slot(option.id)) ?? '';
    }
    final legacy = _preferences.getString(_apiKey);
    final provider = AiProviderOptions.forProvider(
      _preferences.getString(_providerKey) ?? '',
    ).id;
    if (legacy != null) {
      if (legacy.isNotEmpty && keyFor(provider).isEmpty) {
        await _vault.write(key: _slot(provider), value: legacy);
        if (await _vault.read(key: _slot(provider)) != legacy) {
          throw StateError('Credential migration failed');
        }
        _keys[provider] = legacy;
      }
      if (legacy.isEmpty || keyFor(provider) == legacy) {
        await _preferences.remove(_apiKey);
      }
    }
    _ready = true;
  }

  @override
  Future<void> removeKeys(AiMode mode) async {
    try {
      await _initializing;
    } catch (_) {
      // Erasure still needs to run if migration failed.
    }
    _keys.clear();
    final saved = await _preferences.setString(
      'ai_processing',
      mode == AiMode.disabled ? 'disabled' : 'local',
    );
    final legacy = await _preferences.remove(_apiKey);
    final sharing = await _preferences.remove('ai_share_profile');
    var failed = false;
    for (final provider in AiProviderOptions.all) {
      try {
        final key = _slot(provider.id);
        await _vault.delete(key: key);
        if (await _vault.read(key: key) != null) failed = true;
      } catch (_) {
        failed = true;
      }
    }
    if (!saved || !legacy || !sharing || failed) {
      throw StateError('Could not confirm credential removal');
    }
  }

  final SharedPreferences _preferences;
  static const _providerKey = 'ai_provider';
  static const _modelKey = 'ai_model';
  static const _apiKey = 'ai_api_key';

  @override
  AiConfig load() {
    final options = AiProviderOptions.forProvider(
      _preferences.getString(_providerKey) ?? '',
    );
    return AiConfig(
      provider: options.id,
      model: _preferences.getString(_modelKey) ?? options.defaultModel,
      apiKey: keyFor(options.id),
      assistant: _preferences.getString('ai_assistant') ?? 'Coach',
      mode: AiMode.values.firstWhere(
        (m) => m.name == _preferences.getString('ai_processing'),
        orElse: () => AiMode.local,
      ),
    );
  }

  @override
  Future<void> save(AiConfig config) async {
    if (config.mode != AiMode.cloud) await _preferences.remove('ai_processing');
    if (config.apiKey != keyFor(config.provider)) {
      if (!_ready) await initialize();
      if (config.apiKey.isEmpty) {
        await _vault.delete(key: _slot(config.provider));
      } else {
        await _vault.write(key: _slot(config.provider), value: config.apiKey);
      }
      _keys[config.provider] = config.apiKey;
    }
    final saved = await Future.wait([
      _preferences.setString(_providerKey, config.provider),
      _preferences.setString(_modelKey, config.model),
      _preferences.setString('ai_processing', config.mode.name),
      _preferences.setString('ai_assistant', config.assistant),
    ]);
    if (saved.contains(false)) {
      throw StateError('Could not save AI configuration.');
    }
  }
}
