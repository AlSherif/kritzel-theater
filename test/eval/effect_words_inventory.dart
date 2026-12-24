// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

// Effect words on the kept writer answers (plan effects-round-2, T1; 0 USD, no request): which
// words real writers use for states of light (evening, night, a dark room) and for changes of
// light (night falls, the lights go out), for light and its tint, indoor darkness, storms,
// shadows, gloomy and dramatic moods, and for strength, place, colour and speed, and where they
// put them (an effect step before the scene's first line or later, a stage wish, the narration).
//
// The answers were written on the owner's real drawings and live only in the local,
// git-ignored `samples/eval-records/` (`KRITZEL_EVAL_RECORDS_DIR`); the counts go to
// `build/effect_words/` and only counts are committed (`docs/evaluations/effect-words.md`). The
// answers are read as raw JSON maps, not with `story_spike_records.dart`'s `readStory`: that
// reader keeps neither the `parts` of a `together` step (LLM format 1) nor the scene's own keys,
// and both formats (the prototype's `first`, the app's `callLog[].answer`) share the step shape.

/// One kept writer answer: its model, its source folder and the answer as written.
final class KeptAnswer {
  KeptAnswer(this.model, this.source, this.answer);

  final String model;

  /// The folder under the records directory (e.g. `story-modifiers/round-2/raw`).
  final String source;
  final Map<String, Object?> answer;
}

/// Every kept writer answer under [recordsDir]: each JSON file in a `raw` folder that holds the
/// writer's first answer (`first`, the prototype's records) or its first story answer
/// (`callLog[].answer`, the app writer's records). One answer per job: repairs are not counted.
List<KeptAnswer> readKeptAnswers(String recordsDir) {
  final root = Directory(recordsDir);
  if (!root.existsSync()) return const [];
  final files = root
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) =>
          f.path.endsWith('.json') &&
          f.path.split(Platform.pathSeparator).contains('raw'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  final answers = <KeptAnswer>[];
  for (final file in files) {
    final Object? json;
    try {
      json = jsonDecode(file.readAsStringSync());
    } on FormatException {
      continue;
    }
    if (json is! Map<String, Object?>) continue;
    final answer = _storyAnswer(json);
    if (answer == null) continue;
    final relative = file.parent.path.substring(root.path.length + 1);
    final parts = relative.split(Platform.pathSeparator);
    final source = parts.sublist(0, parts.indexOf('raw') + 1).join('/');
    answers.add(
        KeptAnswer(json['model'] as String? ?? parts.last, source, answer));
  }
  return answers;
}

Map<String, Object?>? _storyAnswer(Map<String, Object?> record) {
  if (record['first'] case final Map<String, Object?> first
      when first['scenes'] is List) {
    return first;
  }
  if (record['callLog'] case final List<Object?> calls) {
    for (final call in calls) {
      if (call case {'answer': final Map<String, Object?> answer}
          when answer['scenes'] is List) {
        return answer;
      }
    }
  }
  return null;
}

/// State words: a steady light (nouns and adjectives).
const stateWords = <String, String>{
  'evening': r'\bevening|\bdusk|twilight|\babend|dämmer|abendlicht',
  'morning': r'\bmorning|\bdawn\b|\bmorgen(?!s? früh)|morgenlicht|frühmorgen',
  'night': r'\bnight|\bnacht|nachts|nächtlich',
  'moonlight': r'moonlight|moonlit|mondlicht|mondschein|\bmoon\b|\bmond\b',
  'stars': r'\bstars?\b|starlight|sterne|sternenlicht',
  'dark': r'\bdark\b|darkness|dunkel|finster',
  'dim': r'\bdim\b|dimly|schumm|halbdunkel|half-light|halblicht',
  'day': r'\bdaylight|\bdaytime|\bsunny|tageslicht|sonnig|\bday\b|\btag\b',
};

/// Change phrases: a change of light (verbs of change).
const changePhrases = <String, String>{
  'night falls':
      r'night falls|night comes|nightfall|wird (es )?nacht|nacht bricht|nacht kommt|nacht senkt',
  'gets dark':
      r'gets? dark|grows? dark|getting dark|turns? dark|darkens|wird (es )?dunkel|verdunkel|dunkelt',
  'sun sets':
      r'sun ?sets?|sunset|setting sun|sonne geht unter|sonnenuntergang|sonne sinkt',
  'sun rises':
      r'sun ?rises?|sunrise|rising sun|dawn breaks|sonne geht auf|sonnenaufgang',
  'gets light':
      r'gets? (light|bright)|wird (es )?(hell|tag|morgen)|day breaks|day comes|morning comes|it brightens',
  'lights out':
      r'lights? (go(es)? )?out|lamp goes (dark|out|off)|turns? off the|switch(es)? off|licht geht aus|lampe geht aus|licht aus|ausgeschaltet|erlisch|erlosch',
  'lights on':
      r'lights? (go(es)? )?on|turns? on the|switch(es)? on|licht geht an|lampe geht an|licht an|eingeschaltet|zündet',
  'evening comes':
      r'evening (comes|falls)|wird (es )?abend|abend (kommt|bricht)',
};

/// Light words, their tint words, indoor darkness, storms, shadows and gloom.
const lightWords =
    r'\blight|\blicht|\blamp|lampe|\bglow|leucht|candle|kerze|lantern|laterne|\bfire\b|feuer|torch|fackel|\bbeam|strahl';
const tintWords = <String, String>{
  'warm': r'\bwarm',
  'cold': r'\bcold|\bcool\b|\bkalt|kühl|\bicy|eisig',
  'neutral': r'neutral',
  'golden': r'golden|\bgold',
  'white': r'\bwhite|weiß|weiss',
  'silver': r'silver|silber',
  'blue': r'\bblue|\bblau',
  'green': r'\bgreen|\bgrün',
  'pink': r'\bpink|\brosa',
  'purple': r'purple|violet|\blila|violett',
  'red': r'\bred\b|\brot\b|\brote[nrsm]?\b|reddish|rötlich',
  'yellow': r'yellow|\bgelb',
  'orange': r'orange',
  'colourful': r'colou?rful|rainbow-colou?red|\bbunt|farbenfroh|many colou?rs',
  'changing': r'changing colou?r|farbwechsel|wechselnd',
};
const indoorDarkness =
    r'\broom\b|zimmer|cellar|keller|basement|cave|höhle|attic|dachboden|\bhut\b|hütte|tunnel|castle hall|indoors|drinnen|schrank|cupboard|closet';
const stormWords = <String, String>{
  'storm': r'\bstorm|\bsturm|stürm',
  'gale': r'\bgale\b|orkan|hurricane|tornado|windstorm|sturmwind',
  'hail': r'\bhail|hagel',
  'blizzard': r'blizzard|snowstorm|snow storm|schneesturm',
  'downpour':
      r'downpour|pouring|heavy rain|platzregen|starker regen|strömender regen|prassel',
  'cloudburst': r'cloudburst|wolkenbruch',
  'thunder': r'thunder|donner|gewitter',
  'lightning': r'lightning|\bblitz',
  'drizzle': r'drizzle|niesel|nieselregen|sprinkl',
  'rain': r'\brain(?!bow)|\bregen(?!bogen)|regnet',
  'snow': r'\bsnow|schnee|schneit',
  'wind': r'\bwind\b|windig|windy|breeze|brise|gust|böe',
  'clouds': r'cloud|wolke',
};
const shadowWords = <String, String>{
  'shadow': r'shadow|schatten',
  'silhouette': r'silhouette|umriss',
  'looming': r'looming|loom|türmt|riesig.*schatten|big shadow|großer schatten',
  'shade': r'\bshade\b|\bshady\b|schattig',
};
const gloomWords = <String, String>{
  'gloomy': r'gloomy|gloom|düster|trüb|dreary|grey day|grauer tag|bleak',
  'sinister': r'sinister|ominous|bedrohlich|threatening|menacing|unheilvoll',
  'eerie': r'eerie|creepy|spooky|gruselig|unheimlich|schaurig|scary',
  'harsh': r'harsh|grell|glaring|blinding|stark light',
  'flicker': r'flicker|flacker|flimmer|stutter|blink',
  'sad': r'\bsad\b|traurig|melanchol',
};

/// Words that say how strong, where, what colour or how fast an effect plays.
const strengthWords = <String, String>{
  'soft':
      r'\bsoft|sanft|gentle|gently|leicht|leise|faint|schwach|light rain|little',
  'strong':
      r'\bstrong|stark|heavy|heftig|bright|hell|big|groß|many|viele|wild|intense|kräftig|mighty',
};
const placeWords = <String, String>{
  'left': r'\bleft\b|\blinks\b',
  'right': r'\bright\b|\brechts\b',
  'top': r'\babove|\btop\b|\boben\b|\bsky\b|himmel',
  'bottom': r'\bground|\bboden|\bunten\b|\bfloor',
  'around a figure':
      r'\baround\b|\bum (ihn|sie|es)\b|\bum den|\bum die|über (ihm|ihr)',
  'middle': r'\bmiddle|\bcentre|\bcenter|\bmitte',
};
const speedWords = <String, String>{
  'slow': r'slowly|langsam|gradually|allmählich|nach und nach|sachte',
  'quick': r'quickly|suddenly|plötzlich|schnell|\bfast\b|at once|sofort',
};

List<String> matching(String text, Map<String, String> table) {
  final lower = text.toLowerCase();
  return [
    for (final MapEntry(key: word, value: pattern) in table.entries)
      if (RegExp(pattern, unicode: true).hasMatch(lower)) word,
  ];
}

bool _has(String text, String pattern) =>
    RegExp(pattern, unicode: true).hasMatch(text.toLowerCase());

/// One step as read: its action and text, flattened out of `together` parts.
typedef _Step = ({String action, String who, String text});

List<_Step> _steps(Object? steps) => [
      if (steps is List)
        for (final step in steps)
          if (step is Map) ...[
            (
              action: '${step['action'] ?? ''}',
              who: '${step['who'] ?? ''}',
              text: '${step['text'] ?? ''}',
            ),
            ..._steps(step['parts']),
          ],
    ];

/// A counter keyed by a path of words (`state/evening/effect/before`).
final class Counts {
  final Map<String, int> _counts = {};

  void add(String key, [int by = 1]) =>
      _counts.update(key, (n) => n + by, ifAbsent: () => by);

  Map<String, int> get sorted => Map.fromEntries(
      _counts.entries.toList()..sort((a, b) => a.key.compareTo(b.key)));
}

/// The inventory of [answers]: counts per word, per model and in total (`all`).
Map<String, Object?> buildEffectWords(List<KeptAnswer> answers) {
  final byModel = <String, Counts>{};
  final all = Counts();
  final sources = Counts();
  for (final answer in answers) {
    sources.add(answer.source);
    final counts = byModel.putIfAbsent(answer.model, Counts.new);
    void add(String key) {
      counts.add(key);
      all.add(key);
    }

    add('answers');
    var nightPlaying = false;
    final scenes = answer.answer['scenes'] as List;
    for (var s = 0; s < scenes.length; s++) {
      final scene = scenes[s];
      if (scene is! Map) continue;
      add('scenes');
      final steps = _steps(scene['steps']);
      final firstSay = steps.indexWhere((st) => st.action == 'say');
      final wish = '${scene['stageWish'] ?? ''}'.trim();

      // Transitions as written, with the next scene's state words (its wish and its effect
      // steps before its first line): what a cover colour would have to set.
      final transition = '${scene['transition'] ?? ''}'.trim();
      if (transition.isNotEmpty) add('transition/$transition');
      if ((s + 1 < scenes.length ? scenes[s + 1] : null) case final Map next) {
        final nextSteps = _steps(next['steps']);
        final nextFirstSay = nextSteps.indexWhere((st) => st.action == 'say');
        final opening = [
          '${next['stageWish'] ?? ''}',
          for (var i = 0;
              i < (nextFirstSay < 0 ? nextSteps.length : nextFirstSay);
              i++)
            if (nextSteps[i].action == 'effect') nextSteps[i].text,
        ].join(' ');
        final nextStates = matching(opening, stateWords);
        add('next scene opens with/'
            '${nextStates.isEmpty ? 'no state word' : nextStates.join('+')}');
      }

      void texts(String where, String text) {
        if (text.trim().isEmpty) return;
        // A state word inside a change phrase ("night falls") counts with the change only.
        final changes = matching(text, changePhrases);
        for (final word in matching(text, stateWords)) {
          add('${changes.isEmpty ? 'state' : 'state in a change'}/$word/$where');
        }
        for (final phrase in changes) {
          add('change/$phrase/$where');
          add('change/$phrase/$where/night playing: $nightPlaying');
        }
        final light = _has(text, lightWords);
        if (light) {
          add('light/$where/${nightPlaying ? 'night playing' : 'no night'}');
          final tints = matching(text, tintWords);
          if (tints.isEmpty) add('light/$where/no tint word');
          for (final tint in tints) {
            add('light/$where/tint/$tint');
          }
        }
        final dark = matching(text, const {
          'dark': r'\bdark|dunkel|finster|\bdim\b|lights? out|licht aus'
        }).isNotEmpty;
        if (dark && _has(text, indoorDarkness)) add('indoor darkness/$where');
        final storms = matching(text, stormWords);
        for (final word in storms) {
          add('storm/$word/$where');
        }
        if (storms.any((w) => const {
              'storm',
              'gale',
              'hail',
              'blizzard',
              'downpour',
              'cloudburst',
              'thunder',
              'lightning'
            }.contains(w))) {
          add('storm texts/$where/${storms.join('+')}');
        }
        for (final word in matching(text, shadowWords)) {
          add('shadow/$word/$where');
        }
        for (final word in matching(text, gloomWords)) {
          add('gloom/$word/$where');
        }
      }

      texts('wish', wish);
      for (var i = 0; i < steps.length; i++) {
        final step = steps[i];
        final before = firstSay < 0 || i < firstSay;
        switch (step.action) {
          case 'effect':
            final where = 'effect/${before ? 'before first line' : 'later'}';
            texts(where, step.text);
            final kind = _effectKind(step.text);
            add('effect kinds/$kind');
            for (final w in matching(step.text, strengthWords)) {
              add('effect words/$kind/strength/$w');
            }
            for (final w in matching(step.text, placeWords)) {
              add('effect words/$kind/place/$w');
            }
            for (final w in matching(step.text, tintWords)) {
              add('effect words/$kind/colour/$w');
            }
            for (final w in matching(step.text, speedWords)) {
              add('effect words/$kind/speed/$w');
            }
            if (step.who.isNotEmpty &&
                step.who != 'narrator' &&
                step.who != 'stage') {
              add('effect words/$kind/on a role');
            }
            final states = matching(step.text, stateWords);
            final changes = matching(step.text, changePhrases);
            if (changes.any((c) =>
                    c == 'night falls' ||
                    c == 'gets dark' ||
                    c == 'sun sets' ||
                    c == 'lights out' ||
                    c == 'evening comes') ||
                (changes.isEmpty &&
                    (states.contains('night') || states.contains('dark')))) {
              nightPlaying = true;
            } else if (changes.any((c) =>
                    c == 'sun rises' ||
                    c == 'gets light' ||
                    c == 'lights on') ||
                states.contains('day') ||
                states.contains('morning')) {
              nightPlaying = false;
            }
          case 'say' when step.who == 'narrator':
            texts('narration', step.text);
          case 'end':
            add('end texts');
        }
      }
    }
  }
  return {
    'answers': answers.length,
    'sources': sources.sorted,
    'all': all.sorted,
    'byModel': {
      for (final model in byModel.keys.toList()..sort())
        model: byModel[model]!.sorted,
    },
  };
}

/// A coarse kind for an effect text, by its first matching word group.
String _effectKind(String text) {
  const kinds = <String, String>{
    'transition':
        r'night falls|gets dark|wird (es )?(nacht|dunkel|hell|abend)|sun ?sets|sunset|sun ?rises|sunrise|lights? (go(es)? )?(out|on)|licht geht|lampe geht',
    'storm':
        r'storm|sturm|gale|orkan|hail|hagel|blizzard|thunder|donner|gewitter|lightning|blitz',
    'rain': r'\brain(?!bow)|\bregen(?!bogen)|regnet|drizzle|niesel',
    'snow': r'\bsnow|schnee',
    'wind': r'\bwind|breeze|brise|gust|weht',
    'clouds': r'cloud|wolke',
    'rainbow': r'rainbow|regenbogen',
    'light': lightWords,
    'night': r'night|nacht|dark|dunkel|moon|mond|star|stern',
    'day': r'\bday|\btag\b|\bsun|sonne|morning|morgen',
    'sparkle': r'sparkl|glitter|glitz|funkel|magic|zauber|schimmer|shimmer',
    'shadow': r'shadow|schatten',
  };
  final lower = text.toLowerCase();
  for (final MapEntry(:key, :value) in kinds.entries) {
    if (RegExp(value, unicode: true).hasMatch(lower)) return key;
  }
  return 'other';
}

/// Writes the inventory of the answers under [recordsDir] to [outDir]/effect_words.json.
Map<String, Object?> writeEffectWords(String recordsDir, String outDir) {
  final inventory = buildEffectWords(readKeptAnswers(recordsDir));
  File('$outDir/effect_words.json')
    ..createSync(recursive: true)
    ..writeAsStringSync(
        '${const JsonEncoder.withIndent(' ').convert(inventory)}\n');
  return inventory;
}
