import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trailhead_mobile/features/ai/application/local_engine.dart';
import 'package:trailhead_mobile/features/ai/data/model_library.dart';

void main() {
  test('rejects malformed headers and unsafe stored paths', () async {
    final temp = await Directory.systemTemp.createTemp();
    addTearDown(() => temp.delete(recursive: true));
    final f = File('${temp.path}/bad');
    final handle = await f.open(mode: FileMode.write);
    await handle.truncate(396705472);
    await handle.close();
    await expectLater(CustomModel.inspect(f), throwsFormatException);
    expect(CustomModel.restore('["model","../file",396705472,2048]'), isNull);
  });
  final path = Platform.environment['TRAILHEAD_TEST_GGUF'];
  test('import, select and remove compatible weights', () async {
    SharedPreferences.setMockInitialValues({});
    final temp = await Directory.systemTemp.createTemp();
    addTearDown(() => temp.delete(recursive: true));
    final library = ModelLibrary(
      await SharedPreferences.getInstance(),
      LocalEngine(),
      root: temp,
    );
    addTearDown(library.close);
    await library.importCustom(File(path!), 'Training', 1024);
    final model = library.custom!;
    await library.select(model);
    expect(await library.selectedPath(), endsWith(model.file));
    expect(library.engine.contextSize, 1024);
    await library.remove(model);
    expect(library.custom, isNull);
    expect(library.state.active, isNull);
  }, skip: path == null);
}
