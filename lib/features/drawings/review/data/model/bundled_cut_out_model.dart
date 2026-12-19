// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../../../../../core/pinned_assets.dart';

/// The cut-out model's files bundled in the build (`assets/cut_out/<pack>/`, fetched at build
/// time by `scripts/fetch_assets.py` from the repository's release `cut-out-model-v1`, pinned by
/// `assets/cut_out/cut_out.lock.json`; plan cut-out-fix, ADR-0025). A build without them has no
/// model: the cut assist cuts with the boxes alone.
///
/// Opened through the shared [PinnedAssets]: on iOS in the app bundle, elsewhere copied once per
/// version into `<app support>/drawings/cut-out-model/<pack>-v<version>/` (the module's own
/// folder, ADR-0004), checked by size and SHA-256.
class BundledCutOutModel {
  BundledCutOutModel({
    AssetBundle? bundle,
    Future<Directory> Function()? storage,
    Directory? Function()? bundledFiles,
  })  : _assets = PinnedAssets(
          root: 'assets/cut_out',
          lockAsset: lockAsset,
          bundle: bundle,
          bundledFiles: bundledFiles,
        ),
        _storage = storage ?? getApplicationSupportDirectory;

  /// EfficientSAM-S (Apache-2.0), the authors' ONNX export.
  static const pack = 'efficientsam-s';

  /// Changes when the pack's files change (a new release tag and lock entry).
  static const version = 1;

  static const encoder = 'efficientsam_s_encoder.onnx';
  static const decoder = 'efficientsam_s_decoder.onnx';

  /// The texts for the licence page, next to the model.
  static const licenceFiles = [
    'credits.txt',
    'LICENSE-efficientsam',
    'NOTICE-efficientsam',
  ];

  static const lockAsset = 'assets/cut_out/cut_out.lock.json';

  final PinnedAssets _assets;
  final Future<Directory> Function() _storage;
  Future<({String encoder, String decoder})?>? _opened;

  /// The model's files as paths to open, or null when they are not in this build or don't check
  /// out (tried again on the next call).
  Future<({String encoder, String decoder})?> files() {
    final pending = _opened ??= _open();
    pending.then((files) {
      if (files == null) _opened = null;
    }).ignore();
    return pending;
  }

  Future<({String encoder, String decoder})?> _open() async {
    try {
      if (!await _assets.inBuild(pack, const [encoder, decoder])) return null;
      final target = Directory(
          '${(await _storage()).path}/drawings/cut-out-model/$pack-v$version');
      final paths = await _assets.open(pack, const [encoder, decoder], target);
      if (paths == null) return null;
      return (encoder: paths[encoder]!, decoder: paths[decoder]!);
    } on Object {
      return null;
    }
  }

  /// Adds the model's credits, licence (Apache-2.0) and notice to Flutter's licence page when it
  /// is in the build (read only when the page opens).
  void registerLicence() {
    LicenseRegistry.addLicense(() async* {
      if (!await _assets.inBuild(pack, const [encoder, decoder])) return;
      final texts = await _assets.texts(pack, licenceFiles);
      if (texts.isEmpty) return;
      yield LicenseEntryWithLineBreaks(
          ['EfficientSAM-S ($pack)'], texts.join('\n\n'));
    });
  }
}
