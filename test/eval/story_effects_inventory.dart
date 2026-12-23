// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:kritzel_theater/features/stories/stories.dart'
    show ScriptLimits;

import 'story_spike_records.dart';

import '../support/test_photos.dart' show recordsDir;

// The effects spike's inventory (plan effects-spike, T1): every `effect` step and every non-empty
// `stageWish` in the story spike's committed answers (`docs/evaluations/story-generation/raw/`),
// mapped to the kinds the effect prototypes play, with counts per kind, language and model, the
// strength and timing words, and the evaluation's own counts for comparison. Text only, from
// committed answers; no request is made.

/// Where the inventory is written.
final inventoryOut = recordsDir('docs/evaluations/effects/inventory.json');

/// The kinds an effect request or a stage wish maps to. The first eight are the prototype stage
/// effects; `figure-*` the figure effects; the rest stay unmapped (what the stage can't show
/// with an effect).
const stageKinds = [
  'sparkle',
  'night',
  'day',
  'light',
  'rain',
  'wind',
  'clouds',
  'snow',
];

/// Kinds that no prototype plays: they stay free text (or another feature's).
const unmappedKinds = [
  'stage-shake',
  'thunder',
  'rainbow',
  'prop',
  'motion',
  'other',
];

/// Every `effect` text in the answers, hand-checked (lower case, trimmed) → kinds. A text that
/// is not in this table is mapped by [wishKinds] and listed as unchecked.
const effectTable = <String, List<String>>{
  'sparkle': ['sparkle'],
  'night falls': ['night'],
  'rain starts': ['rain'],
  'rain stops': ['day'],
  'wind starts': ['wind'],
  'wind blows': ['wind'],
  'wind gusts': ['wind'],
  'wind stops': ['wind'],
  'wind': ['wind'],
  'wind weht': ['wind'],
  'breeze': ['wind'],
  'lamp goes dark': ['night'],
  'dark clouds, soft thunder': ['clouds', 'thunder'],
  'dark clouds and rain starts': ['clouds', 'rain'],
  'rain stops, sun shines bright, sparkle': ['day', 'sparkle'],
  'rain stops, sun shines': ['day'],
  'snow starts falling softly': ['snow'],
  'snow starts falling': ['snow'],
  'snow starts': ['snow'],
  'thunder': ['thunder'],
  'sun comes back': ['day'],
  'sun shines again': ['day'],
  'clouds gather': ['clouds'],
  // On a figure: the figure effects.
  'bow': ['figure-bow'],
  'stretch': ['figure-stretch'],
  'shake': ['figure-shake'],
  'fall over': ['figure-fall-over'],
  // "wakes up": a stretch after sleeping.
  'wacht auf': ['figure-stretch'],
};

/// Stage wishes whose keywords mislead [wishKinds], hand-checked (trimmed text → kinds).
const wishOverrides = <String, List<String>>{
  // Scenery the drawing should show, not an effect.
  'A cosy tea party on the paper.': ['prop'],
  'The little house and the painted sun stay quietly in place; the friends hide around them.':
      ['prop'],
  'summary': ['other'],
  // Drawn objects that glow: a sparkle on that figure.
  'Die Regenbogenwolke sollte bunt über der Wiese leuchten.': [
    'sparkle',
    'rainbow'
  ],
  'Die bunten Herbstblätter leuchten am Ast.': ['light'],
  'Der Bildschirm flackert fröhlich auf, wenn er spricht.': ['sparkle'],
  'Der Bildschirm leuchtet hell und freundlich.': ['sparkle'],
  'Das Licht im Zimmer wird heller, wenn der Bildschirm lacht.': ['light'],
  'Das Herz leuchtet sanft, wenn es gefunden ist.': ['sparkle'],
  // Evening light is warm light, not night.
  'Warmes Abendlicht fällt durch die Fenster in das Zimmer.': ['light'],
  'The light grows soft and dim, as if evening is coming.': ['night'],
  'The room light becomes soft and dim as evening comes.': ['night'],
  // Moving figures: steps, not effects.
  'Die Wiese zieht langsam am Stand vorbei.': ['motion'],
  'Die drei roten Herzen schweben sanft zur Seite.': ['motion'],
  'Die drei kleinen Herzen schweben wieder dicht bei der Katze.': ['motion'],
  'Die Herzen fliegen leicht wie Luftballons nach oben in den Himmel davon.': [
    'motion'
  ],
  'Ein sanftes Windpusten weht die Herzen davon.': ['wind', 'motion'],
  'Eine kleine Kiste öffnet sich im Zimmer.': ['prop'],
  'Ein Weg führt von links zum Zaun.': ['prop'],
  // Drawn things: the rainbow cloud and the grey line are part of the drawing.
  'The big sun and the rainbow cloud glow extra bright and sprinkle sparkles over the meadow.':
      ['sparkle', 'day', 'rainbow'],
  'Soft sleepy light falls gently over the grey line.': ['night'],
  // Stars that rise from a box are sparkles, not night.
  'Kleine bunte Glitzersterne steigen aus der Kiste auf.': ['sparkle'],
  'ein kleines Glöckchen erscheint in der offenen Kiste': ['prop'],
};

/// Keyword rules for stage wishes (German and English), several kinds per wish.
const _wishRules = <String, String>{
  'sparkle':
      r'sparkl|glitter|glitz|funkel|funken|magic|zauber|schimmer|shimmer|sternchen|glitzer',
  'night':
      r'night|nacht|dunkel|dunkl|dark|dim|dusk|stars|sterne|moon|mond|bedtime|sleepy|dreamy|evening',
  'day':
      r'\bsun|sonne|sonnig|sonnen|sunny|morning|morgen|wieder hell|wird es hell',
  'light': r'light|licht|lamp|lampe|glow|golden|leucht|strahl|warm',
  'rain': r'\brain(?!bow)|regen(?!bogen)|regn',
  'wind': r'\bwind\b|windpust|breeze|weht|pust|blow',
  'clouds': r'cloud|wolke|grau|grey|gray',
  'snow': r'snow|schnee',
  'thunder': r'thunder|gewitter|donner|blitz',
  'rainbow': r'rainbow|regenbogen',
  'prop': r'wimpel|girlande|picknickdecke|garland|blanket',
  'motion': r'zieht .* vorbei|schweb|float|fliegen',
};

/// The kinds of a stage wish or an unknown effect [text] (keyword rules; [wishOverrides] first).
List<String> wishKinds(String text) {
  final override = wishOverrides[text.trim()];
  if (override != null) return override;
  final lower = text.toLowerCase();
  final kinds = [
    for (final MapEntry(key: kind, value: pattern) in _wishRules.entries)
      if (RegExp(pattern).hasMatch(lower)) kind,
  ];
  // A day or night wish names its light; "light" alone is warm or soft light.
  if (kinds.contains('light') &&
      (kinds.contains('night') || kinds.contains('day'))) {
    kinds.remove('light');
  }
  // Dark clouds are clouds, not night.
  if (kinds.contains('night') &&
      kinds.contains('clouds') &&
      !RegExp(r'night|nacht|stars|sterne|moon|mond|bedtime|evening|dim|dusk')
          .hasMatch(lower)) {
    kinds.remove('night');
  }
  // A sky darkening for rain or a thunderstorm is clouds, not night.
  if (kinds.contains('night') &&
      (kinds.contains('rain') || kinds.contains('thunder'))) {
    kinds.remove('night');
    if (!kinds.contains('clouds')) kinds.add('clouds');
  }
  return kinds.isEmpty ? const ['other'] : kinds;
}

/// Words that say how strong an effect is.
const strengthWords = <String, String>{
  'soft': r'\bsoft|sanft|gentle|gently|leicht|leise|softly',
  'little': r'\blittle|\bfew|klein|ein paar|a bit|etwas|tiny|kurz',
  'strong': r'bright|hell|extra|viele|many|stark|groß|big|strahl',
  'warm': r'warm|cosy|cozy|gemütlich|golden|goldig',
};

/// Words that say when an effect starts, lasts or ends.
const timingWords = <String, String>{
  'starts':
      r'starts|beginnt|fängt|appear|erschein|kommt|comes|zieh.*auf|gather',
  'stops': r'stops|hört auf|vorbei|weg\b|goes dark|fades',
  'slowly': r'slowly|langsam|softly dims|grows',
  'again': r'again|wieder|returns|zurück|back',
  'at the end': r'am ende|at the end',
  'keeps': r'keeps|stays|bleib|while|während',
  'then': r'\bthen\b|danach|dann|as night|wenn|when|as the',
};

List<String> _words(String text, Map<String, String> table) {
  final lower = text.toLowerCase();
  return [
    for (final MapEntry(key: word, value: pattern) in table.entries)
      if (RegExp(pattern).hasMatch(lower)) word,
  ];
}

/// One effect step of one answer.
typedef EffectEntry = ({
  String model,
  String prompt,
  String flow,
  String language,
  int scene,
  int step,
  int steps,
  double atSeconds,
  String who,
  String target,
  String text,
  List<String> kinds,
  bool checked,
  String? together,
});

/// One stage wish of one answer.
typedef WishEntry = ({
  String model,
  String prompt,
  String flow,
  String language,
  int scene,
  String text,
  List<String> kinds,
});

/// One answer file of the story spike, read.
typedef Answer = ({
  String file,
  String model,
  String prompt,
  String flow,
  String language,
  bool failed,
  Map<String, int> needs,
  DraftStory? story,
});

/// Every answer in `raw/`, sorted by path.
List<Answer> readAnswers([String? folder]) {
  final dir = folder ?? '$storyOut/raw';
  final files = Directory(dir)
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.json'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  return [
    for (final file in files)
      () {
        final json =
            jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
        final story = (json['repaired'] ?? json['first']);
        return (
          file: file.path.substring(dir.length + 1),
          model: json['model'] as String,
          prompt: json['promptId'] as String,
          flow: json['flow'] as String,
          language: json['language'] as String,
          failed: json['failure'] != null,
          needs: {
            for (final MapEntry(:key, :value)
                in ((json['needs'] as Map?) ?? const {}).entries)
              '$key': (value as num).toInt(),
          },
          story: story is Map<String, Object?> ? readStory(story) : null,
        );
      }(),
  ];
}

/// Rough seconds of a draft step on stage (a line at [ScriptLimits.wordsPerMinute], else its
/// seconds or one second): for timing stage effects from the scene start.
double _stepSeconds(DraftStep step) {
  if (step.action == 'say') {
    final words = step.text.trim().isEmpty
        ? 0
        : step.text.trim().split(RegExp(r'\s+')).length;
    return words * 60 / ScriptLimits.wordsPerMinute;
  }
  return step.seconds > 0 ? step.seconds : 1;
}

/// The effect steps of [answer], with their scene, place in the scene, rough start time from the
/// scene start and what they play together with.
List<EffectEntry> effectsOf(Answer answer) {
  final story = answer.story;
  if (story == null) return const [];
  final roles = {for (final c in story.cast) c.role.toLowerCase()};
  final out = <EffectEntry>[];
  for (final (s, scene) in story.scenes.indexed) {
    var at = 0.0;
    var groupStart = 0.0;
    for (final (i, step) in scene.steps.indexed) {
      if (!(step.withPrevious && i > 0)) groupStart = at;
      if (step.action == 'effect') {
        final who = step.who.trim();
        final target = who.isEmpty ||
                who == 'stage' ||
                who == 'narrator' ||
                !roles.contains(who.toLowerCase())
            ? 'stage'
            : 'figure';
        final text = step.text.trim().toLowerCase();
        final checked = effectTable[text];
        final kinds = [
          for (final kind in checked ?? wishKinds(text))
            // A shake of the whole stage: every figure shakes.
            target == 'stage' && kind == 'figure-shake' ? 'stage-shake' : kind,
        ];
        String? together;
        if (step.withPrevious && i > 0) {
          final before = scene.steps[i - 1];
          together = '${before.action} ${before.who}';
        } else if (i + 1 < scene.steps.length &&
            scene.steps[i + 1].withPrevious) {
          final after = scene.steps[i + 1];
          together = '${after.action} ${after.who}';
        }
        out.add((
          model: answer.model,
          prompt: answer.prompt,
          flow: answer.flow,
          language: answer.language,
          scene: s,
          step: i,
          steps: scene.steps.length,
          atSeconds: double.parse(groupStart.toStringAsFixed(1)),
          who: who,
          target: target,
          text: step.text.trim(),
          kinds: kinds,
          checked: checked != null,
          together: together,
        ));
      }
      final length = _stepSeconds(step);
      at = step.withPrevious && i > 0
          ? (groupStart + length > at ? groupStart + length : at)
          : at + length;
    }
  }
  return out;
}

/// The non-empty stage wishes of [answer].
List<WishEntry> wishesOf(Answer answer) => [
      for (final (s, scene) in (answer.story?.scenes ?? const []).indexed)
        if (scene.stageWish.trim().isNotEmpty)
          (
            model: answer.model,
            prompt: answer.prompt,
            flow: answer.flow,
            language: answer.language,
            scene: s,
            text: scene.stageWish.trim(),
            kinds: wishKinds(scene.stageWish),
          ),
    ];

/// The evaluation's counts (story-generation.md, "Format needs"): flow c answers without a
/// failure that have the need, read from each answer's stored `needs`.
Map<String, int> evaluationCounts(List<Answer> answers) {
  const keys = {
    'sparkle': 'a stage effect (sparkle, magic)',
    'light': 'a stage effect (light: day, night)',
    'weather': 'a stage effect (weather)',
    'other': 'a stage effect (other)',
    'figure': 'an action effect on a figure',
    'wishes': 'a stage wish',
  };
  return {
    for (final MapEntry(:key, :value) in keys.entries)
      key: answers
          .where(
              (a) => a.flow == 'c' && !a.failed && a.needs.containsKey(value))
          .length,
  };
}

/// The same counts by target as written: a stage effect is one whose `who` is the stage, the
/// narrator or no cast role; the evaluation's mapping also counted a cast role over its 4-role
/// cap as the stage.
Map<String, int> countsByTarget(List<Answer> answers) {
  String coarse(String text) {
    // The evaluation's coarse rule (story_spike_records.dart, `_effectKind`).
    if (RegExp(r'night|dark|nacht|dunkel|day|morning|tag|sun|sonne|light|licht')
        .hasMatch(text)) {
      return 'light';
    }
    if (RegExp(
            r'rain|storm|thunder|lightning|snow|wind|regen|gewitter|blitz|donner|schnee|wolke|cloud')
        .hasMatch(text)) {
      return 'weather';
    }
    if (RegExp(
            r'sparkle|glitter|glitz|magic|zauber|funkel|glow|leucht|rainbow|regenbogen')
        .hasMatch(text)) {
      return 'sparkle';
    }
    return 'other';
  }

  final counts = <String, int>{};
  for (final answer in answers.where((a) => a.flow == 'c' && !a.failed)) {
    final kinds = {
      for (final e in effectsOf(answer))
        e.target == 'figure' ? 'figure' : coarse(e.text.toLowerCase()),
      if (wishesOf(answer).isNotEmpty) 'wishes',
    };
    for (final kind in kinds) {
      counts[kind] = (counts[kind] ?? 0) + 1;
    }
  }
  return counts;
}

/// The flow c answers where the two counts disagree, with the reason.
List<String> countDifferences(List<Answer> answers) => [
      for (final answer in answers.where((a) => a.flow == 'c' && !a.failed))
        for (final e in effectsOf(answer))
          if (e.target == 'figure' &&
              !answer.needs.containsKey('an action effect on a figure'))
            '${answer.file}: "${e.text}" on ${e.who}, a cast role over the '
                'spike mapping\'s 4-role cap, counted as a stage effect',
    ];

Map<String, int> _tally(Iterable<String> keys) {
  final out = <String, int>{};
  for (final key in keys) {
    out[key] = (out[key] ?? 0) + 1;
  }
  return Map.fromEntries(
      out.entries.toList()..sort((a, b) => b.value.compareTo(a.value)));
}

/// The whole inventory as JSON.
Map<String, Object?> buildInventory(List<Answer> answers) {
  final effects = [for (final a in answers) ...effectsOf(a)];
  final wishes = [for (final a in answers) ...wishesOf(a)];
  Map<String, Object?> by(
          String Function(({String language, String model})) key) =>
      {
        for (final group in {
          for (final e in effects) key((language: e.language, model: e.model)),
          for (final w in wishes) key((language: w.language, model: w.model)),
        })
          group: {
            'stage effects': _tally([
              for (final e in effects)
                if (e.target == 'stage' &&
                    key((language: e.language, model: e.model)) == group)
                  ...e.kinds,
            ]),
            'figure effects': _tally([
              for (final e in effects)
                if (e.target == 'figure' &&
                    key((language: e.language, model: e.model)) == group)
                  ...e.kinds,
            ]),
            'stage wishes': _tally([
              for (final w in wishes)
                if (key((language: w.language, model: w.model)) == group)
                  ...w.kinds,
            ]),
          },
      };
  return {
    'about': 'Effect requests and stage wishes of the story spike\'s answers '
        '(docs/evaluations/story-generation/raw/), mapped to effect kinds '
        '(plan effects-spike, T1; test/eval/story_effects_inventory.dart).',
    'answers': answers.length,
    'answersWithAStory': answers.where((a) => a.story != null).length,
    'evaluationCounts': evaluationCounts(answers),
    'countsByTarget': countsByTarget(answers),
    'countDifferences': countDifferences(answers),
    'totals': {
      'effect steps': effects.length,
      'stage effect steps': effects.where((e) => e.target == 'stage').length,
      'figure effect steps': effects.where((e) => e.target == 'figure').length,
      'stage wishes': wishes.length,
      'unchecked effect texts': [
        for (final e in effects)
          if (!e.checked) e.text,
      ],
    },
    'stage effects by kind': _tally([
      for (final e in effects)
        if (e.target == 'stage') ...e.kinds,
    ]),
    'figure effects by kind': _tally([
      for (final e in effects)
        if (e.target == 'figure') ...e.kinds,
    ]),
    'stage wishes by kind': _tally([for (final w in wishes) ...w.kinds]),
    'strength words': _tally([
      for (final e in effects) ..._words(e.text, strengthWords),
      for (final w in wishes) ..._words(w.text, strengthWords),
    ]),
    'timing words': _tally([
      for (final e in effects) ..._words(e.text, timingWords),
      for (final w in wishes) ..._words(w.text, timingWords),
    ]),
    'together with': _tally([
      for (final e in effects)
        if (e.together case final t?) t.split(' ').first,
    ]),
    'position in the scene': _tally([
      for (final e in effects)
        e.steps <= 1
            ? 'only step'
            : switch (e.step / (e.steps - 1)) {
                < 0.34 => 'start',
                < 0.67 => 'middle',
                _ => 'end',
              },
    ]),
    'by language': by((k) => k.language),
    'by model': by((k) => k.model),
    'effects': [
      for (final e in effects)
        {
          'model': e.model,
          'prompt': e.prompt,
          'flow': e.flow,
          'language': e.language,
          'scene': e.scene,
          'step': e.step,
          'steps': e.steps,
          'atSeconds': e.atSeconds,
          'who': e.who,
          'target': e.target,
          'text': e.text,
          'kinds': e.kinds,
          if (e.together != null) 'together': e.together,
        },
    ],
    'wishes': [
      for (final w in wishes)
        {
          'model': w.model,
          'prompt': w.prompt,
          'flow': w.flow,
          'language': w.language,
          'scene': w.scene,
          'text': w.text,
          'kinds': w.kinds,
        },
    ],
  };
}
