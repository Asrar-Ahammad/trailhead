import 'dart:io';
import 'dart:ffi' show Abi;
import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trailhead_mobile/features/ai/application/local_engine.dart';
import 'package:trailhead_mobile/features/ai/data/model_library.dart';
import 'package:trailhead_mobile/features/ai/data/ai_repository_implementation_configuration.dart';
import 'package:trailhead_mobile/features/run_tracking/application/run_analysis_service.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_isar.dart';
import 'package:trailhead_mobile/shared/state_management/global/ai_config_cubit.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final path = Platform.environment['TRAILHEAD_TEST_GGUF'];
  test(
    'saved activity to verified offline analysis, persistence and deletion',
    () async {
      await Isar.initializeIsarCore(
        libraries: {Abi.current(): File('libisar.dylib').absolute.path},
      );
      final dir = await Directory.systemTemp.createTemp('trailhead-ai');
      final db = await Isar.open(
        [RunIsarSchema],
        directory: dir.path,
        name: 'ai-test',
      );
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final config = AiConfigCubit(
        AiConfigurationRepositoryImplementation(prefs),
      );
      final models = ModelLibrary(prefs, LocalEngine(), root: dir);
      addTearDown(() async {
        await config.close();
        await models.close();
        await db.close();
        await dir.delete(recursive: true);
      });
      bool tracking = false;
      final service = RunAnalysisService(
        isar: db,
        preferences: prefs,
        aiConfigCubit: config,
        library: models,
        tracking: () => tracking,
      );
      final activity = RunIsar()
        ..clientRunId = 'sample'
        ..activityType = 'run'
        ..status = 'completed'
        ..distanceM = 5000
        ..durationS = 1800
        ..startTime = DateTime.utc(2026, 2, 1);
      await db.writeTxn(() async {
        await db.runIsars.put(activity);
      });
      final saved = (await db.runIsars.get(activity.id))!;
      expect(await service.generateAnalysisForRun(saved), isNull);
      tracking = true;
      expect(await service.generateAnalysisForRun(saved, manual: true), isNull);
      tracking = false;
      final invalid = await File('${dir.path}/invalid').writeAsString('bad');
      final model = ModelArtifact.catalogue.first;
      await models.install(model, imported: invalid);
      expect(models.state.active, isNull);
      expect(
        await service.generateAnalysisForRun(saved, manual: true),
        contains('Statistics'),
      );
      if (path != null) {
        await models.install(model, imported: File(path));
        expect(models.state.active, model.name);
        final result = await service.generateAnalysisForRun(
          saved,
          manual: true,
        );
        expect(result, contains('On device · Qwen3-0.6B'));
        await models.remove(model);
        expect(await models.selectedPath(), isNull);
      }
      final updated = (await db.runIsars.get(activity.id))!;
      expect(updated.aiAnalysis, contains('06:00/km'));
      await service.clear(updated);
      final retained = (await db.runIsars.get(activity.id))!;
      expect(retained.aiAnalysis, isNull);
      expect(retained.distanceM, 5000);
      expect(retained.durationS, 1800);
    },
    skip: !File('libisar.dylib').existsSync(),
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
