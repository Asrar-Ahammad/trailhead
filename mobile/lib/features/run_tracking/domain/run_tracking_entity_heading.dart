/// Fused user heading sample combining GPS course and device compass.
class HeadingData {
  const HeadingData({
    required this.headingDegrees,
    this.accuracyDegrees,
    this.isGpsHeading = false,
  });

  /// Heading in degrees clockwise from true/magnetic North `[0, 360)`.
  final double headingDegrees;

  /// Compass accuracy in degrees when sourced from the magnetometer, or `null`.
  final double? accuracyDegrees;

  /// `true` when derived from GPS course (`speed > 1.5 m/s`), `false` for compass.
  final bool isGpsHeading;
}
