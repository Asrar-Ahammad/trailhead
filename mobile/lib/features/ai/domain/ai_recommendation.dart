String recommendedTier(Map<String, dynamic> resources) {
  if (resources['arm64'] != true ||
      resources['hot'] != false ||
      resources['low'] != false ||
      resources['saving'] != false) {
    return 'Essential';
  }
  final total = resources['total'],
      free = resources['free'],
      available = resources['available'];
  if (total is! int || free is! int || available is! int) return 'Essential';
  if (total >= 6000000000 && free >= 1400000000 && available >= 1800000000) {
    return 'Balanced';
  }
  if (total >= 3000000000 && free >= 600000000 && available >= 1000000000) {
    return 'Lite';
  }
  return 'Essential';
}

/// Device capability snapshot used for explainable local model compatibility.
class DeviceProfile {
  final int? totalRamMb;
  final int? availableRamMb;
  final int? freeStorageMb;
  final bool? isArm64;
  final int? cpuCores;
  final bool isThermalThrottled;
  final bool isLowMemory;
  final bool isBatterySaver;
  final String platform;

  const DeviceProfile({
    this.totalRamMb,
    this.availableRamMb,
    this.freeStorageMb,
    this.isArm64,
    this.cpuCores,
    this.isThermalThrottled = false,
    this.isLowMemory = false,
    this.isBatterySaver = false,
    this.platform = 'unknown',
  });

  /// Builds a profile from the legacy byte-based resources map.
  factory DeviceProfile.fromResourcesMap(
    Map<String, dynamic> resources, {
    String platform = 'android',
    int? cpuCores,
  }) {
    return DeviceProfile(
      totalRamMb: _bytesToMb(resources['total']),
      availableRamMb: _bytesToMb(resources['available']),
      freeStorageMb: _bytesToMb(resources['free']),
      isArm64: resources['arm64'] is bool ? resources['arm64'] as bool : null,
      cpuCores: cpuCores,
      isThermalThrottled: resources['hot'] == true,
      isLowMemory: resources['low'] == true,
      isBatterySaver: resources['saving'] == true,
      platform: platform,
    );
  }

  static int? _bytesToMb(Object? bytes) =>
      bytes is int ? (bytes / (1024 * 1024)).floor() : null;
}

/// Structured compatibility outcome for a local model on a given device.
enum CompatibilityStatus {
  recommended,
  compatible,
  limitedPerformance,
  insufficientResources,
  unsupported,
  untested,
}

/// Explainable evaluation result produced by [evaluateDeviceCompatibility].
class CompatibilityResult {
  final CompatibilityStatus status;
  final String tier;
  final String reason;
  final bool estimated;

  const CompatibilityResult({
    required this.status,
    required this.tier,
    required this.reason,
    required this.estimated,
  });
}

/// Evaluates whether [profile] can safely run a local model with the given
/// memory and storage requirements.
CompatibilityResult evaluateDeviceCompatibility(
  DeviceProfile profile, {
  required int requiredRamMb,
  required int requiredStorageMb,
}) {
  if (profile.platform.toLowerCase() != 'android') {
    return const CompatibilityResult(
      status: CompatibilityStatus.untested,
      tier: 'Essential',
      reason: 'Local model compatibility is not verified on this platform.',
      estimated: true,
    );
  }

  if (profile.isArm64 == false) {
    return const CompatibilityResult(
      status: CompatibilityStatus.unsupported,
      tier: 'Essential',
      reason: 'On-device AI requires a 64-bit ARM processor.',
      estimated: false,
    );
  }

  final totalRam = profile.totalRamMb;
  final availableRam = profile.availableRamMb;
  final freeStorage = profile.freeStorageMb;
  if (profile.isArm64 == null ||
      totalRam == null ||
      availableRam == null ||
      freeStorage == null) {
    return const CompatibilityResult(
      status: CompatibilityStatus.untested,
      tier: 'Essential',
      reason: 'Device hardware metrics are incomplete.',
      estimated: true,
    );
  }

  if (totalRam < requiredRamMb) {
    return CompatibilityResult(
      status: CompatibilityStatus.insufficientResources,
      tier: 'Essential',
      reason:
          'Device memory ($totalRam MB) is below the required $requiredRamMb MB.',
      estimated: false,
    );
  }

  if (freeStorage < requiredStorageMb) {
    return CompatibilityResult(
      status: CompatibilityStatus.insufficientResources,
      tier: 'Essential',
      reason:
          'Free storage ($freeStorage MB) is below the required $requiredStorageMb MB.',
      estimated: false,
    );
  }

  if (profile.isThermalThrottled ||
      profile.isLowMemory ||
      profile.isBatterySaver ||
      availableRam < requiredRamMb) {
    return const CompatibilityResult(
      status: CompatibilityStatus.limitedPerformance,
      tier: 'Lite',
      reason:
          'Performance may be reduced due to memory, battery saver, or thermal limits.',
      estimated: false,
    );
  }

  final hasHeadroom =
      totalRam >= requiredRamMb + 2048 &&
      availableRam >= requiredRamMb + 600 &&
      freeStorage >= requiredStorageMb + 800 &&
      (profile.cpuCores == null || profile.cpuCores! >= 6);

  if (hasHeadroom) {
    return const CompatibilityResult(
      status: CompatibilityStatus.recommended,
      tier: 'Balanced',
      reason: 'Device meets memory, storage, and thermal headroom targets.',
      estimated: false,
    );
  }

  return const CompatibilityResult(
    status: CompatibilityStatus.compatible,
    tier: 'Lite',
    reason: 'Device meets minimum requirements for on-device AI.',
    estimated: false,
  );
}
