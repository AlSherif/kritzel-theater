// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_tts/flutter_tts.dart';

import '../domain/voice_choice.dart';

/// The text-to-speech voices the device offers, read from `flutter_tts` `getVoices`.
///
/// flutter_tts 4.2.5 sends every voice as a map of strings (checked in its sources): `name`,
/// `locale`; iOS adds `quality` ("default", "enhanced", "premium") and `identifier`; Android
/// adds `quality` ("very high", "high", "normal", "low", "very low", "unknown"),
/// `network_required` ("1"/"0") and `features` (tab-separated engine features, e.g.
/// "networkTts", "notInstalled").
class VoiceCatalog {
  VoiceCatalog(this._tts);

  final FlutterTts _tts;

  /// Every voice the engine reports, network voices included (marked); empty when the engine
  /// gives none or fails.
  Future<List<VoiceOption>> voices() async {
    final Object? raw;
    try {
      raw = await _tts.getVoices;
    } on Object {
      return const [];
    }
    if (raw is! List) return const [];
    return [
      for (final entry in raw)
        if (entry is Map)
          if (voiceFromPlatform(entry) case final voice?) voice
    ];
  }
}

/// Maps one `getVoices` entry; null when it has no name or locale.
VoiceOption? voiceFromPlatform(Map<Object?, Object?> map) {
  final name = map['name'];
  final locale = map['locale'];
  if (name is! String || name.isEmpty || locale is! String || locale.isEmpty) {
    return null;
  }
  final identifier = map['identifier'];
  final features = switch (map['features']) {
    final String text when text.isNotEmpty => text.split('\t').toSet(),
    _ => const <String>{},
  };
  final id = identifier is String && identifier.isNotEmpty ? identifier : name;
  return VoiceOption(
    id: id,
    name: name,
    locale: locale.replaceAll('_', '-'),
    quality: _quality(map['quality']),
    requiresNetwork:
        map['network_required'] == '1' || features.contains('networkTts'),
    installed: !features.contains('notInstalled'),
    character: _iosCharacterPrefixes.any(id.startsWith),
  );
}

/// iOS novelty voices ("Bubbles", "Zarvox") and Eloquence voices ("Grandpa", "Rocko"): fun, but
/// no narrator voice for automatic choice.
const _iosCharacterPrefixes = [
  'com.apple.speech.synthesis.voice.',
  'com.apple.eloquence.',
];

VoiceQuality _quality(Object? value) => switch (value) {
      'premium' || 'very high' => VoiceQuality.premium,
      'enhanced' || 'high' => VoiceQuality.enhanced,
      'low' || 'very low' => VoiceQuality.compact,
      _ => VoiceQuality.normal, // iOS "default", Android "normal" or "unknown"
    };
