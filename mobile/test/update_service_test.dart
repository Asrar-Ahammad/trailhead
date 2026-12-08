import 'package:flutter_test/flutter_test.dart';
import 'package:trailhead_mobile/services/update_service.dart';

void main() {
  group('UpdateService.compareSemver', () {
    test('detects newer major, minor, and patch versions', () {
      expect(UpdateService.compareSemver('v2.0.0', '1.9.9'), greaterThan(0));
      expect(UpdateService.compareSemver('v1.3.0', '1.2.9'), greaterThan(0));
      expect(UpdateService.compareSemver('v1.2.1', '1.2.0'), greaterThan(0));
    });

    test('treats equal versions with build/prerelease/v prefix as equal', () {
      expect(UpdateService.compareSemver('v1.2.0', '1.2.0'), 0);
      expect(UpdateService.compareSemver('v1.2.0+5', '1.2.0'), 0);
      expect(UpdateService.compareSemver('1.2.0-beta.1', '1.2.0'), 0);
      expect(UpdateService.compareSemver('v1.2', '1.2.0'), 0);
    });

    test('detects older remote versions', () {
      expect(UpdateService.compareSemver('v1.1.9', '1.2.0'), lessThan(0));
      expect(UpdateService.compareSemver('1.2.0', '1.2.1'), lessThan(0));
    });
  });

  group('UpdateService.parseReleaseJson', () {
    test('extracts tag, body, html_url, and first apk asset', () {
      final info = UpdateService.parseReleaseJson({
        'tag_name': 'v1.4.0',
        'body': '- Added offline sync\n- Fixed pace chart',
        'html_url': 'https://github.com/Asrar-Ahammad/trailhead/releases/tag/v1.4.0',
        'assets': [
          {
            'name': 'checksums.txt',
            'browser_download_url': 'https://example.com/checksums.txt',
          },
          {
            'name': 'trailhead-v1.4.0.apk',
            'browser_download_url': 'https://example.com/trailhead-v1.4.0.apk',
          },
        ],
      });

      expect(info, isNotNull);
      expect(info!.version, '1.4.0');
      expect(info.notes, '- Added offline sync\n- Fixed pace chart');
      expect(info.apkUrl, 'https://example.com/trailhead-v1.4.0.apk');
      expect(
        info.htmlUrl,
        'https://github.com/Asrar-Ahammad/trailhead/releases/tag/v1.4.0',
      );
    });

    test('returns null apkUrl when release has no apk asset', () {
      final info = UpdateService.parseReleaseJson({
        'tag_name': 'v1.4.0',
        'body': '',
        'html_url': 'https://github.com/Asrar-Ahammad/trailhead/releases/tag/v1.4.0',
        'assets': [
          {
            'name': 'source.zip',
            'browser_download_url': 'https://example.com/source.zip',
          },
        ],
      });

      expect(info, isNotNull);
      expect(info!.apkUrl, isNull);
      expect(info.notes, 'Bug fixes and performance improvements.');
    });
  });
}
