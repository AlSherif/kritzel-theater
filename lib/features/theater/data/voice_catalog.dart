// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_tts/flutter_tts.dart';

import '../domain/personal_voice.dart';
import '../domain/voice_choice.dart';
import 'personal_voice_channel.dart';

/// The text-to-speech voices the device offers, read from `flutter_tts` `getVoices`.
///
/// flutter_tts 4.2.5 sends every voice as a map of strings (checked in its sources): `name`,
/// `locale`; iOS adds `quality` ("default", "enhanced", "premium") and `identifier`; Android
/// adds `quality` ("very high", "high", "normal", "low", "very low", "unknown"),
/// `network_required` ("1"/"0") and `features` (tab-separated engine features, e.g.
/// "networkTts", "notInstalled").
///
/// The parent's Personal Voices (iOS 17+, once allowed) come from the [PersonalVoicePort]: a
/// voice the engine lists too (iOS lists them in `speechVoices()`) is marked
/// [VoiceOption.personal], one it doesn't list is added.
class VoiceCatalog {
  VoiceCatalog(this._tts, [PersonalVoicePort? personal])
      : _personal = personal ?? devicePersonalVoice();

  final FlutterTts _tts;
  final PersonalVoicePort _personal;

  /// Every voice the engine reports, network voices included (marked), and the device's
  /// Personal Voices (marked); empty when the engine gives none or fails (so a caller reads again
  /// later, as after a failed read).
  Future<List<VoiceOption>> voices() async {
    final engine = await _engineVoices();
    if (engine.isEmpty) return engine;
    final personal = {
      for (final voice in await _personal.voices()) voice.id: voice
    };
    if (personal.isEmpty) return engine;
    return [
      for (final voice in engine)
        personal.remove(voice.id) == null ? voice : voice.asPersonal(),
      ...personal.values,
    ];
  }

  Future<List<VoiceOption>> _engineVoices() async {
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
