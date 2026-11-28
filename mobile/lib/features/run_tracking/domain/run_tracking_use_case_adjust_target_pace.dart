class TargetPace {
  const TargetPace(this.secondsPerKm);

  static const defaultSecondsPerKm = 360;
  static const stepSeconds = 10;

  final int? secondsPerKm;

  int get _base => secondsPerKm ?? defaultSecondsPerKm;

  int get slower => _base + stepSeconds;

  int? get faster => _base > stepSeconds ? _base - stepSeconds : null;
}
