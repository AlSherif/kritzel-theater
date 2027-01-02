// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../../core/pinned_assets.dart';
import '../../../../core/pinned_pack.dart';
import '../domain/voice_packs.dart';

/// The app's own voices bundled in the build (`assets/voices/<pack>/`, fetched at build time by
/// `scripts/fetch_assets.py`, ADR-0021), opened through the shared [PinnedPack] (plans
/// cut-out-fix and app-size). A build without the files has no packs: the shows speak with the system voice.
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
  }) {
    final assets = PinnedAssets(
      root: 'assets/voices',
      lockAsset: 'assets/voices/voices.lock.json',
      bundle: bundle,
      bundledFiles: bundledFiles,
    );
    for (final pack in all) {
      _packs[pack.id] = PinnedPack(
        assets: assets,
        id: pack.id,
        version: pack.version,
        files: _names(pack.id),
        folder: 'theater/voice-packs',
        licenceTitle: '${pack.label} (${pack.id})',
        licenceFiles: ['credits.txt', ...?_licenceFiles[pack.id]],
        storage: storage,
      );
    }
  }

  final _packs = <String, PinnedPack>{};

  /// The packs the app knows; [VoicePack.version] changes when a pack's files change.
  static const all = [
    VoicePack(
      id: 'de-thorsten-medium',
      language: 'de-DE',
      label: 'Thorsten',
      credits: 'Thorsten-Voice (CC0) · Piper · apptor-g2p-de',
      version: 2,
    ),
    VoicePack(
      id: 'en-hifi-tts-92-medium',
      language: 'en-US',
      label: 'Cori',
      credits: 'Cori Samuel, Hi-Fi TTS (NVIDIA, CC BY 4.0) · Piper · CMUdict · '
          'northlight G2P',
      version: 2,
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

  static List<String> _names(String pack) {
    final names = _files[pack];
    if (names == null) return const [];
    return [names.model, names.config, ...names.phonemizer.values];
  }

  @override
  Future<List<VoicePack>> packs() async => [
        for (final pack in all)
          if (await _packs[pack.id]!.present()) pack,
      ];

  @override
  Future<VoicePackFiles?> files(VoicePack pack) async {
    final names = _files[pack.id];
    final paths = await _packs[pack.id]?.open();
    if (names == null || paths == null) return null;
    return VoicePackFiles(
      model: paths[names.model]!,
      config: paths[names.config]!,
      phonemizer: names.phonemizer.map((role, f) => MapEntry(role, paths[f]!)),
    );
  }

  /// Adds each present pack's credits and licence texts to Flutter's licence page (read only when
  /// the page opens). CC BY 4.0 needs the attribution (plan own-neural-voice decision 12).
  @override
  void registerLicences() => LicenseRegistry.addLicense(() async* {
        for (final pack in _packs.values) {
          final entry = await pack.licence();
          if (entry != null) yield entry;
        }
      });
}
