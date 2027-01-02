// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/review/data/model/bundled_cut_out_model.dart';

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

const _dir = 'assets/cut_out/${BundledCutOutModel.pack}';
const _models = [BundledCutOutModel.encoder, BundledCutOutModel.decoder];

Map<String, List<int>> _pack() => {
      for (final name in _models) '$_dir/$name': utf8.encode('bytes of $name'),
      '$_dir/credits.txt': utf8.encode('EfficientSAM credits'),
      '$_dir/LICENSE-efficientsam': utf8.encode('Apache License 2.0 text'),
      '$_dir/NOTICE-efficientsam': utf8.encode('The notice'),
      BundledCutOutModel.lockAsset: utf8.encode(jsonEncode({
        'version': 1,
        'packs': {
          BundledCutOutModel.pack: {
            'files': [
              for (final name in _models)
                {
                  'path': name,
                  'size': utf8.encode('bytes of $name').length,
                  'sha256':
                      sha256.convert(utf8.encode('bytes of $name')).toString(),
                },
            ],
          },
        },
      })),
    };

void main() {
  late Directory storage;

  setUp(() => storage = Directory.systemTemp.createTempSync('cut-out-model'));
  tearDown(() => storage.deleteSync(recursive: true));

  BundledCutOutModel model(Map<String, List<int>> files) => BundledCutOutModel(
      bundle: _Bundle(files),
      storage: () async => storage,
      bundledFiles: () => null);

  test('encoder and decoder are copied, checked, into the module\'s folder',
      () async {
    final files = (await model(_pack()).files())!;
    final folder = '${storage.path}/drawings/cut-out-model/efficientsam-s-v2';
    expect(files.encoder, '$folder/efficientsam_s_encoder.onnx');
    expect(files.decoder, '$folder/efficientsam_s_decoder.onnx');
    expect(File(files.decoder).readAsStringSync(),
        'bytes of efficientsam_s_decoder.onnx');
  });

  test('a build without one of the two has no model', () async {
    final files = _pack()..remove('$_dir/${BundledCutOutModel.decoder}');
    expect(await model(files).files(), isNull);
  });

  test('the licence page gets the credits, the licence and the notice',
      () async {
    LicenseRegistry.reset();
    addTearDown(LicenseRegistry.reset);
    model(_pack()).registerLicence();
    final entry = (await LicenseRegistry.licenses.toList())
        .singleWhere((e) => e.packages.single.contains('EfficientSAM-S'));
    final text = entry.paragraphs.map((p) => p.text).join('\n');
    expect(text, contains('EfficientSAM credits'));
    expect(text, contains('Apache License 2.0 text'));
    expect(text, contains('The notice'));
  });
}
