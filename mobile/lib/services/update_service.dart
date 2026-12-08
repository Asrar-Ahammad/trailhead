import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:ota_update/ota_update.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Metadata for an available GitHub Release update.
class UpdateInfo {
  const UpdateInfo({
    required this.version,
    required this.notes,
    required this.apkUrl,
    required this.htmlUrl,
  });

  final String version;
  final String notes;
  final String? apkUrl;
  final String htmlUrl;
}

/// Outcome of a user-initiated update check from Settings.
enum UpdateCheckStatus {
  updateAvailable,
  upToDate,
  unavailable,
}

/// Result returned by [UpdateService.checkForUpdateManual].
class UpdateCheckResult {
  const UpdateCheckResult._(this.status, [this.info]);

  const UpdateCheckResult.available(UpdateInfo info)
      : this._(UpdateCheckStatus.updateAvailable, info);

  const UpdateCheckResult.upToDate() : this._(UpdateCheckStatus.upToDate);

  const UpdateCheckResult.unavailable() : this._(UpdateCheckStatus.unavailable);

  final UpdateCheckStatus status;
  final UpdateInfo? info;
}

/// Checks GitHub Releases for newer Android APK builds and streams OTA updates.
class UpdateService {
  UpdateService({http.Client? client}) : _client = client ?? http.Client();

  static const String _latestReleaseUrl =
      'https://api.github.com/repos/Asrar-Ahammad/trailhead/releases/latest';
  static const Duration _requestTimeout = Duration(seconds: 10);
  static const String _destinationFilename = 'trailhead-update.apk';
  static const String _skippedVersionKey = 'update_skipped_version';

  /// Flip to `true` locally in debug builds to preview the update modal
  /// without waiting for a real GitHub Release. Never activates in release.
  static const bool _forceMockUpdate = false;

  final http.Client _client;

  /// Checks GitHub Releases for a version newer than the installed app.
  ///
  /// Returns `null` silently on non-Android platforms, network errors,
  /// non-200 responses, skipped versions, or when already up to date.
  Future<UpdateInfo?> checkForUpdate() async {
    final result = await _fetchUpdate(respectSkipped: true);
    return result.info;
  }

  /// Checks GitHub Releases for a newer version when triggered manually.
  ///
  /// Ignores previously skipped versions and reports whether the app is
  /// up to date, has an update, or could not reach GitHub.
  Future<UpdateCheckResult> checkForUpdateManual() {
    return _fetchUpdate(respectSkipped: false);
  }

  Future<UpdateCheckResult> _fetchUpdate({required bool respectSkipped}) async {
    if (kDebugMode && _forceMockUpdate) {
      return const UpdateCheckResult.available(
        UpdateInfo(
          version: '99.0.0',
          notes:
              '• Improved GPS route smoothing and elevation accuracy.\n'
              '• Fixed post-run summary gradient while scrolling.\n'
              '• Faster offline activity syncing and stability polish.',
          apkUrl: null,
          htmlUrl: 'https://github.com/Asrar-Ahammad/trailhead/releases',
        ),
      );
    }

    if (!Platform.isAndroid) {
      return const UpdateCheckResult.unavailable();
    }

    try {
      final response = await _client
          .get(
            Uri.parse(_latestReleaseUrl),
            headers: const {'Accept': 'application/vnd.github+json'},
          )
          .timeout(_requestTimeout);

      if (response.statusCode != 200) {
        return const UpdateCheckResult.unavailable();
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        return const UpdateCheckResult.unavailable();
      }

      final release = parseReleaseJson(decoded);
      if (release == null) {
        return const UpdateCheckResult.unavailable();
      }

      final packageInfo = await PackageInfo.fromPlatform();
      if (compareSemver(release.version, packageInfo.version) <= 0) {
        return const UpdateCheckResult.upToDate();
      }

      if (respectSkipped) {
        final prefs = await SharedPreferences.getInstance();
        final skippedVersion = prefs.getString(_skippedVersionKey);
        if (skippedVersion == release.version) {
          return const UpdateCheckResult.upToDate();
        }
      }

      return UpdateCheckResult.available(release);
    } catch (_) {
      return const UpdateCheckResult.unavailable();
    }
  }

  /// Persists [version] so the user is not re-prompted for the same release.
  Future<void> skipVersion(String version) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_skippedVersionKey, version);
    } catch (_) {}
  }

  /// Starts downloading [apkUrl] and launches the Android installer when ready.
  Stream<OtaEvent> startDownload(String apkUrl) {
    return OtaUpdate().execute(
      apkUrl,
      destinationFilename: _destinationFilename,
    );
  }

  /// Cancels any active OTA download.
  Future<void> cancelDownload() async {
    try {
      await OtaUpdate().cancel();
    } catch (_) {}
  }

  /// Parses a GitHub Releases API JSON payload into [UpdateInfo].
  @visibleForTesting
  static UpdateInfo? parseReleaseJson(Map<String, dynamic> json) {
    final rawTag = (json['tag_name'] as String?)?.trim() ?? '';
    final version = normalizeVersion(rawTag);
    if (version.isEmpty) {
      return null;
    }

    final body = (json['body'] as String?)?.trim() ?? '';
    final htmlUrl = (json['html_url'] as String?)?.trim() ??
        'https://github.com/Asrar-Ahammad/trailhead/releases';

    String? apkUrl;
    final assets = json['assets'];
    if (assets is List) {
      for (final asset in assets) {
        if (asset is Map<String, dynamic>) {
          final name = (asset['name'] as String?)?.toLowerCase() ?? '';
          final downloadUrl = asset['browser_download_url'] as String?;
          if (name.endsWith('.apk') &&
              downloadUrl != null &&
              downloadUrl.isNotEmpty) {
            apkUrl = downloadUrl;
            break;
          }
        }
      }
    }

    return UpdateInfo(
      version: version,
      notes: body.isEmpty ? 'Bug fixes and performance improvements.' : body,
      apkUrl: apkUrl,
      htmlUrl: htmlUrl,
    );
  }

  /// Strips leading `v`, `+build`, and `-prerelease` suffixes.
  @visibleForTesting
  static String normalizeVersion(String raw) {
    var v = raw.trim();
    if (v.startsWith('v') || v.startsWith('V')) {
      v = v.substring(1);
    }
    final plusIndex = v.indexOf('+');
    if (plusIndex != -1) {
      v = v.substring(0, plusIndex);
    }
    final dashIndex = v.indexOf('-');
    if (dashIndex != -1) {
      v = v.substring(0, dashIndex);
    }
    return v.trim();
  }

  /// Compares two semantic version strings.
  ///
  /// Returns `> 0` if [remote] > [local], `0` if equal, `< 0` if [remote] < [local].
  @visibleForTesting
  static int compareSemver(String remote, String local) {
    final remoteParts = _parseVersionParts(remote);
    final localParts = _parseVersionParts(local);
    final length =
        remoteParts.length > localParts.length ? remoteParts.length : localParts.length;

    for (var i = 0; i < length; i++) {
      final r = i < remoteParts.length ? remoteParts[i] : 0;
      final l = i < localParts.length ? localParts[i] : 0;
      if (r != l) {
        return r.compareTo(l);
      }
    }
    return 0;
  }

  static List<int> _parseVersionParts(String version) {
    final normalized = normalizeVersion(version);
    if (normalized.isEmpty) {
      return const [0];
    }
    return normalized
        .split('.')
        .map((segment) => int.tryParse(segment.trim()) ?? 0)
        .toList(growable: false);
  }
}
