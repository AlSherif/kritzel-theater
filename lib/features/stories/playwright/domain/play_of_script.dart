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
                  RoleSpeaker(:final role) => names[role] ?? role.value,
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

/// Whether [text], a change the family asks for, is about the staging only: it names a staging
/// word (light, weather, time of day, place, size, side, music, an effect) and no word of the
/// story or of what is said, in at most [maxStagingRequestWords] words. A request the rule
/// can't place is a story change (plan
/// writer-pipeline, Decision 6: rerunning the play for "make it night" would rewrite lines the
/// family liked; the other mistake, a story wish staged only, would ignore the family).
bool isStagingRequest(String text) {
  // A quoted text is words to be said.
  if (RegExp('["„“”»«]').hasMatch(text)) return false;
  final words = [
    for (final m in _requestWord.allMatches(text.toLowerCase())) m[0]!,
  ];
  // A long request tells more than a staging wish does.
  return words.length <= maxStagingRequestWords &&
      words.any((w) => _starts(w, _stagingStems)) &&
      !words.any((w) => _starts(w, _storyStems));
}

/// The most words a staging request has ("Make it night.", "Der Hase soll größer sein"); a
/// longer one ("The ball is in the dark cave behind the tree") is a story change.
const maxStagingRequestWords = 6;
