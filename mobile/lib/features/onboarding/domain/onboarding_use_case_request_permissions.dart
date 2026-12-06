class RequestOnboardingPermissions {
  const RequestOnboardingPermissions({
    required this.foreground,
    required this.background,
  });
  final Future<bool> Function() foreground;
  final Future<bool> Function() background;

  Future<bool> call() async {
    if (!await foreground()) return false;
    try {
      await background();
    } catch (_) {
      // Foreground tracking is already authorized if background is declined.
    }
    return true;
  }
}
