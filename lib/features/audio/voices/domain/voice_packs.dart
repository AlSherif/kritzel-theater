// SPDX-License-Identifier: AGPL-3.0-or-later

/// One of the app's own voices (ADR-0021): a neural voice model with the phonemizer files it
/// needs, for one language. Voice packs are `audio` data; they ship in the build today (later
/// store downloads come as further adapters of [VoicePacks], wired in one place,
/// `voicePacksProvider`).
final class VoicePack {
  const VoicePack({
    required this.id,
    required this.language,
    required this.label,
    required this.credits,
    required this.version,
  });

  /// Stable id (e.g. "de-thorsten-medium"); the app voice's id is derived from it.
  final String id;

  /// BCP 47 tag of the voice (e.g. "de-DE").
  final String language;

  /// Display name of the voice (e.g. "Thorsten").
  final String label;

  /// One short credit line shown with the voice (the full texts are on the licences page).
  final String credits;

  /// Changes when the pack's files change, so rendered clips of an older pack are not reused.
  final int version;

  @override
  String toString() => 'VoicePack($id, $language, v$version)';
}

/// The files of a [VoicePack] on this device: the voice model, its config and the phonemizer
/// files, each as an absolute path the voice can open.
final class VoicePackFiles {
  const VoicePackFiles({
    required this.model,
    required this.config,
    required this.phonemizer,
  });

  /// The voice model (ONNX).
  final String model;

  /// The voice model's config (JSON: sample rate, phoneme ids, inference settings).
  final String config;

  /// The phonemizer's files by role (e.g. "g2p", "g2pConfig", "lexicon"), as the voice needs them.
  final Map<String, String> phonemizer;
}

/// The app's own voices on this device (port; the bundled adapter lives in `data/`).
abstract interface class VoicePacks {
  /// The voice packs whose files are on this device (cheap: nothing is read or copied).
  Future<List<VoicePack>> packs();

  /// The files of [pack], ready to open; the first call may unpack them (once per pack version).
  /// Null when they are missing or can't be unpacked: the system voice speaks instead.
  Future<VoicePackFiles?> files(VoicePack pack);

  /// Puts the packs' credits and licence texts on the app's licence page (read only when the page
  /// opens). Called once at start.
  void registerLicences();
}
