import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trailhead_mobile/features/ai/domain/ai_config.dart';
import 'package:trailhead_mobile/features/ai/data/ai_repository_implementation_configuration.dart';
import 'package:trailhead_mobile/features/ai/data/ai_service_provider_transport.dart';
import 'package:trailhead_mobile/shared/state_management/global/ai_config_cubit.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'bulk removal drains queued saves, clears legacy and keeps unrelated data',
    () async {
      SharedPreferences.setMockInitialValues({'ai_share_profile': true});
      FlutterSecureStorage.setMockInitialValues({'other': 'keep'});
      final prefs = await SharedPreferences.getInstance();
      final repo = AiConfigurationRepositoryImplementation(prefs);
      await repo.initialize();
      final cubit = AiConfigCubit(repo);
      addTearDown(cubit.close);
      final first = cubit.updateConfig(apiKey: 'first', mode: AiMode.cloud);
      final second = cubit.updateConfig(provider: 'gemini', apiKey: 'second');
      await prefs.setString('ai_api_key', 'old');
      expect(await cubit.removeKeys(), isTrue);
      await Future.wait([first, second]);
      final restored = AiConfigurationRepositoryImplementation(prefs);
      await restored.initialize();
      expect(restored.load().mode, AiMode.local);
      expect(restored.keyFor('openai'), isEmpty);
      expect(restored.keyFor('gemini'), isEmpty);
      expect(prefs.containsKey('ai_share_profile'), isFalse);
      expect(await const FlutterSecureStorage().read(key: 'other'), 'keep');
    },
  );
  test(
    'legacy key migrations keep cloud off and isolate keys by provider',
    () async {
      SharedPreferences.setMockInitialValues({
        'ai_api_key': 'sample',
        'ai_provider': 'openai',
      });
      FlutterSecureStorage.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = AiConfigurationRepositoryImplementation(prefs);
      await repo.initialize();
      expect(prefs.containsKey('ai_api_key'), false);
      final cubit = AiConfigCubit(repo);
      addTearDown(cubit.close);
      expect(cubit.state.apiKey, 'sample');
      expect(cubit.state.isConfigured, false);
      final transport = AiProviderTransport(cubit.state);
      addTearDown(transport.close);
      expect(await transport.chat([]), isNull);
      await cubit.updateConfig(mode: AiMode.cloud);
      expect(cubit.state.isConfigured, true);
      await cubit.updateConfig(provider: 'gemini');
      expect(cubit.state.apiKey, isEmpty);
      await cubit.updateConfig(provider: 'openai');
      expect(cubit.state.apiKey, 'sample');
      await cubit.updateConfig(mode: AiMode.disabled, apiKey: '');
      expect(repo.load().apiKey, isEmpty);
      expect(repo.load().mode, AiMode.disabled);
    },
  );
}
