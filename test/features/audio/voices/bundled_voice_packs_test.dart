// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/audio/voices/data/bundled_voice_packs.dart';

/// An asset bundle with [files] (asset key → bytes) and their manifest; counts the loads.
class FakeBundle extends AssetBundle {
  FakeBundle(this.files);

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
}

const _de = 'assets/voices/de-thorsten-medium';
const _names = [
  'de_DE-thorsten-medium.onnx',
  'de_DE-thorsten-medium.onnx.json',
  'apptor-g2p-de.onnx',
  'apptor-g2p-de.json',
];

/// The German pack's files with a lock that matches them (unless [lockFor] says otherwise).
Map<String, List<int>> germanPack({List<int>? Function(String name)? lockFor}) {
  final files = {
    for (final name in _names) '$_de/$name': utf8.encode('bytes of $name'),
    '$_de/credits.txt': utf8.encode('Thorsten-Voice, CC0'),
    '$_de/LICENSE-apptor-tiny-tts': utf8.encode('Apache License 2.0'),
  };
  final lock = {
    'version': 1,
    'packs': {
      'de-thorsten-medium': {
        'files': [
          for (final name in _names)
            () {
              final bytes = lockFor?.call(name) ?? files['$_de/$name']!;
              return {
                'path': name,
                'size': bytes.length,
                'sha256': sha256.convert(bytes).toString(),
              };
            }(),
        ],
      },
    },
  };
  return {
    ...files,
    'assets/voices/voices.lock.json': utf8.encode(jsonEncode(lock))
  };
}

void main() {
  late Directory storage;

  setUp(() => storage = Directory.systemTemp.createTempSync('packs'));
  tearDown(() => storage.deleteSync(recursive: true));

  BundledVoicePacks packs(FakeBundle bundle, {Directory? inPlace}) =>
      BundledVoicePacks(
        bundle: bundle,
        storage: () async => storage,
        bundledFiles: () => inPlace,
      );

  test('a build without the voice files has no packs', () async {
    final bundle = FakeBundle({'$_de/credits.txt': utf8.encode('x')});
    expect(await packs(bundle).packs(), isEmpty);
  });

  test('a present pack is copied once, checked, and its paths opened',
      () async {
    final bundle = FakeBundle(germanPack());
    final voicePacks = packs(bundle);
    final pack = (await voicePacks.packs()).single;
    expect(pack.id, 'de-thorsten-medium');

    final files = (await voicePacks.files(pack))!;
    final folder = '${storage.path}/theater/voice-packs/de-thorsten-medium-v1';
    expect(files.model, '$folder/de_DE-thorsten-medium.onnx');
    expect(files.phonemizer['g2p'], '$folder/apptor-g2p-de.onnx');
    expect(File(files.config).readAsStringSync(),
        'bytes of de_DE-thorsten-medium.onnx.json');
    expect(Directory(folder).listSync().where((f) => f.path.endsWith('.part')),
        isEmpty);

    // A new app start: the copies are reused, nothing is loaded again.
    final again = FakeBundle(germanPack());
    await packs(again).files(pack);
    expect(again.loads.where((k) => k.endsWith('.onnx')), isEmpty);
  });

  test('a file that does not match its lock is not used', () async {
    final bundle = FakeBundle(germanPack(
        lockFor: (name) => name == 'apptor-g2p-de.onnx'
            ? utf8.encode('other bytes!!!!!!!!')
            : null));
    final voicePacks = packs(bundle);
    final pack = (await voicePacks.packs()).single;
    expect(await voicePacks.files(pack), isNull);
  });

  test('older versions of a pack are deleted', () async {
    final old =
        Directory('${storage.path}/theater/voice-packs/de-thorsten-medium-v0')
          ..createSync(recursive: true);
    final other = Directory('${storage.path}/theater/voice-packs/en-x-v1')
      ..createSync(recursive: true);
    final voicePacks = packs(FakeBundle(germanPack()));
    await voicePacks.files((await voicePacks.packs()).single);
    expect(old.existsSync(), isFalse);
    expect(other.existsSync(), isTrue);
  });

  test('files lying in the app bundle are used where they are (iOS)', () async {
    final bundle = FakeBundle(germanPack());
    final inPlace = Directory('${storage.path}/flutter_assets');
    for (final name in _names) {
      File('${inPlace.path}/$_de/$name')
        ..createSync(recursive: true)
        ..writeAsBytesSync(bundle.files['$_de/$name']!);
    }
    final voicePacks = packs(bundle, inPlace: inPlace);
    final files = (await voicePacks.files((await voicePacks.packs()).single))!;
    expect(files.model, '${inPlace.path}/$_de/de_DE-thorsten-medium.onnx');
    expect(bundle.loads.where((k) => k.endsWith('.onnx')), isEmpty);
  });

  test('the licence page gets each present pack\'s credits', () async {
    final bundle = FakeBundle(germanPack());
    LicenseRegistry.reset();
    addTearDown(LicenseRegistry.reset);
    packs(bundle).registerLicences();
    final entries = await LicenseRegistry.licenses.toList();
    final voice =
        entries.singleWhere((e) => e.packages.single.contains('Thorsten'));
    final text = voice.paragraphs.map((p) => p.text).join('\n');
    expect(text, contains('Thorsten-Voice, CC0'));
    expect(text, contains('Apache License 2.0'));
  });
}
