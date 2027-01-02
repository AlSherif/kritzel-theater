// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/image_check/data/bundled_image_check_model.dart';
import 'package:kritzel_theater/features/drawings/image_check/data/onnx_picture_scorer.dart';

/// An asset bundle with [files] (asset key → bytes) and their manifest.
class _Bundle extends AssetBundle {
  _Bundle(this.files);

  final Map<String, List<int>> files;

  @override
  Future<ByteData> load(String key) async {
    if (key == 'AssetManifest.bin') {
      return const StandardMessageCodec().encodeMessage({
        for (final asset in files.keys)
          asset: [
            {'asset': asset}
          ],
      })!;
    }
    final bytes = files[key];
    if (bytes == null) throw FlutterError('missing $key');
    return ByteData.sublistView(Uint8List.fromList(bytes));
  }
}

const _dir = 'assets/image_check/marqo-nsfw-384';

Map<String, List<int>> _pack() {
  final model = utf8.encode('bytes of the model');
  return {
    '$_dir/model.onnx': model,
    '$_dir/credits.txt': utf8.encode('Marqo credits'),
    '$_dir/LICENSE-APACHE-2.0.txt': utf8.encode('Apache License 2.0 text'),
    '$_dir/MODEL_NOTICES.md': utf8.encode('Model notices'),
    BundledImageCheckModel.lockAsset: utf8.encode(jsonEncode({
      'version': 1,
      'packs': {
        'marqo-nsfw-384': {
          'files': [
            {
              'path': 'model.onnx',
              'size': model.length,
              'sha256': sha256.convert(model).toString(),
            },
          ],
        },
      },
    })),
  };
}

void main() {
  late Directory storage;

  setUp(() => storage = Directory.systemTemp.createTempSync('image-check'));
  tearDown(() => storage.deleteSync(recursive: true));

  BundledImageCheckModel model(Map<String, List<int>> files) =>
      BundledImageCheckModel(
          bundle: _Bundle(files),
          storage: () async => storage,
          bundledFiles: () => null);

  test('a build without the model: no file, not available, no licence entry',
      () async {
    final files = _pack()..remove('$_dir/model.onnx');
    final bundled = model(files);
    expect(await bundled.file(), isNull);
    expect(await bundled.licence(), isNull);
    expect(await OnnxPictureScorer(files: model(files)).available(), isFalse);
    expect(
        await OnnxPictureScorer(files: model(files))
            .scores([Uint8List(1), Uint8List(2)]),
        [null, null]);
  });

  test('the model is copied once, checked, into the module\'s folder',
      () async {
    final path = await model(_pack()).file();
    expect(path,
        '${storage.path}/drawings/image-check-model/marqo-nsfw-384-v2/model.onnx');
    expect(File(path!).readAsStringSync(), 'bytes of the model');
  });

  test('a model that does not match its lock is not used', () async {
    final files = _pack()
      ..['$_dir/model.onnx'] = utf8.encode('other bytes!!!!!!!');
    expect(await model(files).file(), isNull);
  });

  test('the licence entry lists the credits, the licence and the notices',
      () async {
    final entry = (await model(_pack()).licence())!;
    expect(entry.packages, ['nsfw-image-detection-384 (marqo-nsfw-384)']);
    final text = entry.paragraphs.map((p) => p.text).join('\n');
    expect(text, contains('Marqo credits'));
    expect(text, contains('Apache License 2.0 text'));
    expect(text, contains('Model notices'));
    expect(BundledImageCheckModel.licenceFiles,
        ['credits.txt', 'LICENSE-APACHE-2.0.txt', 'MODEL_NOTICES.md']);
  });

  test('the pack\'s licence files exist in the repository or the lock', () {
    final lock =
        jsonDecode(File(BundledImageCheckModel.lockAsset).readAsStringSync())
            as Map<String, Object?>;
    final locked = {
      for (final f in ((lock['packs']!
              as Map<String, Object?>)[BundledImageCheckModel.pack]!
          as Map<String, Object?>)['files']! as List)
        (f as Map<String, Object?>)['path'],
    };
    for (final name in BundledImageCheckModel.licenceFiles) {
      expect(locked.contains(name) || File('$_dir/$name').existsSync(), isTrue,
          reason: name);
    }
    expect(locked, contains(BundledImageCheckModel.model));
  });
}
