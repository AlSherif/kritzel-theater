// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../script/script.dart';
import 'play.dart';

/// The spoken steps of [scene] in play order: its travel's, then its timeline's, a together
/// group's among them.
Iterable<SayStep> saidIn(Scene scene) sync* {
  for (final step in [...?scene.travel?.during, ...scene.timeline]) {
    if (step case TogetherStep(:final steps)) {
      yield* steps.whereType<SayStep>();
    } else if (step is SayStep) {
      yield step;
    }
  }
}

/// The play [script] holds (ADR-0038, decision 6: the play is never stored; a change round
/// derives it): every spoken line in play order under its role's name (the narrator's as the
/// narrator's), the scenes as the script has them, each scene's stage wish as its stage
/// business. A scene without a spoken line is left out; a script without any gives a play
/// without lines.
Play playOf(StoryScript script, {required String title}) {
  final names = {for (final member in script.cast) member.id: member.name};
  return Play(title, [
    for (final scene in script.scenes)
      if (saidIn(scene).toList() case final said when said.isNotEmpty)
        <PlayItem>[
          if (scene.stageWish case final wish? when wish.trim().isNotEmpty)
            StageBusiness(wish.trim()),
          for (final step in said)
            PlayLine(
                switch (step.speaker) {
                  RoleSpeaker(:final role) =>
                    playName(names[role] ?? role.value),
                  Narrator() => null,
                },
                step.text),
        ],
  ]);
}

/// Whether [script] says exactly [play]'s lines: every spoken line word for word, each once,
/// in the play's order, and nothing else (the stager changes no spoken word; ADR-0038,
/// decision 4). The speakers are not compared: the stager names its roles.
bool spokenLinesKept(Play play, StoryScript script) {
  final said = [
    for (final scene in script.scenes)
      for (final step in saidIn(scene)) step.text,
  ];
  if (said.length != play.lines.length) return false;
  for (final (i, line) in play.lines.indexed) {
    if (said[i] != line.text) return false;
  }
  return true;
}

// The words of a request that is about what the stage shows (plan writer-pipeline, Decision
// 6): light, weather, time of day, place, size, side, music and effect words, in German and
// English, as word stems (a stem matches at a word's start).
const _stagingStems = [
  // light and time of day
  'light', 'lamp', 'dark', 'bright', 'night', 'day', 'morning', 'evening',
  'noon', 'dusk', 'dawn', 'sunset', 'sunrise', 'sun', 'moon', 'star', 'shadow',
  'glow', 'shine', 'spotlight', 'candle', 'torch', 'fire',
  'licht', 'lampe', 'dunk', 'hell', 'nacht', 'tag', 'morgen', 'abend',
  'mittag', 'dämmer', 'sonne', 'mond', 'stern', 'schatten', 'leucht',
  'schein', 'kerze', 'fackel', 'feuer', 'finster',
  // weather and season
  'rain', 'snow', 'storm', 'thunder', 'lightning', 'wind', 'fog', 'cloud',
  'rainbow', 'weather', 'hail', 'winter', 'summer', 'spring', 'autumn',
  'regen', 'regn', 'schnee', 'schnei', 'sturm', 'gewitter', 'donner', 'blitz',
  'nebel', 'wolke', 'wetter', 'hagel', 'sommer', 'frühling', 'herbst',
  // place, size, side, movement
  'bigger', 'smaller', 'larger', 'big', 'small', 'tiny', 'huge', 'size',
  'left', 'right', 'middle', 'front', 'back', 'higher', 'lower', 'closer',
  'further', 'place', 'position', 'stand', 'enter', 'exit', 'slower',
  'faster', 'slow', 'fast', 'pause',
  'größer', 'kleiner', 'groß', 'klein', 'winzig', 'riesig', 'links',
  'rechts', 'mitte', 'vorn', 'hinten', 'höher', 'tiefer', 'näher', 'weiter',
  'platz', 'stell', 'steh', 'langsam', 'schnell',
  // looks, music, effects, transitions
  'music', 'sound', 'effect', 'sparkle', 'magic', 'confetti', 'colour',
  'color', 'look', 'mood', 'fade', 'curtain', 'transition', 'scenery',
  'background', 'backdrop',
  'musik', 'geräusch', 'effekt', 'glitzer', 'funkel', 'zauber', 'konfetti',
  'farb', 'stimmung', 'blende', 'vorhang', 'übergang', 'kuliss',
  'hintergrund',
];

// The words of a request that is about the story or what is said: with one of them a request
// is a story change, whatever else it names.
const _storyStems = [
  'say',
  'says',
  'said',
  'tell',
  'line',
  'word',
  'text',
  'talk',
  'speak',
  'story',
  'plot',
  'ending',
  'end',
  'begin',
  'title',
  'name',
  'joke',
  'funn',
  'sad',
  'happ',
  'excit',
  'scar',
  'bor',
  'rhyme',
  'longer',
  'shorter',
  'because',
  'instead',
  'another',
  'new',
  'add',
  'remove',
  'delete',
  'find',
  'lose',
  'win',
  'friend',
  'want',
  'sag',
  'erzähl',
  'zeile',
  'wort',
  'sprech',
  'sprich',
  'rede',
  'geschichte',
  'handlung',
  'ende',
  'schluss',
  'anfang',
  'titel',
  'heiß',
  'witz',
  'lustig',
  'traurig',
  'fröhlich',
  'spann',
  'grusel',
  'langweil',
  'reim',
  'länger',
  'kürzer',
  'weil',
  'stattdessen',
  'statt',
  'ander',
  'neu',
  'dazu',
  'hinzu',
  'lösch',
  'verlier',
  'gewinn',
  'freund',
  'will',
];

final _requestWord = RegExp(r'[\p{L}]+', unicode: true);

bool _starts(String word, List<String> stems) =>
    stems.any((stem) => word.startsWith(stem));

// The endings a staging word may have after its stem ("brighter", "regnet", "sonnig"): a
// longer word that only begins like one ("hello", "window", "start", "Sunday") is none.
const _endings = {
  '', 's', 'e', 'en', 'er', 'es', 'em', 'n', 'ig', 'ige', 'y', 'ny', 'gy', //
  'ing', 'ed', 'ier', 'ly', 'et', 'el', 'ler', 'ung', 'ful', 'ere', 'eren',
};

bool _staging(String word) => _stagingStems.any((stem) =>
    word.startsWith(stem) && _endings.contains(word.substring(stem.length)));

// The small words a staging request is made of besides its staging words.
const _smallWords = {
  'make', 'it', 'be', 'should', 'the', 'a', 'an', 'in', 'on', 'at', 'from', //
  'to', 'of', 'with', 'and', 'more', 'less', 'much', 'very', 'please', 'let',
  'there', 'is', 'are', 'scene', 'first', 'second', 'third', 'last', 'whole',
  'all', 'every', 'for', 'during', 'then', 'now', 'some', 'bit', 'little',
  'also', 'too', 'get', 'gets', 'turn', 'turns', 'become', 'becomes', 'put',
  'move', 'come', 'comes', 'go', 'goes',
  'mach', 'mache', 'es', 'soll', 'sollen', 'sein', 'der', 'die', 'das', 'den',
  'dem', 'ein', 'eine', 'einen', 'im', 'am', 'auf', 'von', 'zu', 'mit', 'und',
  'mehr', 'weniger', 'viel', 'sehr', 'bitte', 'lass', 'da', 'ist', 'sind',
  'szene', 'erste', 'ersten', 'zweite', 'zweiten', 'dritte', 'dritten',
  'letzte', 'letzten', 'ganze', 'alle', 'jede', 'für', 'dann', 'jetzt',
  'etwas', 'bisschen', 'auch', 'wird', 'werden', 'kommt', 'kommen', 'geht',
  'schneit', 'steht', 'stellt',
};

/// Whether [text], a change the family asks for, is about the staging only: it names a staging
/// word (light, weather, time of day, place, size, side, music, an effect) and no word of the
/// story or of what is said, in at most [maxStagingRequestWords] words, and besides its
/// staging and small words ("make", "it", "soll", "sein") at most one other: whom or what it
/// is about ("Der Hase soll größer sein"). A request the rule can't place is a story change
/// (plan writer-pipeline, Decision 6: rerunning the play for "make it night" would rewrite
/// lines the family liked; the other mistake, a story wish staged only, would ignore the
/// family: "Morgen hat der Hase Geburtstag" names a time of day and is a story wish).
bool isStagingRequest(String text) {
  // A quoted text is words to be said.
  if (RegExp('["„“”»«]').hasMatch(text)) return false;
  final words = [
    for (final m in _requestWord.allMatches(text.toLowerCase())) m[0]!,
  ];
  // A long request tells more than a staging wish does.
  if (words.length > maxStagingRequestWords) return false;
  if (words.any((w) => _starts(w, _storyStems))) return false;
  final staging = words.where(_staging).length;
  final others =
      words.where((w) => !_staging(w) && !_smallWords.contains(w)).length;
  return staging > 0 && others <= 1;
}

/// The most words a staging request has ("Make it night.", "Der Hase soll größer sein"); a
/// longer one ("The ball is in the dark cave behind the tree") is a story change.
const maxStagingRequestWords = 6;
