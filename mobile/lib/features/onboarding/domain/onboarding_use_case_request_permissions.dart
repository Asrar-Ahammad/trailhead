typedef OnboardingPermissionAccess = ({bool foreground, bool background});

class RequestOnboardingPermissions {
  const RequestOnboardingPermissions({
    required this.check,
    required this.foreground,
    required this.background,
  });
  final Future<OnboardingPermissionAccess> Function() check;
  final Future<bool> Function() foreground;
  final Future<bool> Function() background;

  Future<OnboardingPermissionAccess> call({required bool forBackground}) async {
    final access = await check();
    if (forBackground && access.foreground && !access.background) {
      await background();
    } else if (!forBackground && !access.foreground) {
      await foreground();
    } else {
      return access;
    }
    return check();
  }
}
