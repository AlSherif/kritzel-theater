// SPDX-License-Identifier: AGPL-3.0-or-later

// Which of the browser's voices speaks (plan web-stage-spike, Decision 7): only the operating
// system's own voices (`localService`: they speak on this computer, no text leaves it), never a
// network voice (Chrome's "Google …"). Per language the best installed one: Premium, then
// Enhanced, then Apple's standard voice, then the browser's default, then any other, the
// Eloquence voices after them; the
// novelty voices (bells, whispers) only when nothing else speaks the language or the family
// picks one. Pure Dart, so the choice is tested without a browser.

/// A voice as the browser lists it (`SpeechSynthesisVoice`).
final class BrowserVoiceInfo {
  const BrowserVoiceInfo(
      {required this.name,
      required this.uri,
      required this.lang,
      required this.local,
      this.isDefault = false});

  final String name;

  /// The voice's `voiceURI` (Safari: `com.apple.voice.premium.de-DE.Anna`).
  final String uri;

  /// BCP 47 tag, e.g. `de-DE` (some browsers write `de_DE`).
  final String lang;

  /// `localService`: the voice speaks on this computer.
  final bool local;

  /// The browser's default voice.
  final bool isDefault;

  /// The voice's language, e.g. `de` of `de-DE`.
  String get language => lang.toLowerCase().split(RegExp('[-_]')).first;

  /// How good the voice is likely to be: 5 Premium, 4 Enhanced, 3 Apple's standard
  /// (`compact`) voice, 2 the browser's default, 1 any other, 0 an Eloquence voice ("Eddy
  /// (Deutsch (Deutschland))"), -1 a novelty or old MacinTalk voice. The browsers name the
  /// voices in the system's language (Chrome on a German Mac: "Anna (Erweitert)", "Glocken")
  /// and Safari marks every voice as its default, so the `voiceURI` counts first, then names in
  /// English and German.
  int get quality {
    final words = '$name $uri'.toLowerCase();
    final base = name.split(' (').first;
    if (_novelty.contains(base) ||
        uri.startsWith('com.apple.speech.synthesis.voice.')) {
      return -1;
    }
    if (words.contains('premium')) return 5;
    if (words.contains('enhanced') || words.contains('erweitert')) return 4;
    if (uri.startsWith('com.apple.voice.compact.')) return 3;
    if (uri.startsWith('com.apple.eloquence.') || _eloquence.contains(base)) {
      return 0;
    }
    if (isDefault) return 2;
    return 1;
  }

  @override
  String toString() => '$name ($lang${local ? '' : ', network'})';
}

/// The voices the system ships for fun, not for reading a story, and the old MacinTalk ones, in
/// English and as a German system names them.
const _novelty = {
  'Albert', 'Bad News', 'Bahh', 'Bells', 'Boing', 'Bubbles', 'Cellos', //
  'Good News', 'Jester', 'Organ', 'Superstar', 'Trinoids', 'Whisper',
  'Wobble', 'Zarvox', 'Hysterical', 'Deranged', 'Princess',
  'Schlechte Neuigkeiten', 'Gute Neuigkeiten', 'Glocken', 'Seifenblasen',
  'Spaßvogel', 'Orgel', 'Monster', 'Flüstern',
  'Fred', 'Junior', 'Kathy', 'Katrin', 'Ralph',
};

/// Apple's Eloquence voices: clear, but older and flatter than the standard ones.
const _eloquence = {
  'Eddy',
  'Flo',
  'Grandma',
  'Grandpa',
  'Reed',
  'Rocko',
  'Sandy',
  'Shelley',
};

/// The voices that may speak [language] (`de`, or a tag like `de-DE`): local ones of that
/// language, best first ([BrowserVoiceInfo.quality], then the exact region of [language], then
/// the name).
List<BrowserVoiceInfo> voicesFor(
    List<BrowserVoiceInfo> voices, String language) {
  final tag = language.toLowerCase().replaceAll('_', '-');
  final code = tag.split('-').first;
  final fitting = [
    for (final v in voices)
      if (v.local && v.language == code) v,
  ];
  int region(BrowserVoiceInfo v) =>
      v.lang.toLowerCase().replaceAll('_', '-') == tag ? 1 : 0;
  fitting.sort((a, b) {
    final byQuality = b.quality.compareTo(a.quality);
    if (byQuality != 0) return byQuality;
    final byRegion = region(b).compareTo(region(a));
    if (byRegion != 0) return byRegion;
    return a.name.compareTo(b.name);
  });
  return fitting;
}

/// The voice that speaks [language]: the one the family [picked] (by its `voiceURI`) if it is a
/// local voice of that language, else the best of [voicesFor]; null when the computer has no
/// local voice for it (the show then plays its captions at reading pace).
BrowserVoiceInfo? chooseVoice(List<BrowserVoiceInfo> voices, String language,
    {String? picked}) {
  final fitting = voicesFor(voices, language);
  if (picked != null) {
    for (final v in fitting) {
      if (v.uri == picked) return v;
    }
  }
  return fitting.where((v) => v.quality >= 0).firstOrNull ??
      fitting.firstOrNull;
}
