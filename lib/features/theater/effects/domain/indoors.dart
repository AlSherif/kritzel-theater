// SPDX-License-Identifier: AGPL-3.0-or-later

// Rooms (plan light-sources-and-shapes, "Rooms", Decision 8): a scene is indoors when its time
// is the dark room (or pitch black) or a word of its drawing's setting is one of the indoor
// words (`toolkit.json`'s `indoorWords`): no sun or moon key, no edge glow, the ambient at 85 %,
// and a drawn window gives a patch of light on the floor. A window alone doesn't make a room (a
// house drawn from outside has windows too). Pure Dart.

/// The times that are rooms by themselves (no sky).
const Set<String> indoorTimes = {'darkRoom', 'pitchBlack'};

/// The indoor words a stage without definitions knows.
const Set<String> builtInIndoorWords = {
  'room',
  'bedroom',
  'kitchen',
  'cellar',
  'basement',
  'cave',
  'classroom',
  'castle hall',
  'hall',
  'living room',
  'attic',
  'inside',
  'indoors',
  'zimmer',
  'küche',
  'keller',
  'höhle',
  'saal',
  'drinnen',
};

/// How much of the ambient a room keeps.
const double indoorAmbient = 0.85;

/// Whether a scene at the time [timeId] whose drawing's setting reads [setting] (its words or
/// phrases, any case) is indoors by [indoorWords] (one-word and several-word entries; a phrase
/// matches whole words only).
bool isIndoors(String timeId, List<String> setting,
    {Set<String> indoorWords = builtInIndoorWords}) {
  if (indoorTimes.contains(timeId)) return true;
  if (setting.isEmpty) return false;
  final text =
      ' ${setting.join(' ').toLowerCase().replaceAll(RegExp(r"[^\p{L}\p{N}]+", unicode: true), ' ')} ';
  for (final word in indoorWords) {
    final w = word.trim().toLowerCase();
    if (w.isNotEmpty && text.contains(' $w ')) return true;
  }
  return false;
}
