// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../../core/pinned_assets.dart';
import '../../../../core/pinned_pack.dart';

/// The image check's model file bundled in the build (`assets/image_check/<pack>/`, fetched at
/// build time by `scripts/fetch_assets.py` from the Hugging Face export at a pinned revision,
/// pinned by `assets/image_check/image_check.lock.json`; plan image-check). A build without it
/// has no model: the check reads as not available.
///
/// Opened through the shared [PinnedPack]: on iOS in the app bundle, elsewhere copied once per
/// version into `<app support>/drawings/image-check-model/<pack>-v<version>/` (the module's own
/// folder, ADR-0004), checked by size and SHA-256. This is the only file of the part that writes
/// to storage, and it writes only the model.
class BundledImageCheckModel {
  BundledImageCheckModel({
    AssetBundle? bundle,
    Future<Directory> Function()? storage,
    Directory? Function()? bundledFiles,
  }) : _pack = PinnedPack(
          assets: PinnedAssets(
            root: 'assets/image_check',
            lockAsset: lockAsset,
            bundle: bundle,
            bundledFiles: bundledFiles,
          ),
          id: pack,
          version: version,
          files: const [model],
          folder: 'drawings/image-check-model',
          licenceTitle: 'nsfw-image-detection-384 ($pack)',
          licenceFiles: licenceFiles,
          storage: storage,
        );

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

  final PinnedPack _pack;

  /// The model's file as a path to open, or null when it is not in this build or can't be used
  /// ([PinnedPack.open]).
  Future<String?> file() async => (await _pack.open())?[model];

  /// The model's entry for Flutter's licence page (its credits, the Apache-2.0 text and the
  /// export's notices), or null when the model is not in the build.
  Future<LicenseEntry?> licence() => _pack.licence();

  /// Adds [licence] to Flutter's licence page (read only when the page opens).
  void registerLicence() => LicenseRegistry.addLicense(() async* {
        final entry = await licence();
        if (entry != null) yield entry;
      });
}
