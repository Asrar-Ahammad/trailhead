part of 'model_library.dart';

// Hash the entire GGUF v3 header, including tokenizer, template, tensor
// descriptors, offsets and alignment. Only the tensor values may differ.
class CustomModel extends ModelArtifact {
  CustomModel(String label, String digest, int length, this.context)
    : super(
        'Custom · $label',
        'User-provided · unverified',
        'custom',
        digest,
        length,
      );
  final int context;
  @override
  String get file => 'custom-$sha.gguf';
  static const key = 'ai_custom.v1';
  static const layouts = {
    396705472: (
      5952192,
      'f2deb9bf018c79e2068017763df7ce8b5575e833959b36d1085035fdf7e74d81',
    ),
    1107409472: (
      5952064,
      '15dfe538c5fc2ce4b1be35b3d657b0c64ffa2ad2a38e9a65e604f69534eabb7e',
    ),
  };
  static Future<int> inspect(File source) async {
    final length = await source.length();
    final layout = layouts[length];
    if (layout == null ||
        (await sha256.bind(source.openRead(0, layout.$1)).single).toString() !=
            layout.$2) {
      throw const FormatException(
        'Requires the exact Qwen3 Lite or Balanced Q4_K_M metadata and tensor layout.',
      );
    }
    return length;
  }

  @override
  Future<bool> verify(File source) async {
    if (!await super.verify(source)) return false;
    return await inspect(source) == bytes;
  }

  String encode() =>
      jsonEncode([name.substring('Custom · '.length), sha, bytes, context]);
  static CustomModel? restore(String? raw) {
    try {
      final data = jsonDecode(raw!) as List;
      if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(data[1]) ||
          !layouts.containsKey(data[2]) ||
          ![1024, 2048].contains(data[3])) {
        return null;
      }
      return CustomModel(data[0], data[1], data[2], data[3]);
    } catch (_) {
      return null;
    }
  }
}
