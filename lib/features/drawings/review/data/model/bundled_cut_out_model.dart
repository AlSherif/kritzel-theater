// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../../../core/pinned_assets.dart';
import '../../../../../core/pinned_pack.dart';

/// The cut-out model's files bundled in the build (`assets/cut_out/<pack>/`, fetched at build
/// time by `scripts/fetch_assets.py` from the repository's release `half-precision-models-v1`, pinned by
/// `assets/cut_out/cut_out.lock.json`; plan cut-out-fix, ADR-0025). A build without them has no
/// model: the cut assist cuts with the boxes alone.
///
/// Opened through the shared [PinnedPack]: on iOS in the app bundle, elsewhere copied once per
/// version into `<app support>/drawings/cut-out-model/<pack>-v<version>/` (the module's own
/// folder, ADR-0004), checked by size and SHA-256.
class BundledCutOutModel {
  BundledCutOutModel({
    AssetBundle? bundle,
    Future<Directory> Function()? storage,
    Directory? Function()? bundledFiles,
  }) : _pack = PinnedPack(
          assets: PinnedAssets(
            root: 'assets/cut_out',
            lockAsset: lockAsset,
            bundle: bundle,
            bundledFiles: bundledFiles,
          ),
          id: pack,
          version: version,
          files: const [encoder, decoder],
          folder: 'drawings/cut-out-model',
          licenceTitle: 'EfficientSAM-S ($pack)',
          licenceFiles: licenceFiles,
          storage: storage,
        );

  /// EfficientSAM-S (Apache-2.0), the authors' ONNX export at half precision (plan
  /// app-size).
  static const pack = 'efficientsam-s';

  /// Changes when the pack's files change (a new release tag and lock entry).
  static const version = 2;

  static const encoder = 'efficientsam_s_encoder.onnx';
  static const decoder = 'efficientsam_s_decoder.onnx';

  /// The texts for the licence page, next to the model.
  static const licenceFiles = [
    'credits.txt',
    'LICENSE-efficientsam',
    'NOTICE-efficientsam',
  ];

  static const lockAsset = 'assets/cut_out/cut_out.lock.json';

  final PinnedPack _pack;

  /// The model's files as paths to open, or null when they are not in this build or can't be used
  /// ([PinnedPack.open]).
  Future<({String encoder, String decoder})?> files() async {
    final paths = await _pack.open();
    if (paths == null) return null;
    return (encoder: paths[encoder]!, decoder: paths[decoder]!);
  }

  /// Adds the model's credits, licence (Apache-2.0) and notice to Flutter's licence page when it
  /// is in the build (read only when the page opens).
  void registerLicence() => LicenseRegistry.addLicense(() async* {
        final entry = await _pack.licence();
        if (entry != null) yield entry;
      });
}
