// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../../../../core/pinned_assets.dart';
import '../domain/voice_packs.dart';

/// The app's own voices bundled in the build (`assets/voices/<pack>/`, fetched at build time by
/// `scripts/fetch_assets.py`, ADR-0021), opened through the shared [PinnedAssets] (plan
/// cut-out-fix). A build without the files has no packs: the shows speak with the system voice.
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
  })  : _assets = PinnedAssets(
          root: 'assets/voices',
          lockAsset: _lockAsset,
          bundle: bundle,
          bundledFiles: bundledFiles,
        ),
        _storage = storage ?? _defaultStorage;

  final PinnedAssets _assets;
  final Future<Directory> Function() _storage;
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

  static List<String> _names(String pack) {
    final names = _files[pack];
    if (names == null) return const [];
    return [names.model, names.config, ...names.phonemizer.values];
  }

  @override
  Future<List<VoicePack>> packs() async => [
        for (final pack in all)
          if (await _assets.inBuild(pack.id, _names(pack.id))) pack,
      ];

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
      final paths = await _assets.open(
          pack.id,
          _names(pack.id),
          Directory(
              '${(await _storage()).path}/theater/voice-packs/${pack.id}-v${pack.version}'));
      if (paths == null) return null;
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

  /// Adds each present pack's credits and licence texts to Flutter's licence page (read only when
  /// the page opens). CC BY 4.0 needs the attribution (plan own-neural-voice decision 12).
  @override
  void registerLicences() {
    LicenseRegistry.addLicense(() async* {
      for (final pack in await packs()) {
        final texts = await _assets
            .texts(pack.id, ['credits.txt', ...?_licenceFiles[pack.id]]);
        if (texts.isEmpty) continue;
        yield LicenseEntryWithLineBreaks(
            ['${pack.label} (${pack.id})'], texts.join('\n\n'));
      }
    });
  }
}

Future<Directory> _defaultStorage() => getApplicationSupportDirectory();
