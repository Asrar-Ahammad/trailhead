enum AiMode { local, cloud, disabled }

class AiConfig {
  final AiMode mode;
  final String assistant;

  final String provider;
  final String model;
  final String apiKey;

  const AiConfig({
    this.mode = AiMode.local,
    this.assistant = 'Coach',
    required this.provider,
    required this.model,
    required this.apiKey,
  });

  bool get canChat=>mode==AiMode.local||isConfigured;
  bool get isConfigured => mode == AiMode.cloud && apiKey.trim().isNotEmpty;
}
