/// Qualitative rating derived from on-device benchmark throughput and latency.
enum BenchmarkRating {
  excellent('Excellent'),
  good('Good'),
  acceptable('Acceptable'),
  slow('Slow'),
  unsupported('Unsupported');

  const BenchmarkRating(this.label);

  final String label;
}

/// Structured result captured from a local LLM benchmark run.
class BenchmarkResult {
  final String modelId;
  final String modelVersion;
  final String powerMode;
  final int loadMs;
  final int ttftMs;
  final double tokensPerSecond;
  final int totalMs;
  final int promptCount;
  final double? peakMemoryMb;
  final DateTime timestamp;

  const BenchmarkResult({
    required this.modelId,
    required this.modelVersion,
    required this.powerMode,
    required this.loadMs,
    required this.ttftMs,
    required this.tokensPerSecond,
    required this.totalMs,
    required this.promptCount,
    this.peakMemoryMb,
    required this.timestamp,
  });

  /// Qualitative speed rating for UI display and diagnostics.
  BenchmarkRating get rating {
    if (!tokensPerSecond.isFinite || tokensPerSecond <= 0 || totalMs <= 0) {
      return BenchmarkRating.unsupported;
    }
    if (tokensPerSecond >= 20 && ttftMs <= 1000) {
      return BenchmarkRating.excellent;
    }
    if (tokensPerSecond >= 10 && ttftMs <= 2500) {
      return BenchmarkRating.good;
    }
    if (tokensPerSecond >= 5 && ttftMs <= 5000) {
      return BenchmarkRating.acceptable;
    }
    return BenchmarkRating.slow;
  }

  Map<String, Object?> toJson() => {
    'modelId': modelId,
    'modelVersion': modelVersion,
    'powerMode': powerMode,
    'loadMs': loadMs,
    'ttftMs': ttftMs,
    'tokensPerSecond': tokensPerSecond,
    'totalMs': totalMs,
    'promptCount': promptCount,
    if (peakMemoryMb != null) 'peakMemoryMb': peakMemoryMb,
    'timestamp': timestamp.toUtc().toIso8601String(),
  };

  factory BenchmarkResult.fromJson(Map<String, dynamic> json) {
    final peak = json['peakMemoryMb'];
    return BenchmarkResult(
      modelId: json['modelId'] as String,
      modelVersion: json['modelVersion'] as String,
      powerMode: json['powerMode'] as String,
      loadMs: (json['loadMs'] as num).toInt(),
      ttftMs: (json['ttftMs'] as num).toInt(),
      tokensPerSecond: (json['tokensPerSecond'] as num).toDouble(),
      totalMs: (json['totalMs'] as num).toInt(),
      promptCount: (json['promptCount'] as num).toInt(),
      peakMemoryMb: peak is num ? peak.toDouble() : null,
      timestamp: DateTime.parse(json['timestamp'] as String).toUtc(),
    );
  }
}
