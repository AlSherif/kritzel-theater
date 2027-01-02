// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'pinned_assets.dart';

/// One pack of pinned files ([PinnedAssets]) and where its copies go: an own voice, the cut-out
/// model, the image check's model (plan app-size). What the files mean is the owner's business.
///
/// Where a pack's files must be copied (Android), they go once per version into
/// `<app support>/<folder>/<id>-v<version>/`; the copies of its other versions are deleted.
final class PinnedPack {
  PinnedPack({
    required PinnedAssets assets,
    required this.id,
    required this.version,
    required List<String> files,
    required this.folder,
    required this.licenceTitle,
    required List<String> licenceFiles,
    Future<Directory> Function()? storage,
  })  : _assets = assets,
        files = List.unmodifiable(files),
        licenceFiles = List.unmodifiable(licenceFiles),
        _storage = storage ?? getApplicationSupportDirectory;

  final PinnedAssets _assets;
  final Future<Directory> Function() _storage;

  /// The pack's folder below [PinnedAssets.root] and its name in the lock.
  final String id;

  /// Changes when the pack's files change (a new lock entry).
  final int version;

  /// The files the owner opens, by name.
  final List<String> files;

  /// Where copies go, below the app support folder, e.g. `drawings/cut-out-model`: the owner's
  /// own folder (ADR-0004).
  final String folder;

  /// The entry's name on the licence page.
  final String licenceTitle;

  /// The texts for the licence page, next to the files, in this order.
  final List<String> licenceFiles;

  Future<Map<String, String>?>? _opening;

  /// Whether the pack is in this build. Cheap: nothing is read or copied.
  Future<bool> present() => _assets.inBuild(id, files);

  /// The files' paths by name, or null: not in the build, no space, or damaged. Calls that overlap
  /// share one run, and a success is kept. A failure is tried again at the next call (e.g. after
  /// storage was freed); a file that doesn't match its lock is not: that answer holds for this app
  /// run, so a large file isn't read and hashed again and again.
  Future<Map<String, String>?> open() => _opening ??= _open();

  Future<Map<String, String>?> _open() async {
    try {
      if (await present()) {
        final target =
            Directory('${(await _storage()).path}/$folder/$id-v$version');
        final paths = await _assets.open(id, files, target);
        if (paths != null) return paths;
      }
    } on PinnedFileMismatch {
      return null;
    } on Object {
      // No space or no access: tried again at the next call.
    }
    _opening = null;
    return null;
  }

  /// The entry for Flutter's licence page (the texts of [licenceFiles]), or null when the pack
  /// isn't in the build.
  Future<LicenseEntry?> licence() async {
    if (!await present()) return null;
    final texts = await _assets.texts(id, licenceFiles);
    if (texts.isEmpty) return null;
    return LicenseEntryWithLineBreaks([licenceTitle], texts.join('\n\n'));
  }
}
