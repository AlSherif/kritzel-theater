// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/story_script/story_script.dart';

/// How natural an installed text-to-speech voice sounds, best last (platform values mapped by the
/// voice catalog: iOS premium / enhanced / default, Android very high / high / normal / low).
enum VoiceQuality { compact, normal, enhanced, premium }

/// One voice a show can speak with: a text-to-speech voice of the device, or one of the app's own
/// voices ([app], ADR-0021).
final class VoiceOption {
  const VoiceOption({
    required this.id,
    required this.name,
    required this.locale,
    required this.quality,
    this.requiresNetwork = false,
    this.installed = true,
    this.character = false,
    this.personal = false,
    this.app = false,
  });

  /// One of the app's own voices for its voice pack [packId] (offline, the same on every device).
  const VoiceOption.app({
    required String packId,
    required this.name,
    required this.locale,
  })  : id = '$appVoicePrefix$packId',
        quality = VoiceQuality.premium,
        requiresNetwork = false,
        installed = true,
        character = false,
        personal = false,
        app = true;

  /// The id prefix of the app's own voices ("app:" and the voice pack's id).
  static const appVoicePrefix = 'app:';

  /// Stable platform id (iOS identifier, Android voice name); stored as the family's choice.
  final String id;

  /// Display name (e.g. "Anna").
  final String name;

  /// BCP 47 tag of the voice (e.g. "de-DE").
  final String locale;

  final VoiceQuality quality;

  /// The engine synthesizes this voice on a server: the text would leave the device.
  final bool requiresNetwork;

  /// The voice's data is on the device (Android lists voices that still need a download).
  final bool installed;

  /// A novelty or character voice (iOS "Bubbles", "Grandpa"): listed and selectable, but never
  /// chosen automatically.
  final bool character;

  /// The parent's own Apple Personal Voice (iOS 17+): listed first in its language, never chosen
  /// automatically. It stays on the device and speaks locally.
  final bool personal;

  /// One of the app's own voices (a bundled voice pack, ADR-0021): ranked above every system
  /// voice of its language and chosen automatically.
  final bool app;

  /// The voice pack id of an [app] voice; null for a system voice.
  String? get packId => app ? id.substring(appVoicePrefix.length) : null;

  /// This voice marked as a Personal Voice.
  VoiceOption asPersonal() => VoiceOption(
        id: id,
        name: name,
        locale: locale,
        quality: quality,
        requiresNetwork: requiresNetwork,
        installed: installed,
        character: character,
        personal: true,
      );

  /// Usable without the network: never send story text off the device (ADR-0009).
  bool get isLocal => installed && !requiresNetwork;

  @override
  String toString() => 'VoiceOption($id, $locale, ${quality.name})';
}

/// The family's speaking tempo, multiplied with every role's voice speed.
enum Tempo {
  slower(0.8),
  normal(1.0),
  faster(1.2);

  const Tempo(this.factor);

  final double factor;
}

/// The voice speed for a line: the role's [speed] times the family's [tempo], kept within the
/// script's voice bounds.
double applyTempo(double speed, Tempo tempo) =>
    (speed * tempo.factor).clamp(ScriptLimits.minVoice, ScriptLimits.maxVoice);

/// The primary language subtag of a BCP 47 tag ("de" for "de-DE" or "de_AT"), lower case.
String languageOf(String tag) =>
    tag.replaceAll('_', '-').split('-').first.toLowerCase();

/// The local voices for the language of [tag], best first: the app's own voices first, then
/// Personal Voices, then the exact locale before other regions of the language, then by quality
/// (best first), then by name.
List<VoiceOption> localVoicesFor(List<VoiceOption> options, String tag) {
  final language = languageOf(tag);
  final voices = [
    for (final option in options)
      if (option.isLocal && languageOf(option.locale) == language) option
  ];
  voices.sort((a, b) {
    final app = (b.app ? 1 : 0) - (a.app ? 1 : 0);
    if (app != 0) return app;
    final personal = (b.personal ? 1 : 0) - (a.personal ? 1 : 0);
    if (personal != 0) return personal;
    final exact = (_sameLocale(b.locale, tag) ? 1 : 0) -
        (_sameLocale(a.locale, tag) ? 1 : 0);
    if (exact != 0) return exact;
    final quality = b.quality.index - a.quality.index;
    if (quality != 0) return quality;
    final name = a.name.compareTo(b.name);
    return name != 0 ? name : a.id.compareTo(b.id);
  });
  return voices;
}

/// The voice for a line in [language] (BCP 47):
/// 1. the family's [preferredId], if that voice is still installed, local and of the language;
/// 2. otherwise the app's own voice of the language when its pack is present (ADR-0021), then
///    the best local voice for the exact locale, then for the same language (quality
///    premium > enhanced > normal > compact, ties by name), never a character voice or a
///    Personal Voice;
/// 3. otherwise null: the platform picks its default voice for the language.
///
/// A voice that needs the network is never chosen.
VoiceOption? chooseVoice(List<VoiceOption> options, String language,
    {String? preferredId}) {
  final candidates = localVoicesFor(options, language);
  if (preferredId != null) {
    for (final option in candidates) {
      if (option.id == preferredId) return option;
    }
  }
  for (final option in candidates) {
    if (!option.character && !option.personal) return option;
  }
  return null;
}

bool _sameLocale(String a, String b) =>
    a.replaceAll('_', '-').toLowerCase() ==
    b.replaceAll('_', '-').toLowerCase();

/// The preferred voice id for a line: the family's [narratorVoiceId] for the narrator's lines
/// when one is set ("Narrator only"), otherwise the [voiceId] of every part (null = automatic).
String? preferredVoiceFor(
        {required bool narrator, String? voiceId, String? narratorVoiceId}) =>
    narrator ? narratorVoiceId ?? voiceId : voiceId;

/// The voice for a line: for the narrator's lines the family's [narratorVoiceId] while that
/// voice is still there ("Narrator only"), otherwise [chooseVoice] with [voiceId], the voice of
/// every part.
VoiceOption? chooseLineVoice(List<VoiceOption> options, String language,
    {required bool narrator, String? voiceId, String? narratorVoiceId}) {
  if (narrator && narratorVoiceId != null) {
    final own = chooseVoice(options, language, preferredId: narratorVoiceId);
    if (own?.id == narratorVoiceId) return own;
  }
  return chooseVoice(options, language, preferredId: voiceId);
}
