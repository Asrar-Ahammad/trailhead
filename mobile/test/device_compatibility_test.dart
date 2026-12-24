import 'package:flutter_test/flutter_test.dart';
import 'package:trailhead_mobile/features/ai/domain/ai_recommendation.dart';

void main() {
  group('recommendedTier (backward compatibility)', () {
    test('preserves Essential, Lite, and Balanced thresholds', () {
      expect(
        recommendedTier({
          'arm64': true,
          'hot': false,
          'low': false,
          'saving': false,
          'total': 8000000000,
          'free': 2000000000,
          'available': 2500000000,
        }),
        'Balanced',
      );
      expect(
        recommendedTier({
          'arm64': true,
          'hot': false,
          'low': false,
          'saving': false,
          'total': 4000000000,
          'free': 900000000,
          'available': 1200000000,
        }),
        'Lite',
      );
      expect(recommendedTier({'arm64': false}), 'Essential');
    });
  });

  group('evaluateDeviceCompatibility', () {
    test('returns untested estimated result for non-Android platform', () {
      final result = evaluateDeviceCompatibility(
        const DeviceProfile(platform: 'ios', isArm64: true, totalRamMb: 8192),
        requiredRamMb: 2048,
        requiredStorageMb: 1024,
      );
      expect(result.status, CompatibilityStatus.untested);
      expect(result.tier, 'Essential');
      expect(result.estimated, true);
    });

    test('returns unsupported for non-arm64 Android device', () {
      final result = evaluateDeviceCompatibility(
        const DeviceProfile(
          platform: 'android',
          isArm64: false,
          totalRamMb: 8192,
          availableRamMb: 4096,
          freeStorageMb: 4096,
        ),
        requiredRamMb: 2048,
        requiredStorageMb: 1024,
      );
      expect(result.status, CompatibilityStatus.unsupported);
      expect(result.estimated, false);
    });

    test('returns untested when required metrics are missing', () {
      final result = evaluateDeviceCompatibility(
        const DeviceProfile(platform: 'android', isArm64: true),
        requiredRamMb: 2048,
        requiredStorageMb: 1024,
      );
      expect(result.status, CompatibilityStatus.untested);
      expect(result.estimated, true);
    });

    test('returns insufficientResources when RAM or storage is below minimum', () {
      final lowRam = evaluateDeviceCompatibility(
        const DeviceProfile(
          platform: 'android',
          isArm64: true,
          totalRamMb: 1500,
          availableRamMb: 1000,
          freeStorageMb: 3000,
        ),
        requiredRamMb: 2048,
        requiredStorageMb: 1024,
      );
      expect(lowRam.status, CompatibilityStatus.insufficientResources);

      final lowStorage = evaluateDeviceCompatibility(
        const DeviceProfile(
          platform: 'android',
          isArm64: true,
          totalRamMb: 6144,
          availableRamMb: 3000,
          freeStorageMb: 500,
        ),
        requiredRamMb: 2048,
        requiredStorageMb: 1024,
      );
      expect(lowStorage.status, CompatibilityStatus.insufficientResources);
    });

    test('returns limitedPerformance under thermal, memory, or battery limits', () {
      final result = evaluateDeviceCompatibility(
        const DeviceProfile(
          platform: 'android',
          isArm64: true,
          totalRamMb: 6144,
          availableRamMb: 3000,
          freeStorageMb: 3000,
          isBatterySaver: true,
        ),
        requiredRamMb: 2048,
        requiredStorageMb: 1024,
      );
      expect(result.status, CompatibilityStatus.limitedPerformance);
      expect(result.tier, 'Lite');
    });

    test('returns recommended when device has full headroom', () {
      final result = evaluateDeviceCompatibility(
        const DeviceProfile(
          platform: 'android',
          isArm64: true,
          totalRamMb: 8192,
          availableRamMb: 4096,
          freeStorageMb: 4096,
          cpuCores: 8,
        ),
        requiredRamMb: 2048,
        requiredStorageMb: 1024,
      );
      expect(result.status, CompatibilityStatus.recommended);
      expect(result.tier, 'Balanced');
      expect(result.estimated, false);
    });

    test('returns compatible when meeting minimum without full headroom', () {
      final result = evaluateDeviceCompatibility(
        const DeviceProfile(
          platform: 'android',
          isArm64: true,
          totalRamMb: 3072,
          availableRamMb: 2100,
          freeStorageMb: 1200,
          cpuCores: 4,
        ),
        requiredRamMb: 2048,
        requiredStorageMb: 1024,
      );
      expect(result.status, CompatibilityStatus.compatible);
      expect(result.tier, 'Lite');
    });
  });
}
