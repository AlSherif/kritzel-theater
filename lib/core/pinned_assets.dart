// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';

/// Files bundled as Flutter assets and pinned by a lock file (schema version 1: `packs.<id>.files[]`
/// with `path`, `url`, `sha256`, `size` and `license`), fetched at build time by
/// `scripts/fetch_assets.py` and not committed: the own voices (ADR-0021) and the cut-out model
/// (ADR-0025). A build without a pack's files doesn't have the pack.
///
/// ONNX Runtime opens models by file path. On iOS the bundled files are read where they are (the
/// app bundle holds them as plain files); elsewhere (Android keeps assets inside the APK) a pack's
/// files are copied once into a folder the caller names, each checked against the size and
/// SHA-256 of the bundled lock before it is used; the copies of the pack's other versions (sibling
/// folders `<pack>-v<n>`) are deleted. Technical only: what a pack holds is the caller's.
class PinnedAssets {
  PinnedAssets({
    required this.root,
    required this.lockAsset,
    AssetBundle? bundle,
    Directory? Function()? bundledFiles,
  })  : _bundle = bundle ?? rootBundle,
        _bundledFiles = bundledFiles ?? iosBundledFiles;

  /// The asset folder holding one folder per pack, e.g. `assets/voices`.
  final String root;

  /// The lock file's asset key.
  final String lockAsset;

  final AssetBundle _bundle;
  final Directory? Function() _bundledFiles;
  Future<Set<String>>? _assets;
  Future<Map<String, Map<String, PinnedFile>>>? _lock;

  /// The asset key of [file] in [pack].
  String asset(String pack, String file) => '$root/$pack/$file';

  /// Whether every one of [files] of [pack] is in this build (the asset manifest lists it).
  Future<bool> inBuild(String pack, Iterable<String> files) async {
    final assets = await _bundledAssets();
    final names = files.toList();
    return names.isNotEmpty &&
        names.every((f) => assets.contains(asset(pack, f)));
  }

  /// [files] of [pack] as paths to open, by name: in the app bundle where they lie there as files,
  /// else checked copies in [target] (a folder `<pack>-v<version>`, created when needed). Null
  /// when the lock doesn't list one of them. Throws [PinnedFileMismatch] when a file doesn't match
  /// its lock (it is not copied), something else when one can't be read or written.
  Future<Map<String, String>?> open(
      String pack, Iterable<String> files, Directory target) async {
    final lock = (await readLock())[pack] ?? const {};
    final inPlace = _bundledFiles();
    // First, not last: nothing opens another version any more, and the new copies may need its
    // space.
    await _deleteOtherVersions(target);
    final paths = <String, String>{};
    for (final name in files) {
      final locked = lock[name];
      if (locked == null) return null;
      paths[name] = await _local(pack, name, locked, inPlace, target);
    }
    return paths;
  }

  /// The texts of [files] of [pack] (licences, credits), skipping those that can't be read.
  Future<List<String>> texts(String pack, Iterable<String> files) async {
    final texts = <String>[];
    for (final file in files) {
      try {
        texts.add(await _bundle.loadString(asset(pack, file), cache: false));
      } on Object {
        // A missing file leaves only that text out.
      }
    }
    return texts;
  }

  /// The lock, by pack and file name.
  Future<Map<String, Map<String, PinnedFile>>> readLock() =>
      _lock ??= () async {
        final json = jsonDecode(await _bundle.loadString(lockAsset))
            as Map<String, Object?>;
        if (json['version'] != 1) {
          throw FormatException('unknown lock version ${json['version']}');
        }
        final packs = json['packs'] as Map<String, Object?>;
        return {
          for (final MapEntry(:key, :value) in packs.entries)
            key: {
              for (final file
                  in ((value as Map<String, Object?>)['files'] as List<Object?>)
                      .cast<Map<String, Object?>>())
                file['path'] as String: PinnedFile(
                  (file['size'] as num).toInt(),
                  file['sha256'] as String,
                ),
            },
        };
      }();

  /// The path of one file: in the app bundle where it lies there as a file, else a checked copy.
  Future<String> _local(String pack, String name, PinnedFile locked,
      Directory? inPlace, Directory target) async {
    if (inPlace != null) {
      final bundled = File('${inPlace.path}/${asset(pack, name)}');
      if (bundled.existsSync() && bundled.lengthSync() == locked.size) {
        return bundled.path;
      }
    }
    final copy = File('${target.path}/$name');
    if (copy.existsSync() && copy.lengthSync() == locked.size) return copy.path;
    final bytes = (await _bundle.load(asset(pack, name))).buffer.asUint8List();
    if (bytes.length != locked.size ||
        await Isolate.run(() => sha256.convert(bytes).toString()) !=
            locked.sha256) {
      throw PinnedFileMismatch(asset(pack, name));
    }
    target.createSync(recursive: true);
    final part = File('${copy.path}.part');
    await part.writeAsBytes(bytes, flush: true);
    await part.rename(copy.path);
    return copy.path;
  }

  /// Deletes the copies of the pack's other versions (and stray partial copies).
  Future<void> _deleteOtherVersions(Directory current) async {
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
          // Tried again on the next open.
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
}

/// A bundled file whose size or SHA-256 isn't the one in its lock: the build is damaged, so trying
/// again doesn't help (unlike a full storage).
final class PinnedFileMismatch implements Exception {
  const PinnedFileMismatch(this.asset);

  /// The file's asset key.
  final String asset;

  @override
  String toString() => 'pinned file does not match its lock: $asset';
}

/// One file's size and SHA-256 in a lock.
final class PinnedFile {
  const PinnedFile(this.size, this.sha256);

  final int size;
  final String sha256;
}

/// Where an iOS app keeps its Flutter assets as plain files (`Runner.app/Frameworks/
/// App.framework/flutter_assets/`); null elsewhere (Android keeps them inside the APK).
Directory? iosBundledFiles() {
  if (!Platform.isIOS) return null;
  final app = File(Platform.resolvedExecutable).parent;
  final assets =
      Directory('${app.path}/Frameworks/App.framework/flutter_assets');
  return assets.existsSync() ? assets : null;
}
