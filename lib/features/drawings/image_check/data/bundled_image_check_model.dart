// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../../../../core/pinned_assets.dart';

/// The image check's model file bundled in the build (`assets/image_check/<pack>/`, fetched at
/// build time by `scripts/fetch_assets.py` from the Hugging Face export at a pinned revision,
/// pinned by `assets/image_check/image_check.lock.json`; plan image-check). A build without it
/// has no model: the check reads as not available.
///
/// Opened through the shared [PinnedAssets]: on iOS in the app bundle, elsewhere copied once per
/// version into `<app support>/drawings/image-check-model/<pack>-v<version>/` (the module's own
/// folder, ADR-0004), checked by size and SHA-256. This is the only file of the part that writes
/// to storage, and it writes only the model.
class BundledImageCheckModel {
  BundledImageCheckModel({
    AssetBundle? bundle,
    Future<Directory> Function()? storage,
    Directory? Function()? bundledFiles,
  })  : _assets = PinnedAssets(
          root: 'assets/image_check',
          lockAsset: lockAsset,
          bundle: bundle,
          bundledFiles: bundledFiles,
        ),
        _storage = storage ?? getApplicationSupportDirectory;

  /// Marqo nsfw-image-detection-384 (Apache-2.0), KanariKanaru's ONNX export at half
  /// precision (plan app-size).
  static const pack = 'marqo-nsfw-384';

  /// Changes when the pack's files change (a new lock entry).
  static const version = 2;

  static const model = 'model.onnx';

  /// The texts for the licence page, next to the model.
  static const licenceFiles = [
    'credits.txt',
    'LICENSE-APACHE-2.0.txt',
    'MODEL_NOTICES.md',
  ];

  static const lockAsset = 'assets/image_check/image_check.lock.json';

  final PinnedAssets _assets;
  final Future<Directory> Function() _storage;
  Future<String?>? _opened;

  /// The model's file as a path to open, or null when it is not in this build or doesn't check
  /// out. Asked once per app run.
  Future<String?> file() => _opened ??= _open();

  Future<String?> _open() async {
    try {
      if (!await _assets.inBuild(pack, const [model])) return null;
      final target = Directory(
          '${(await _storage()).path}/drawings/image-check-model/$pack-v$version');
      final paths = await _assets.open(pack, const [model], target);
      return paths?[model];
    } on Object {
      return null;
    }
  }

  /// The model's entry for Flutter's licence page (its credits, the Apache-2.0 text and the
  /// export's notices), or null when the model is not in the build.
  Future<LicenseEntry?> licence() async {
    if (!await _assets.inBuild(pack, const [model])) return null;
    final texts = await _assets.texts(pack, licenceFiles);
    if (texts.isEmpty) return null;
    return LicenseEntryWithLineBreaks(
        ['nsfw-image-detection-384 ($pack)'], texts.join('\n\n'));
  }

  /// Adds [licence] to Flutter's licence page (read only when the page opens).
  void registerLicence() {
    LicenseRegistry.addLicense(() async* {
      final entry = await licence();
      if (entry != null) yield entry;
    });
  }
}
