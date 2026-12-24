import 'package:flutter_test/flutter_test.dart';
import 'package:trailhead_mobile/features/ai/domain/benchmark_result.dart';

void main() {
  final timestamp = DateTime.utc(2026, 12, 23, 12, 0, 0);

  BenchmarkResult build({
    required double tps,
    required int ttftMs,
    int totalMs = 2000,
    double? peakMemoryMb,
  }) => BenchmarkResult(
    modelId: 'Qwen3-0.6B',
    modelVersion: 'Q4_K_M',
    powerMode: 'balanced',
    loadMs: 800,
    ttftMs: ttftMs,
    tokensPerSecond: tps,
    totalMs: totalMs,
    promptCount: 3,
    peakMemoryMb: peakMemoryMb,
    timestamp: timestamp,
  );

  test('computes qualitative rating thresholds', () {
    expect(build(tps: 25, ttftMs: 500).rating, BenchmarkRating.excellent);
    expect(build(tps: 25, ttftMs: 500).rating.label, 'Excellent');
    expect(build(tps: 14, ttftMs: 1500).rating, BenchmarkRating.good);
    expect(build(tps: 6, ttftMs: 3500).rating, BenchmarkRating.acceptable);
    expect(build(tps: 2.5, ttftMs: 6000).rating, BenchmarkRating.slow);
    expect(build(tps: 0, ttftMs: 0).rating, BenchmarkRating.unsupported);
    expect(build(tps: double.nan, ttftMs: 100).rating, BenchmarkRating.unsupported);
  });

  test('round-trips JSON serialization including optional peakMemoryMb', () {
    final withMem = build(tps: 18.5, ttftMs: 900, peakMemoryMb: 712.4);
    final decoded = BenchmarkResult.fromJson(withMem.toJson());
    expect(decoded.modelId, 'Qwen3-0.6B');
    expect(decoded.modelVersion, 'Q4_K_M');
    expect(decoded.powerMode, 'balanced');
    expect(decoded.loadMs, 800);
    expect(decoded.ttftMs, 900);
    expect(decoded.tokensPerSecond, 18.5);
    expect(decoded.totalMs, 2000);
    expect(decoded.promptCount, 3);
    expect(decoded.peakMemoryMb, 712.4);
    expect(decoded.timestamp, timestamp);

    final withoutMem = build(tps: 18.5, ttftMs: 900);
    expect(withoutMem.toJson().containsKey('peakMemoryMb'), false);
    expect(BenchmarkResult.fromJson(withoutMem.toJson()).peakMemoryMb, isNull);
  });
}
