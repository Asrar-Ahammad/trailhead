import '../data/model_library.dart';
import 'ai_config.dart';

/// Unified AI processing mode presented across settings, routing, and diagnostics.
enum AiProcessingMode {
  off(
    'Off',
    'No AI summaries or coaching prompts are generated.',
  ),
  essential(
    'Essential',
    'Uses verified offline rules and activity math with zero model usage.',
  ),
  batterySaver(
    'Battery saver',
    'Runs the on-device model with minimal threads to preserve battery.',
  ),
  balanced(
    'Balanced',
    'Runs the on-device model with balanced speed and battery usage.',
  ),
  performance(
    'Performance',
    'Runs the on-device model with maximum threads for faster responses.',
  ),
  cloud(
    'Cloud',
    'Sends prompts to your configured cloud AI provider over the network.',
  );

  const AiProcessingMode(this.label, this.description);

  final String label;
  final String description;

  /// True when processing stays strictly on the device.
  bool get isLocal =>
      this == essential ||
      this == batterySaver ||
      this == balanced ||
      this == performance;

  /// True when processing uses a remote cloud provider.
  bool get isCloud => this == cloud;

  /// True when a language model (local or cloud) is invoked.
  bool get usesLlm =>
      this == batterySaver ||
      this == balanced ||
      this == performance ||
      this == cloud;

  /// True when network access is required for generation.
  bool get usesNetwork => this == cloud;

  /// Maps this unified mode back to the legacy [AiMode] enum.
  AiMode toAiMode() {
    switch (this) {
      case off:
        return AiMode.disabled;
      case cloud:
        return AiMode.cloud;
      case essential:
      case batterySaver:
      case balanced:
      case performance:
        return AiMode.local;
    }
  }

  /// Maps local LLM modes to their corresponding [LocalPower] profile.
  LocalPower? toLocalPower() {
    switch (this) {
      case batterySaver:
        return LocalPower.saver;
      case balanced:
        return LocalPower.balanced;
      case performance:
        return LocalPower.performance;
      case off:
      case essential:
      case cloud:
        return null;
    }
  }

  /// Converts a [LocalPower] profile into the unified processing mode.
  static AiProcessingMode fromLocalPower(LocalPower power) {
    switch (power) {
      case LocalPower.saver:
        return batterySaver;
      case LocalPower.balanced:
        return balanced;
      case LocalPower.performance:
        return performance;
    }
  }

  /// Converts a legacy [AiMode] (and optional [LocalPower]) safely.
  static AiProcessingMode fromAiMode(AiMode mode, {LocalPower? power}) {
    switch (mode) {
      case AiMode.disabled:
        return off;
      case AiMode.cloud:
        return cloud;
      case AiMode.local:
        return power == null ? essential : fromLocalPower(power);
    }
  }

  /// Parses a persisted mode name, returning [fallback] if unrecognized.
  static AiProcessingMode fromStorage(
    String? value, {
    AiProcessingMode fallback = essential,
  }) {
    if (value == null || value.isEmpty) return fallback;
    for (final mode in values) {
      if (mode.name == value) return mode;
    }
    return fallback;
  }
}
