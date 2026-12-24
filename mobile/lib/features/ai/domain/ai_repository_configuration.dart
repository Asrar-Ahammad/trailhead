import 'ai_config.dart';

abstract interface class ProviderCredentials {
  Future<void> removeKeys(AiMode mode);
  String keyFor(String provider);
  Future<void> initialize();
}

abstract interface class AiConfigurationRepository {
  AiConfig load();
  Future<void> save(AiConfig config);
}
