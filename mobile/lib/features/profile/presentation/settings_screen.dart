import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/features/ai/presentation/ai_panel_configuration.dart';
import 'package:trailhead_mobile/features/data_management/presentation/data_management_panel_backups.dart';
import 'package:trailhead_mobile/features/onboarding/presentation/onboarding_screen.dart';
import 'package:trailhead_mobile/features/shoes/presentation/shoe_management_screen.dart';
import 'package:trailhead_mobile/services/update_service.dart';
import 'package:trailhead_mobile/shared/navigation/app_navigator.dart';
import 'package:trailhead_mobile/shared/state_management/global/audio_cubit_ui_sounds.dart';
import 'package:trailhead_mobile/shared/state_management/global/distance_unit_cubit.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import 'package:trailhead_mobile/shared/state_management/global/profile_cubit_photo.dart';
import 'package:trailhead_mobile/shared/state_management/global/theme_mode_cubit.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';
import 'package:trailhead_mobile/widgets/update_dialog.dart';

import '../domain/profile_repository_settings.dart';
import '../state_management/profile_bloc_settings.dart';
import 'widgets/profile_widget_dob_picker.dart';
import 'widgets/profile_widget_settings_primitives.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => context.read<CreateProfileBloc>()(),
    child: const _SettingsContent(),
  );
}

class _SettingsContent extends StatefulWidget {
  const _SettingsContent();

  @override
  State<_SettingsContent> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<_SettingsContent> {
  final UpdateService _updateService = UpdateService();
  bool _isCheckingUpdate = false;
  String? _appVersion;

  @override
  void initState() {
    super.initState();
    _loadAppVersion();
  }

  Future<void> _loadAppVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) return;
      setState(() => _appVersion = info.version);
    } catch (_) {}
  }

  Future<void> _checkForUpdatesManually() async {
    if (_isCheckingUpdate) return;
    context.read<HapticsCubit>().lightImpact();
    setState(() => _isCheckingUpdate = true);

    final result = await _updateService.checkForUpdateManual();
    if (!mounted) return;
    setState(() => _isCheckingUpdate = false);

    switch (result.status) {
      case UpdateCheckStatus.updateAvailable:
        final info = result.info;
        if (info == null) return;
        await UpdateDialog.show(
          context,
          info: info,
          updateService: _updateService,
          onLater: () => _updateService.skipVersion(info.version),
        );
      case UpdateCheckStatus.upToDate:
        _showMessage("You're on the latest version.");
      case UpdateCheckStatus.unavailable:
        _showMessage("Couldn't check for updates. Check your connection.");
    }
  }

  ProfileSettings get _settings => context.read<ProfileBloc>().state.settings;

  void _edit(ProfileSetting setting, Object? value) {
    context.read<ProfileBloc>().add(EditProfileSetting(setting, value));
  }

  Future<void> _editText(
    ProfileSetting setting,
    String title,
    String initialValue,
    String hint, {
    TextInputType? keyboardType,
    bool canClear = false,
  }) async {
    final colors = Theme.of(context).extension<AppColors>()!;
    var value = initialValue;
    final result = await AppNavigator.dialog<String>(
      context,
      (context) => AlertDialog(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: colors.border.withValues(alpha: 0.5)),
        ),
        title: Text(
          title,
          style: AppTextStyles.title(color: colors.textPrimary),
        ),
        content: TextFormField(
          initialValue: initialValue,
          keyboardType: keyboardType,
          autofocus: true,
          style: AppTextStyles.bodyLarge(color: colors.textPrimary),
          onChanged: (text) => value = text,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: AppTextStyles.bodyMedium(color: colors.textSecondary),
            filled: true,
            fillColor: colors.surfaceRaised,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        actions: [
          if (canClear)
            TextButton(
              onPressed: () => AppNavigator.pop(context, ''),
              child: Text(
                'Clear',
                style: AppTextStyles.bodyMediumBold(color: colors.error),
              ),
            ),
          TextButton(
            onPressed: () => AppNavigator.pop(context),
            child: Text(
              'Cancel',
              style: AppTextStyles.bodyMediumBold(color: colors.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () => AppNavigator.pop(context, value),
            child: Text(
              'Save',
              style: AppTextStyles.bodyMediumBold(color: colors.accent),
            ),
          ),
        ],
      ),
    );
    if (mounted && result != null) _edit(setting, result);
  }

  void _updateRestDays() {
    context.read<HapticsCubit>().lightImpact();
    if (!canEditRestDays(_settings.lastRestDaysUpdate, DateTime.now())) {
      _showMessage('Rest days can only be updated once per month.');
      return;
    }
    _editText(
      ProfileSetting.restDays,
      'Monthly Rest Days',
      _settings.restDays.toString(),
      'e.g. 4',
      keyboardType: TextInputType.number,
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _toggleUiSounds(bool value) async {
    context.read<HapticsCubit>().lightImpact();
    final audio = context.read<AudioCubit>();
    try {
      await audio.setEnabled(value);
      if (value && mounted) {
        await audio.playToggleSwitch();
      }
    } catch (_) {
      if (!mounted) return;
      _showMessage('Could not update UI sounds.');
    }
  }

  Future<void> _toggleHaptics(bool value) async {
    final sound = context.read<AudioCubit>();
    final haptics = context.read<HapticsCubit>();
    try {
      await haptics.setEnabled(value);
      if (value) {
        haptics.lightImpact();
      }
    } catch (_) {
      if (!mounted) return;
      _showMessage('Could not update haptics.');
      return;
    }
    await sound.playToggleSwitch();
  }

  void _updateWeight() {
    context.read<HapticsCubit>().lightImpact();
    _editText(
      ProfileSetting.weight,
      'Body Weight (kg)',
      _settings.weight?.toString() ?? '',
      'e.g. 70.5',
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      canClear: _settings.weight != null,
    );
  }

  void _updateName() {
    context.read<HapticsCubit>().lightImpact();
    _editText(
      ProfileSetting.name,
      'Name',
      _settings.name ?? '',
      'Enter your name',
    );
  }

  Future<void> _updateDob() async {
    context.read<HapticsCubit>().lightImpact();
    final picked = await showDialog<DateTime>(
      context: context,
      builder: (_) => ProfileDobPickerDialog(initialDate: _settings.birthDate),
    );

    if (mounted && picked != null) _edit(ProfileSetting.birthDate, picked);
  }

  Future<void> _updateGender() async {
    context.read<HapticsCubit>().lightImpact();
    final colors = Theme.of(context).extension<AppColors>()!;
    final result = await AppNavigator.dialog<String>(
      context,
      (context) => SimpleDialog(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: colors.border.withValues(alpha: 0.5)),
        ),
        title: Text(
          'Gender',
          style: AppTextStyles.title(color: colors.textPrimary),
        ),
        children: ['Male', 'Female', 'Prefer not to say']
            .map(
              (g) => SimpleDialogOption(
                onPressed: () => AppNavigator.pop(context, g),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8.0),
                  child: Text(
                    g,
                    style: AppTextStyles.bodyLarge(color: colors.textPrimary),
                  ),
                ),
              ),
            )
            .toList(),
      ),
    );

    if (mounted && result != null) _edit(ProfileSetting.gender, result);
  }

  void _onThemeSelected(ThemeMode mode) {
    context.read<HapticsCubit>().lightImpact();
    final isDark =
        mode == ThemeMode.dark ||
        (mode == ThemeMode.system &&
            WidgetsBinding.instance.platformDispatcher.platformBrightness ==
                Brightness.dark);

    if (isDark) {
      context.read<AudioCubit>().playThemeDark();
    } else {
      context.read<AudioCubit>().playThemeLight();
    }

    context.read<ThemeModeCubit>().setMode(mode);
  }

  Future<void> _openPhotoSheet(BuildContext context, String? photoPath) async {
    context.read<HapticsCubit>().lightImpact();
    final photoCubit = context.read<ProfilePhotoCubit>();
    final audio = context.read<AudioCubit>();
    final colors = Theme.of(context).extension<AppColors>()!;
    final action = await AppNavigator.bottomSheet<String>(
      context,
      (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.border,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Profile Photo',
                style: AppTextStyles.title(color: colors.textPrimary),
              ),
              const SizedBox(height: 12),
              SettingsCardGroup(
                colors: colors,
                children: [
                  SettingsRowTile(
                    icon: PhosphorIcons.image,
                    title: 'Choose from Gallery',
                    colors: colors,
                    showCaret: false,
                    onTap: () => AppNavigator.pop(sheetContext, 'gallery'),
                  ),
                  SettingsRowTile(
                    icon: PhosphorIcons.camera,
                    title: 'Take Photo',
                    colors: colors,
                    showCaret: false,
                    onTap: () => AppNavigator.pop(sheetContext, 'camera'),
                  ),
                  if (photoPath != null)
                    SettingsRowTile(
                      icon: PhosphorIcons.trash,
                      title: 'Remove Photo',
                      iconColor: colors.error,
                      colors: colors,
                      showCaret: false,
                      onTap: () => AppNavigator.pop(sheetContext, 'remove'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
      backgroundColor: colors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    );

    if (!mounted || action == null) return;
    if (action == 'remove') {
      await photoCubit.removePhoto();
      if (mounted) _showMessage('Profile photo removed.');
      return;
    }

    final source = action == 'camera'
        ? ImageSource.camera
        : ImageSource.gallery;
    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 88,
      );
      if (picked == null || !mounted) return;
      await photoCubit.setPhoto(picked.path);
      if (mounted) {
        await audio.playToggleSwitch();
        _showMessage('Profile photo updated.');
      }
    } catch (_) {
      if (mounted) _showMessage('Could not update profile photo.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final themeMode = context.watch<ThemeModeCubit>().state;
    final distanceUnit = context.watch<DistanceUnitCubit>().state ? 'mi' : 'km';
    final settings = context.watch<ProfileBloc>().state.settings;
    final photoPath = context.watch<ProfilePhotoCubit>().state;
    final topPadding = MediaQuery.of(context).padding.top;

    final overlayStyle = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
    );

    return BlocListener<ProfileBloc, ProfileState>(
      listener: (context, state) {
        if (state.message case final message?) _showMessage(message);
        if (state.updated == ProfileSetting.weight &&
            state.settings.weight == null) {
          _showMessage('Body weight cleared (Not set).');
        }
        if (state.updated == ProfileSetting.audioCues ||
            state.updated == ProfileSetting.cueFrequency ||
            state.updated == ProfileSetting.backgroundStepTracking) {
          context.read<AudioCubit>().playToggleSwitch();
        }
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: overlayStyle,
        child: Scaffold(
          backgroundColor: colors.background,
          body: Stack(
            children: [
              ListView(
                padding: EdgeInsets.only(
                  top: topPadding + 74,
                  left: 16,
                  right: 16,
                  bottom: 40,
                ),
                children: [
                  _buildHeroCard(context, colors, settings, photoPath),
                  SettingsSectionHeader(title: 'PROFILE', colors: colors),
                  _buildProfileGroup(colors, settings),
                  SettingsSectionHeader(title: 'WORKOUT', colors: colors),
                  _buildWorkoutGroup(colors, settings, distanceUnit),
                  SettingsSectionHeader(
                    title: 'AI // CONFIGURATION',
                    colors: colors,
                  ),
                  SettingsCardGroup(
                    colors: colors,
                    children: const [AiConfigurationPanel()],
                  ),
                  SettingsSectionHeader(
                    title: 'DATA // MANAGEMENT',
                    colors: colors,
                  ),
                  SettingsCardGroup(
                    colors: colors,
                    children: [
                      DataManagementPanel(
                        onRestored: () async => context.read<ProfileBloc>().add(
                          const ReloadProfile(),
                        ),
                        onExportComplete: () {
                          context.read<HapticsCubit>().mediumImpact();
                          context.read<AudioCubit>().playToggleSwitch();
                        },
                      ),
                    ],
                  ),
                  SettingsSectionHeader(
                    title: 'APP PREFERENCES',
                    colors: colors,
                  ),
                  _buildPreferencesGroup(colors, themeMode),
                  SettingsSectionHeader(
                    title: 'UPDATES',
                    colors: colors,
                  ),
                  _buildUpdatesGroup(colors),
                  const SizedBox(height: 28),
                  Center(
                    child: Text(
                      'TRAILHEAD // v${_appVersion ?? '1.5.0'}',
                      style: AppTextStyles.labelCaps(
                        color: colors.textSecondary.withValues(alpha: 0.6),
                      ),
                    ),
                  ),
                ],
              ),
              _buildTopChrome(context, colors, topPadding),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopChrome(
    BuildContext context,
    AppColors colors,
    double topPadding,
  ) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  colors.background,
                  colors.background.withValues(alpha: 0.85),
                  colors.background.withValues(alpha: 0.0),
                ],
                stops: const [0.0, 0.72, 1.0],
              ),
            ),
            padding: EdgeInsets.fromLTRB(16, topPadding + 10, 16, 16),
            child: Row(
              children: [
                _buildBackButton(context, colors),
                const SizedBox(width: 14),
                Text(
                  'SETTINGS',
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.4,
                    color: colors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBackButton(BuildContext context, AppColors colors) {
    return ClipOval(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Material(
          color: colors.surface.withValues(alpha: 0.75),
          shape: CircleBorder(
            side: BorderSide(
              color: colors.border.withValues(alpha: 0.45),
              width: 1,
            ),
          ),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () {
              context.read<HapticsCubit>().lightImpact();
              AppNavigator.pop(context);
            },
            child: SizedBox(
              width: 44,
              height: 44,
              child: Icon(
                PhosphorIcons.arrowLeft,
                color: colors.textPrimary,
                size: 20,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeroCard(
    BuildContext context,
    AppColors colors,
    ProfileSettings settings,
    String? photoPath,
  ) {
    final displayName = settings.name?.trim().isNotEmpty == true
        ? settings.name!.trim()
        : 'Trailhead Athlete';
    final initials = _initialsFor(displayName);
    final birthday = settings.birthDate;
    final ageText = birthday != null
        ? '${ageOnDate(birthday, DateTime.now())} yrs'
        : null;
    final weightText = settings.weight != null
        ? '${settings.weight!.toStringAsFixed(1)} kg'
        : null;
    final hasPhoto = photoPath != null && File(photoPath).existsSync();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        children: [
          _TappableAvatar(
            colors: colors,
            initials: initials,
            photoPath: hasPhoto ? photoPath : null,
            size: 96,
            onTap: () => _openPhotoSheet(context, hasPhoto ? photoPath : null),
          ),
          const SizedBox(height: 14),
          Text(
            displayName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: AppTextStyles.title(color: colors.textPrimary),
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              if (ageText != null) _heroChip(colors, ageText),
              if (weightText != null) _heroChip(colors, weightText),
              _heroChip(colors, '${settings.restDays} rest days/mo'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _heroChip(AppColors colors, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: colors.surfaceRaised,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: colors.border.withValues(alpha: 0.4)),
      ),
      child: Text(
        text,
        style: AppTextStyles.label(color: colors.textSecondary).copyWith(
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildProfileGroup(
    AppColors colors,
    ProfileSettings settings,
  ) {
    final birthday = settings.birthDate;
    return SettingsCardGroup(
      colors: colors,
      children: [
        SettingsRowTile(
          icon: PhosphorIcons.user,
          title: 'Name',
          subtitle: settings.name?.isNotEmpty == true
              ? settings.name!
              : 'Not set',
          colors: colors,
          onTap: _updateName,
        ),
        SettingsRowTile(
          icon: PhosphorIcons.cake,
          title: 'Date of Birth',
          subtitle: birthday != null
              ? '${birthday.toIso8601String().split('T').first} (${ageOnDate(birthday, DateTime.now())} yrs)'
              : 'Not set',
          colors: colors,
          onTap: _updateDob,
        ),
        SettingsRowTile(
          icon: PhosphorIcons.person,
          title: 'Gender',
          subtitle: settings.gender ?? 'Not set',
          colors: colors,
          onTap: _updateGender,
        ),
        SettingsRowTile(
          icon: PhosphorIcons.barbell,
          title: 'Body Weight',
          subtitle: settings.weight != null
              ? '${settings.weight!.toStringAsFixed(1)} kg'
              : 'Not set (Required for Calories)',
          subtitleColor: settings.weight != null
              ? colors.textSecondary
              : colors.error,
          colors: colors,
          trailing: settings.weight != null
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: Icon(
                        PhosphorIcons.trash,
                        color: colors.textSecondary,
                        size: 18,
                      ),
                      tooltip: 'Clear weight',
                      onPressed: () {
                        context.read<HapticsCubit>().lightImpact();
                        _edit(ProfileSetting.weight, null);
                      },
                    ),
                    Icon(
                      PhosphorIcons.caretRight,
                      color: colors.textSecondary,
                      size: 18,
                    ),
                  ],
                )
              : null,
          onTap: _updateWeight,
        ),
      ],
    );
  }

  Widget _buildWorkoutGroup(
    AppColors colors,
    ProfileSettings settings,
    String distanceUnit,
  ) {
    return SettingsCardGroup(
      colors: colors,
      children: [
        SettingsRowTile(
          icon: PhosphorIcons.sneaker,
          title: 'My Shoes / Gear',
          subtitle: 'Manage running shoes & track mileage.',
          colors: colors,
          onTap: () {
            context.read<HapticsCubit>().lightImpact();
            AppNavigator.push(
              context,
              AppNavigator.materialPageRoute(
                builder: (_) => const ShoeManagementScreen(),
              ),
            );
          },
        ),
        SettingsSwitchTile(
          icon: PhosphorIcons.speakerHigh,
          title: 'Audio Cues',
          subtitle: 'Announce distance and pace.',
          value: settings.audioCues,
          onChanged: (value) => _edit(ProfileSetting.audioCues, value),
          colors: colors,
        ),
        SettingsSpringReveal(
          visible: settings.audioCues,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Cue Frequency',
                  style: AppTextStyles.bodyLargeBold(color: colors.textPrimary),
                ),
                const SizedBox(height: 10),
                SettingsSegmentedPill<double>(
                  value: settings.cueFrequency,
                  colors: colors,
                  options: [
                    SettingsSegmentedOption(
                      value: 1.0,
                      label: 'Every 1 $distanceUnit',
                    ),
                    SettingsSegmentedOption(
                      value: 0.5,
                      label: 'Every 0.5 $distanceUnit',
                    ),
                  ],
                  onChanged: (value) {
                    context.read<HapticsCubit>().lightImpact();
                    _edit(ProfileSetting.cueFrequency, value);
                  },
                ),
              ],
            ),
          ),
        ),
        SettingsSwitchTile(
          icon: PhosphorIcons.footprints,
          title: 'Background Step Tracking',
          subtitle: 'Track steps and show notification when app is closed.',
          value: settings.backgroundStepTracking,
          onChanged: (value) {
            context.read<HapticsCubit>().lightImpact();
            _edit(ProfileSetting.backgroundStepTracking, value);
          },
          colors: colors,
        ),
        SettingsSwitchTile(
          icon: PhosphorIcons.timer,
          title: 'Start Countdown',
          subtitle: 'Show 3-2-1 countdown before an activity starts.',
          value: settings.startCountdown,
          onChanged: (value) {
            context.read<HapticsCubit>().lightImpact();
            context.read<AudioCubit>().playToggleSwitch();
            _edit(ProfileSetting.startCountdown, value);
          },
          colors: colors,
        ),
        SettingsRowTile(
          icon: PhosphorIcons.calendarCheck,
          title: 'Monthly Rest Days',
          subtitle: '${settings.restDays} days/month',
          colors: colors,
          onTap: _updateRestDays,
        ),
      ],
    );
  }

  Widget _buildUpdatesGroup(AppColors colors) {
    return SettingsCardGroup(
      colors: colors,
      children: [
        SettingsRowTile(
          icon: PhosphorIcons.cloudArrowDown,
          title: 'Check for updates',
          subtitle: _isCheckingUpdate
              ? 'Checking GitHub Releases…'
              : 'Download and install the latest release.',
          colors: colors,
          showCaret: !_isCheckingUpdate,
          trailing: _isCheckingUpdate
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: colors.accent,
                  ),
                )
              : null,
          onTap: _isCheckingUpdate ? null : _checkForUpdatesManually,
        ),
      ],
    );
  }

  Widget _buildPreferencesGroup(AppColors colors, ThemeMode themeMode) {
    return SettingsCardGroup(
      colors: colors,
      children: [
        SettingsSwitchTile(
          icon: PhosphorIcons.musicNotesSimple,
          title: 'Retro UI Sounds',
          subtitle: 'Play 8-bit sound effects.',
          value: context.watch<AudioCubit>().state,
          onChanged: _toggleUiSounds,
          colors: colors,
        ),
        SettingsSwitchTile(
          icon: PhosphorIcons.vibrate,
          title: 'Haptic Feedback',
          subtitle: 'Vibrate on UI interactions.',
          value: context.watch<HapticsCubit>().state,
          onChanged: _toggleHaptics,
          colors: colors,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: colors.accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      PhosphorIcons.palette,
                      color: colors.accent,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'App Theme',
                    style: AppTextStyles.bodyLargeBold(
                      color: colors.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SettingsSegmentedPill<ThemeMode>(
                value: themeMode,
                colors: colors,
                options: const [
                  SettingsSegmentedOption(
                    value: ThemeMode.system,
                    label: 'System',
                  ),
                  SettingsSegmentedOption(
                    value: ThemeMode.light,
                    label: 'Light',
                  ),
                  SettingsSegmentedOption(
                    value: ThemeMode.dark,
                    label: 'Dark',
                  ),
                ],
                onChanged: _onThemeSelected,
              ),
            ],
          ),
        ),
        SettingsRowTile(
          icon: PhosphorIcons.sparkleFill,
          title: 'App Tour & Features',
          subtitle: 'Revisit the onboarding guide & feature overview.',
          colors: colors,
          onTap: () {
            context.read<HapticsCubit>().lightImpact();
            AppNavigator.push(
              context,
              AppNavigator.materialPageRoute(
                builder: (_) => const OnboardingScreen(),
              ),
            );
          },
        ),
      ],
    );
  }

  String _initialsFor(String name) {
    final parts = name.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'TA';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }
}

class _TappableAvatar extends StatefulWidget {
  const _TappableAvatar({
    required this.colors,
    required this.initials,
    required this.photoPath,
    required this.size,
    required this.onTap,
  });

  final AppColors colors;
  final String initials;
  final String? photoPath;
  final double size;
  final VoidCallback onTap;

  @override
  State<_TappableAvatar> createState() => _TappableAvatarState();
}

class _TappableAvatarState extends State<_TappableAvatar> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final size = widget.size;
    final badgeSize = (size * 0.34).clamp(20.0, 28.0);

    return Semantics(
      button: true,
      label: 'Change profile photo',
      excludeSemantics: true,
      child: Tooltip(
        message: 'Change profile photo',
        child: GestureDetector(
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: widget.onTap,
          child: AnimatedScale(
            scale: (_pressed && !reduceMotion) ? 0.94 : 1.0,
            duration: const Duration(milliseconds: 100),
            curve: Curves.easeOut,
            child: SizedBox(
          width: size + 4,
          height: size + 4,
          child: Stack(
            children: [
              Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: colors.accent.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: colors.accent.withValues(alpha: 0.55),
                    width: 1.5,
                  ),
                ),
                child: ClipOval(
                  child: widget.photoPath != null
                      ? Image.file(
                          File(widget.photoPath!),
                          fit: BoxFit.cover,
                          width: size,
                          height: size,
                        )
                      : Center(
                          child: Text(
                            widget.initials,
                            style: GoogleFonts.spaceGrotesk(
                              fontSize: size * 0.34,
                              fontWeight: FontWeight.w800,
                              color: colors.accent,
                            ),
                          ),
                        ),
                ),
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: badgeSize,
                  height: badgeSize,
                  decoration: BoxDecoration(
                    color: colors.accent,
                    shape: BoxShape.circle,
                    border: Border.all(color: colors.surface, width: 2),
                  ),
                  child: Icon(
                    PhosphorIcons.camera,
                    size: badgeSize * 0.5,
                    color: colors.background,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
      ),
    );
  }
}
