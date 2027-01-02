// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/pinned_assets.dart';
import 'package:kritzel_theater/core/pinned_pack.dart';

/// An asset bundle with [files] (asset key → bytes) and their manifest; lists what was loaded.
class _Bundle extends AssetBundle {
  _Bundle(this.files);

  final Map<String, List<int>> files;
  final loads = <String>[];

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
    loads.add(key);
    final bytes = files[key];
    if (bytes == null) throw FlutterError('missing $key');
    return ByteData.sublistView(Uint8List.fromList(bytes));
  }

  int get modelLoads => loads.where((key) => key == _model).length;
}

const _root = 'assets/things';
const _lock = '$_root/things.lock.json';
const _model = '$_root/thing/model.onnx';

_Bundle _bundle({List<int>? locked}) {
  final model = utf8.encode('model bytes');
  final expected = locked ?? model;
  return _Bundle({
    _model: model,
    '$_root/thing/credits.txt': utf8.encode('Credits'),
    '$_root/thing/LICENSE': utf8.encode('Apache License 2.0'),
    _lock: utf8.encode(jsonEncode({
      'version': 1,
      'packs': {
        'thing': {
          'files': [
            {
              'path': 'model.onnx',
              'size': expected.length,
              'sha256': sha256.convert(expected).toString(),
            },
          ],
        },
      },
    })),
  });
}

void main() {
  late Directory storage;
  setUp(() => storage = Directory.systemTemp.createTempSync('pinned-pack'));
  tearDown(() => storage.deleteSync(recursive: true));

  PinnedPack pack(_Bundle bundle, {Future<Directory> Function()? storedIn}) =>
      PinnedPack(
        assets: PinnedAssets(
          root: _root,
          lockAsset: _lock,
          bundle: bundle,
          bundledFiles: () => null,
        ),
        id: 'thing',
        version: 2,
        files: const ['model.onnx'],
        folder: 'owner/things',
        licenceTitle: 'The thing (thing)',
        licenceFiles: const ['credits.txt', 'LICENSE'],
        storage: storedIn ?? () async => storage,
      );

  test('a pack that is not in the build: not present, no files, no licence',
      () async {
    final bundle = _bundle()..files.remove(_model);
    final missing = pack(bundle);
    expect(await missing.present(), isFalse);
    expect(await missing.open(), isNull);
    expect(await missing.licence(), isNull);
    expect(storage.listSync(), isEmpty);
  });

  test('is copied once into its owner\'s folder, also by overlapping calls',
      () async {
    final bundle = _bundle();
    final thing = pack(bundle);
    expect(await thing.present(), isTrue);
    expect(bundle.modelLoads, 0, reason: 'present() reads no file');

    final opened = await Future.wait([thing.open(), thing.open()]);
    final path = '${storage.path}/owner/things/thing-v2/model.onnx';
    expect(opened, [
      {'model.onnx': path},
      {'model.onnx': path},
    ]);
    expect(File(path).readAsStringSync(), 'model bytes');
    await thing.open();
    expect(bundle.modelLoads, 1);

    // A new app start uses the copy.
    final again = _bundle();
    expect(await pack(again).open(), {'model.onnx': path});
    expect(again.modelLoads, 0);
  });

  test('without space it gives no files, and tries again at the next call',
      () async {
    var full = true;
    final thing = pack(_bundle(), storedIn: () async {
      if (full) throw const FileSystemException('No space left on device');
      return storage;
    });
    expect(await thing.open(), isNull);
    full = false;
    expect(await thing.open(), isNotNull);
  });

  test('a damaged file is not used, and not tried twice', () async {
    final bundle = _bundle(locked: utf8.encode('other bytes'));
    final thing = pack(bundle);
    expect(await thing.open(), isNull);
    expect(await thing.open(), isNull);
    expect(bundle.modelLoads, 1);
    expect(Directory('${storage.path}/owner/things/thing-v2').existsSync(),
        isFalse);
  });

  test('the copies of version 1 are deleted, other packs stay', () async {
    final old = File('${storage.path}/owner/things/thing-v1/model.onnx')
      ..createSync(recursive: true);
    final other = Directory('${storage.path}/owner/things/other-v1')
      ..createSync();
    await pack(_bundle()).open();
    expect(old.parent.existsSync(), isFalse);
    expect(other.existsSync(), isTrue);
  });

  test('the licence entry has the title and the texts in order', () async {
    final entry = (await pack(_bundle()).licence())!;
    expect(entry.packages, ['The thing (thing)']);
    expect(
        entry.paragraphs.map((p) => p.text), ['Credits', 'Apache License 2.0']);
  });
}
