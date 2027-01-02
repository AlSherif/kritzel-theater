// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/pinned_assets.dart';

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

const _root = 'assets/things';
const _lock = '$_root/things.lock.json';

Map<String, List<int>> _files(
    {int version = 1, List<int>? lockedModel, bool withNotice = true}) {
  final model = utf8.encode('model bytes');
  final locked = lockedModel ?? model;
  return {
    '$_root/pack/model.onnx': model,
    '$_root/pack/credits.txt': utf8.encode('Credits'),
    if (withNotice) '$_root/pack/NOTICE': utf8.encode('Notice'),
    _lock: utf8.encode(jsonEncode({
      'version': version,
      'packs': {
        'pack': {
          'files': [
            {
              'path': 'model.onnx',
              'size': locked.length,
              'sha256': sha256.convert(locked).toString(),
              'license': 'Apache-2.0',
            },
          ],
        },
      },
    })),
  };
}

void main() {
  late Directory storage;
  setUp(() => storage = Directory.systemTemp.createTempSync('pinned'));
  tearDown(() => storage.deleteSync(recursive: true));

  PinnedAssets assets(Map<String, List<int>> files,
          {Directory? Function()? inPlace}) =>
      PinnedAssets(
          root: _root,
          lockAsset: _lock,
          bundle: _Bundle(files),
          bundledFiles: inPlace ?? () => null);

  test('tells which files are in the build', () async {
    final a = assets(_files());
    expect(await a.inBuild('pack', ['model.onnx']), isTrue);
    expect(await a.inBuild('pack', ['model.onnx', 'other.onnx']), isFalse);
    expect(await a.inBuild('pack', const []), isFalse);
  });

  test(
      'copies a file once, checked against the lock, and deletes other versions',
      () async {
    final old = Directory('${storage.path}/pack-v1')..createSync();
    final target = Directory('${storage.path}/pack-v2');
    final paths = await assets(_files()).open('pack', ['model.onnx'], target);
    expect(paths, {'model.onnx': '${target.path}/model.onnx'});
    expect(File(paths!['model.onnx']!).readAsStringSync(), 'model bytes');
    expect(old.existsSync(), isFalse);
    expect(await assets(_files()).open('pack', ['unknown'], target), isNull,
        reason: 'not in the lock');
  });

  test('a file that does not match its lock is not copied', () async {
    final target = Directory('${storage.path}/pack-v1');
    await expectLater(
        assets(_files(lockedModel: utf8.encode('other bytes')))
            .open('pack', ['model.onnx'], target),
        throwsA(isA<PinnedFileMismatch>()));
    expect(File('${target.path}/model.onnx').existsSync(), isFalse);
  });

  test('other versions make room before the copy, also when it then fails',
      () async {
    final old = Directory('${storage.path}/pack-v1')..createSync();
    // A file where the new folder belongs: the copy can't be written.
    final target = File('${storage.path}/pack-v2')..createSync();
    await expectLater(
        assets(_files()).open('pack', ['model.onnx'], Directory(target.path)),
        throwsA(isA<FileSystemException>()));
    expect(old.existsSync(), isFalse);
  });

  test('a lock of an unknown version is refused', () async {
    await expectLater(
        assets(_files(version: 2))
            .open('pack', ['model.onnx'], Directory(storage.path)),
        throwsFormatException);
  });

  test('files lying in the app bundle are used where they are (iOS)', () async {
    final bundled = Directory('${storage.path}/bundle');
    File('${bundled.path}/$_root/pack/model.onnx')
      ..createSync(recursive: true)
      ..writeAsStringSync('model bytes');
    final paths = await assets(_files(), inPlace: () => bundled)
        .open('pack', ['model.onnx'], Directory('${storage.path}/pack-v1'));
    expect(paths!['model.onnx'], '${bundled.path}/$_root/pack/model.onnx');
  });

  test('texts skip what is missing', () async {
    expect(
        await assets(_files(withNotice: false))
            .texts('pack', ['credits.txt', 'NOTICE']),
        ['Credits']);
  });
}
