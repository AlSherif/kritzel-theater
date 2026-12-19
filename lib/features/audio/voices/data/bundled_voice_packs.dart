// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../domain/voice_packs.dart';

/// The app's own voices bundled in the build (`assets/voices/<pack>/`, fetched at build time by
/// `scripts/fetch_voices.py`, ADR-0021). A build without the files has no packs: the shows speak
/// with the system voice.
///
/// ONNX Runtime opens models by file path. On iOS the bundled files are read where they are (the
/// app bundle holds them as plain files); elsewhere (Android keeps assets inside the APK) a pack
/// is copied once per pack version into `<app support>/theater/voice-packs/<pack>-v<version>/`,
/// each file checked against the size and SHA-256 of the bundled lock file
/// (`assets/voices/voices.lock.json`) before it is used; older versions of the pack are deleted
/// (owner, 2026-12-19: the one-time copy is the accepted cost of the runtime).
class BundledVoicePacks implements VoicePacks {
  BundledVoicePacks({
    AssetBundle? bundle,
    Future<Directory> Function()? storage,
    Directory? Function()? bundledFiles,
  })  : _bundle = bundle ?? rootBundle,
        _storage = storage ?? _defaultStorage,
        _bundledFiles = bundledFiles ?? _iosBundledFiles;

  final AssetBundle _bundle;
  final Future<Directory> Function() _storage;
  final Directory? Function() _bundledFiles;
  Future<Set<String>>? _assets;
  Future<Map<String, Map<String, _Locked>>>? _lock;
  final _unpacked = <String, Future<VoicePackFiles?>>{};

  /// The packs the app knows; [VoicePack.version] changes when a pack's files change.
  static const all = [
    VoicePack(
      id: 'de-thorsten-medium',
      language: 'de-DE',
      label: 'Thorsten',
      credits: 'Thorsten-Voice (CC0) · Piper · apptor-g2p-de',
      version: 1,
    ),
    VoicePack(
      id: 'en-hifi-tts-92-medium',
      language: 'en-US',
      label: 'Cori',
      credits: 'Cori Samuel, Hi-Fi TTS (NVIDIA, CC BY 4.0) · Piper · CMUdict · '
          'northlight G2P',
      version: 1,
    ),
  ];

  static const _files = {
    'de-thorsten-medium': (
      model: 'de_DE-thorsten-medium.onnx',
      config: 'de_DE-thorsten-medium.onnx.json',
      phonemizer: {
        'g2p': 'apptor-g2p-de.onnx',
        'g2pConfig': 'apptor-g2p-de.json',
      },
    ),
    'en-hifi-tts-92-medium': (
      model: 'en_US-hifi_tts_92-medium.onnx',
      config: 'en_US-hifi_tts_92-medium.onnx.json',
      phonemizer: {
        'lexicon': 'cmudict.dict',
        'g2pEncoder': 'g2p_encoder_int8.onnx',
        'g2pDecoder': 'g2p_decoder_int8.onnx',
        'g2pTokenizer': 'g2p_tokenizer.json',
      },
    ),
  };

  /// The licence texts that ship with each pack, next to its `credits.txt`.
  static const _licenceFiles = {
    'de-thorsten-medium': ['LICENSE-apptor-tiny-tts'],
    'en-hifi-tts-92-medium': [
      'LICENSE-cmudict',
      'LICENSE-northlight-g2p',
      'NOTICE-northlight-g2p',
    ],
  };

  static const _lockAsset = 'assets/voices/voices.lock.json';

  static String _asset(String pack, String file) => 'assets/voices/$pack/$file';

  static List<String> _names(String pack) {
    final names = _files[pack];
    if (names == null) return const [];
    return [names.model, names.config, ...names.phonemizer.values];
  }

  @override
  Future<List<VoicePack>> packs() async {
    final assets = await _bundledAssets();
    return [
      for (final pack in all)
        if (_names(pack.id).isNotEmpty &&
            _names(pack.id).every((f) => assets.contains(_asset(pack.id, f))))
          pack,
    ];
  }

  @override
  Future<VoicePackFiles?> files(VoicePack pack) {
    final pending = _unpacked[pack.id] ??= _unpack(pack);
    // A failed unpack is tried again next time (e.g. after storage was freed).
    pending.then((files) {
      if (files == null) _unpacked.remove(pack.id);
    }).ignore();
    return pending;
  }

  Future<VoicePackFiles?> _unpack(VoicePack pack) async {
    final names = _files[pack.id];
    if (names == null || !(await packs()).any((p) => p.id == pack.id)) {
      return null;
    }
    try {
      final lock = (await _readLock())[pack.id] ?? const {};
      final inPlace = _bundledFiles();
      final target = Directory(
          '${(await _storage()).path}/theater/voice-packs/${pack.id}-v${pack.version}');
      final paths = <String, String>{};
      for (final name in _names(pack.id)) {
        final locked = lock[name];
        if (locked == null) return null;
        paths[name] = await _local(pack, name, locked, inPlace, target);
      }
      await _deleteOlderVersions(target);
      return VoicePackFiles(
        model: paths[names.model]!,
        config: paths[names.config]!,
        phonemizer:
            names.phonemizer.map((role, f) => MapEntry(role, paths[f]!)),
      );
    } on Object {
      return null;
    }
  }

  /// The path of one file: in the app bundle where it lies there as a file, else a checked copy.
  Future<String> _local(VoicePack pack, String name, _Locked locked,
      Directory? inPlace, Directory target) async {
    if (inPlace != null) {
      final bundled = File('${inPlace.path}/${_asset(pack.id, name)}');
      if (bundled.existsSync() && bundled.lengthSync() == locked.size) {
        return bundled.path;
      }
    }
    final copy = File('${target.path}/$name');
    if (copy.existsSync() && copy.lengthSync() == locked.size) return copy.path;
    final bytes =
        (await _bundle.load(_asset(pack.id, name))).buffer.asUint8List();
    if (bytes.length != locked.size ||
        await Isolate.run(() => sha256.convert(bytes).toString()) !=
            locked.sha256) {
      throw StateError('voice pack file does not match its lock: $name');
    }
    target.createSync(recursive: true);
    final part = File('${copy.path}.part');
    await part.writeAsBytes(bytes, flush: true);
    await part.rename(copy.path);
    return copy.path;
  }

  /// Deletes the copies of the pack's other versions (and stray partial copies).
  Future<void> _deleteOlderVersions(Directory current) async {
    final parent = current.parent;
    if (!parent.existsSync()) return;
    final pack =
        current.path.split('/').last.replaceFirst(RegExp(r'-v\d+$'), '');
    for (final entity in parent.listSync()) {
      final name = entity.path.split('/').last;
      if (entity is Directory &&
          entity.path != current.path &&
          RegExp('^${RegExp.escape(pack)}-v\\d+\$').hasMatch(name)) {
        try {
          entity.deleteSync(recursive: true);
        } on FileSystemException {
          // Tried again on the next unpack.
        }
      }
    }
  }

  Future<Set<String>> _bundledAssets() => _assets ??= () async {
        try {
          final manifest = await AssetManifest.loadFromAssetBundle(_bundle);
          return manifest.listAssets().toSet();
        } on Object {
          return <String>{};
        }
      }();

  Future<Map<String, Map<String, _Locked>>> _readLock() => _lock ??= () async {
        final json = jsonDecode(await _bundle.loadString(_lockAsset))
            as Map<String, Object?>;
        final packs = json['packs'] as Map<String, Object?>;
        return {
          for (final MapEntry(:key, :value) in packs.entries)
            key: {
              for (final file
                  in ((value as Map<String, Object?>)['files'] as List<Object?>)
                      .cast<Map<String, Object?>>())
                file['path'] as String: _Locked(
                  (file['size'] as num).toInt(),
                  file['sha256'] as String,
                ),
            },
        };
      }();

  /// Adds each present pack's credits and licence texts to Flutter's licence page (read only when
  /// the page opens). CC BY 4.0 needs the attribution (plan own-neural-voice decision 12).
  @override
  void registerLicences() {
    LicenseRegistry.addLicense(() async* {
      for (final pack in await packs()) {
        final texts = <String>[];
        for (final file in ['credits.txt', ...?_licenceFiles[pack.id]]) {
          try {
            texts.add(
                await _bundle.loadString(_asset(pack.id, file), cache: false));
          } on Object {
            // A missing licence file leaves only that text out.
          }
        }
        if (texts.isEmpty) continue;
        yield LicenseEntryWithLineBreaks(
            ['${pack.label} (${pack.id})'], texts.join('\n\n'));
      }
    });
  }
}

final class _Locked {
  const _Locked(this.size, this.sha256);

  final int size;
  final String sha256;
}

Future<Directory> _defaultStorage() => getApplicationSupportDirectory();

/// Where an iOS app keeps its Flutter assets as plain files (`Runner.app/Frameworks/
/// App.framework/flutter_assets/`); null elsewhere (Android keeps them inside the APK).
Directory? _iosBundledFiles() {
  if (!Platform.isIOS) return null;
  final app = File(Platform.resolvedExecutable).parent;
  final assets =
      Directory('${app.path}/Frameworks/App.framework/flutter_assets');
  return assets.existsSync() ? assets : null;
}
