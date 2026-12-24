// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:kritzel_theater/features/stories/stories.dart'
    show EffectId, EffectIds;

import 'story_spike_records.dart';
import 'story_modifiers.dart';

// The story modifiers spike's cheap automatic signals (plan story-modifiers-spike, Decision 3):
// per answer its size, mood, effects, punctuation, rhymes and marker words; per modifier how
// they differ from the same input's unmodified story, against the noise floor of two answers to
// the same request. The rubric the report scores by reading sits next to these numbers.

/// One recorded answer of the modifiers runs, as written (the repaired one where repaired).
final class ModifierAnswer {
  ModifierAnswer({
    required this.model,
    required this.promptId,
    required this.input,
    required this.what,
    required this.language,
    required this.valid,
    required this.validFirst,
    required this.costUsd,
    required this.writingMs,
    required this.story,
    this.tone,
    this.genre,
    this.seed,
    this.noPrompt = false,
  });

  final String model, promptId, input, language;

  /// The run part of the id: `base`, `again`, `blank`, `tone-funny`, …
  final String what;
  final String? tone, genre, seed;
  final bool noPrompt;
  final bool valid, validFirst;
  final double costUsd;
  final int writingMs;
  final DraftStory? story;
}

/// Every answer under [dir] (`raw/<model>/<prompt>-c.json`).
List<ModifierAnswer> readModifierAnswers([String? dir]) {
  final root = Directory(dir ?? '$modifiersOut/raw');
  if (!root.existsSync()) return const [];
  final files = root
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
        final id = json['promptId']! as String;
        final split = id.indexOf('__');
        final story = json['repaired'] ?? json['first'];
        return ModifierAnswer(
          model: json['model']! as String,
          promptId: id,
          input: split < 0 ? id : id.substring(0, split),
          what: split < 0 ? id : id.substring(split + 2),
          language: json['language']! as String,
          valid: json['validFirst'] == true || json['validRepaired'] == true,
          validFirst: json['validFirst'] == true,
          costUsd: (json['costUsd'] as num?)?.toDouble() ?? 0,
          writingMs: (json['writingMs'] as num?)?.toInt() ?? 0,
          story: story is Map<String, Object?> ? readStory(story) : null,
          tone: json['tone'] as String?,
          genre: json['genre'] as String?,
          seed: json['seed'] as String?,
          noPrompt: json['noPrompt'] == true,
        );
      }(),
  ];
}

/// Words (stems, lowercase) that mark a modifier in a story's text, German and English. A
/// rough count, read next to the rubric, never alone.
const markerWords = <String, List<String>>{
  'funny': [
    'lach',
    'laugh',
    'haha',
    'hihi',
    'kicher',
    'giggl',
    'witz',
    'joke',
    'lustig',
    'funny',
    'silly',
    'albern',
    'quatsch',
    'hoppla',
    'oops',
    'kitzel',
    'tickl',
    'prust'
  ],
  'exciting': [
    'schnell',
    'quick',
    'hurry',
    'beeil',
    'achtung',
    'look out',
    'gefahr',
    'danger',
    'plötzlich',
    'sudden',
    'renn',
    'run',
    'rette',
    'rescue',
    'geschafft',
    'did it',
    'gerade noch',
    'just in time'
  ],
  'calm': [
    'schlaf',
    'sleep',
    'gute nacht',
    'good night',
    'goodnight',
    'leise',
    'quiet',
    'softly',
    'sanft',
    'gentle',
    'müde',
    'tired',
    'gähn',
    'yawn',
    'ruh',
    'rest',
    'kuschel',
    'snuggl'
  ],
  'spooky': [
    'dunkel',
    'dark',
    'schatten',
    'shadow',
    'geräusch',
    'noise',
    'gespenst',
    'ghost',
    'unheimlich',
    'spooky',
    'grusel',
    'creep',
    'knarr',
    'creak',
    'huh',
    'wer ist da',
    'who is there',
    "who's there",
    'flüster',
    'whisper'
  ],
  'sadHopeful': [
    'traurig',
    'sad',
    'allein',
    'alone',
    'vermiss',
    'miss',
    'wein',
    'cry',
    'tröst',
    'comfort',
    'träne',
    'tear',
    'einsam',
    'lonely',
    'hoffnung',
    'hope'
  ],
  'cozy': [
    'zusammen',
    'together',
    'kuschel',
    'cuddl',
    'teil',
    'share',
    'umarm',
    'hug',
    'warm',
    'gemütlich',
    'cosy',
    'cozy',
    'tee',
    'tea',
    'decke',
    'blanket',
    'lieb',
    'love'
  ],
  'serious': [
    'ernst',
    'serious',
    'nachdenk',
    'think',
    'überleg',
    'wichtig',
    'important',
    'problem',
    'sorge',
    'worr',
    'verantwort',
    'responsib',
  ],
  'dreamy': [
    'zauber',
    'magic',
    'glitzer',
    'sparkl',
    'glitter',
    'schweb',
    'float',
    'leucht',
    'glow',
    'stern',
    'star',
    'wunder',
    'wonder',
    'träum',
    'dream',
    'funkel',
    'twinkl'
  ],
  'fairyTale': [
    'es war einmal',
    'once upon a time',
    'glücklich',
    'happily',
    'ever after',
    'zauber',
    'magic',
    'wunsch',
    'wünsch',
    'wish',
    'fee',
    'fairy',
    'königreich',
    'kingdom',
    'drei mal',
    'dreimal',
    'three times'
  ],
  'adventure': [
    'abenteuer',
    'adventure',
    'aufbruch',
    'set out',
    'los geht',
    "let's go",
    'reise',
    'journey',
    'weg',
    'way',
    'karte',
    'map',
    'schatz',
    'treasure',
    'zurück',
    'back home',
    'brücke',
    'bridge'
  ],
  'slapstick': [
    'plumps',
    'bumm',
    'boing',
    'autsch',
    'ouch',
    'oops',
    'hoppla',
    'crash',
    'stolper',
    'trip',
    'rutsch',
    'slip',
    'bonk',
    'platsch',
    'splash',
    'wackel',
    'wobbl',
    'purzel',
    'tumbl'
  ],
  'everyday': [
    'aufräum',
    'tidy',
    'anzieh',
    'dress',
    'wart',
    'wait',
    'besuch',
    'visit',
    'essen',
    'eat',
    'zähne',
    'teeth',
    'frühstück',
    'breakfast',
    'schule',
    'school',
    'einkauf',
    'shop',
    'waschen',
    'wash'
  ],
  'detective': [
    'spur',
    'clue',
    'hinweis',
    'detektiv',
    'detective',
    'rätsel',
    'riddle',
    'mystery',
    'geheimnis',
    'verschwunden',
    'missing',
    'gelöst',
    'solved',
    'lupe',
    'magnif',
    'verdächtig',
    'suspect'
  ],
  'fable': [
    'lehre',
    'lesson',
    'gelernt',
    'learn',
    'moral',
    'merk',
    'wichtig ist',
    'what matters',
    'nächstes mal',
    'next time'
  ],
  'musical': [
    'sing',
    'lied',
    'song',
    'la la',
    'lala',
    'tralala',
    'melod',
    'tanz',
    'danc',
    '♪'
  ],
  'rhyme': [],
  'unbearablyBoring': [
    'langweil',
    'boring',
    'bored',
    'seufz',
    'sigh',
    'gähn',
    'yawn',
    'nichts passiert',
    'nothing happens',
    'nothing happened',
    'immer noch',
    'still',
    'wie spannend',
    'how exciting',
    'grau',
    'grey',
    'gray'
  ],
};

/// The cheap signals of one story.
final class StorySignals {
  StorySignals(this.story) {
    final says = [
      for (final scene in story.scenes)
        for (final step in scene.steps)
          if (step.action == 'say' && step.text.trim().isNotEmpty) step,
    ];
    lines = says.length;
    narration = says.where((s) => s.who == 'narrator').length;
    final text = says.map((s) => s.text).join('\n');
    words = _words(text).length;
    exclamations = '!'.allMatches(text).length;
    questions = '?'.allMatches(text).length;
    rhymeShare = _rhymeShare([for (final s in says) s.text]);
    final all = [
      story.title,
      for (final o in story.outline) o.summary,
      text,
    ].join('\n').toLowerCase();
    markers = {
      for (final MapEntry(:key, :value) in markerWords.entries)
        key: value.fold<int>(0, (n, w) => n + _count(all, w)),
    };
    contentWords = {
      for (final w in _words(text.toLowerCase()))
        if (w.runes.length >= 4) w,
    };
    for (final scene in story.scenes) {
      for (final step in scene.steps) {
        switch (step.action) {
          case 'effect':
            final kind = stageEffectOf(step.text);
            if (step.who == 'stage' || step.who.isEmpty) {
              stageEffects.add(_wordOf(kind));
            } else {
              final figure = figureEffectOf(step.text);
              figureEffects.add(_wordOf(figure ?? kind));
            }
          case 'bounce' || 'wiggle' || 'spin' || 'turn' || 'grow':
            moves++;
          case 'move' || 'enter' || 'exit':
            walks++;
          default:
        }
      }
    }
  }

  final DraftStory story;
  late final int lines, narration, words, exclamations, questions;
  late final double rhymeShare;
  late final Map<String, int> markers;
  late final Set<String> contentWords;
  final stageEffects = <String>[];
  final figureEffects = <String>[];
  var moves = 0, walks = 0;

  int get scenes => story.scenes.length;
  String? get mood => story.mood;

  /// Marker words of [modifier] per 100 spoken words.
  double markerRate(String modifier) =>
      words == 0 ? 0 : (markers[modifier] ?? 0) * 100 / words;
}

List<String> _words(String text) => [
      for (final w in text.split(RegExp(r"[^\p{L}\p{N}']+", unicode: true)))
        if (w.isNotEmpty) w,
    ];

int _count(String text, String word) {
  if (word.contains(' ')) return word.allMatches(text).length;
  // Stems match at a word start ("lach" in "lachte", not in "flach").
  return RegExp('(?<![\\p{L}])${RegExp.escape(word)}', unicode: true)
      .allMatches(text)
      .length;
}

/// The share of neighbouring lines whose last words rhyme (same last two letters after the
/// last vowel group, or the same last three letters).
double _rhymeShare(List<String> lines) {
  String? ending(String line) {
    final words = _words(line.toLowerCase());
    if (words.isEmpty) return null;
    final w = words.last;
    final m = RegExp(r'[aeiouyäöü]+[^aeiouyäöü]*$').firstMatch(w);
    return m?.group(0) ?? (w.length >= 3 ? w.substring(w.length - 3) : w);
  }

  if (lines.length < 2) return 0;
  var rhymes = 0;
  for (var i = 1; i < lines.length; i++) {
    final a = ending(lines[i - 1]), b = ending(lines[i]);
    final wa = _words(lines[i - 1].toLowerCase()),
        wb = _words(lines[i].toLowerCase());
    if (a != null &&
        a == b &&
        wa.isNotEmpty &&
        wb.isNotEmpty &&
        wa.last != wb.last) {
      rhymes++;
    }
  }
  return rhymes / (lines.length - 1);
}

/// Jaccard distance of two stories' content words (0 = the same words, 1 = none shared).
double wordDistance(StorySignals a, StorySignals b) {
  final union = a.contentWords.union(b.contentWords);
  if (union.isEmpty) return 0;
  return 1 - a.contentWords.intersection(b.contentWords).length / union.length;
}

double _mean(Iterable<num> values) => values.isEmpty
    ? 0
    : values.fold<double>(0, (s, v) => s + v) / values.length;

/// The modifiers' signals: per run part (`base`, `tone-funny`, …) the means over its valid
/// answers, the distance to the same input's and model's base (or blank) story, the marker rate
/// against the base, and the moods chosen.
Map<String, Object?> modifierSignals(List<ModifierAnswer> answers) {
  final valid = [
    for (final a in answers)
      if (a.valid && a.story != null) (a, StorySignals(a.story!)),
  ];
  final byKey = {for (final (a, s) in valid) '${a.model}|${a.promptId}': s};
  StorySignals? reference(ModifierAnswer a) {
    final what = a.noPrompt
        ? (a.what == 'blank' ? 'blank-again' : 'blank')
        : (a.what == 'base' ? 'again' : 'base');
    return byKey['${a.model}|${a.input}__$what'];
  }

  final groups = <String, List<(ModifierAnswer, StorySignals)>>{};
  for (final entry in valid) {
    groups.putIfAbsent(entry.$1.what, () => []).add(entry);
  }
  final all = <String, List<ModifierAnswer>>{};
  for (final a in answers) {
    all.putIfAbsent(a.what, () => []).add(a);
  }
  String? markerOf(String what) {
    for (final kind in ['tone', 'genre']) {
      if (what.startsWith('$kind-') && !what.contains('-genre-')) {
        final id = what
            .substring(kind.length + 1)
            .replaceAll(RegExp(r'-(v2|r1|r2)$'), '');
        if (markerWords.containsKey(id)) return id;
      }
    }
    return null;
  }

  final out = <String, Object?>{};
  for (final what in all.keys.toList()..sort()) {
    final group = groups[what] ?? const [];
    final marker = markerOf(what);
    final distances = <double>[];
    final markerGains = <double>[];
    var markerUp = 0, markerPairs = 0;
    final rhymeGains = <double>[];
    for (final (a, s) in group) {
      final ref = reference(a);
      if (ref == null) continue;
      distances.add(wordDistance(s, ref));
      rhymeGains.add(s.rhymeShare - ref.rhymeShare);
      if (marker != null) {
        markerPairs++;
        final gain = s.markerRate(marker) - ref.markerRate(marker);
        markerGains.add(gain);
        if (gain > 0) markerUp++;
      }
    }
    final moods = <String, int>{};
    for (final (_, s) in group) {
      final mood = s.mood ?? 'none';
      moods[mood] = (moods[mood] ?? 0) + 1;
    }
    final effects = <String, int>{};
    for (final (_, s) in group) {
      for (final e in [...s.stageEffects, ...s.figureEffects]) {
        effects[e] = (effects[e] ?? 0) + 1;
      }
    }
    final scenesByModel = <String, Map<String, int>>{};
    for (final (a, s) in group) {
      final counts = scenesByModel.putIfAbsent(a.model, () => {});
      counts['${s.scenes}'] = (counts['${s.scenes}'] ?? 0) + 1;
    }
    final runs = all[what]!;
    double round(double v) => (v * 1000).round() / 1000;
    out[what] = {
      'answers': runs.length,
      'valid': runs.where((a) => a.valid).length,
      'validFirst': runs.where((a) => a.validFirst).length,
      'costUsd': (_mean(runs.map((a) => a.costUsd)) * 100000).round() / 100000,
      'writingMs': _mean(runs.map((a) => a.writingMs)).round(),
      'scenes': round(_mean(group.map((e) => e.$2.scenes))),
      'scenesByModel': scenesByModel,
      'lines': round(_mean(group.map((e) => e.$2.lines))),
      'narrationShare': round(_mean(
          group.map((e) => e.$2.lines == 0 ? 0 : e.$2.narration / e.$2.lines))),
      'words': round(_mean(group.map((e) => e.$2.words))),
      'exclamationsPerLine': round(_mean(group
          .map((e) => e.$2.lines == 0 ? 0 : e.$2.exclamations / e.$2.lines))),
      'questionsPerLine': round(_mean(
          group.map((e) => e.$2.lines == 0 ? 0 : e.$2.questions / e.$2.lines))),
      'rhymeShare': round(_mean(group.map((e) => e.$2.rhymeShare))),
      'moves': round(_mean(group.map((e) => e.$2.moves))),
      'effects': round(_mean(group
          .map((e) => e.$2.stageEffects.length + e.$2.figureEffects.length))),
      'effectKinds': Map.fromEntries(
          effects.entries.toList()..sort((a, b) => b.value.compareTo(a.value))),
      'moods': moods,
      'distanceToReference': round(_mean(distances)),
      'pairs': distances.length,
      if (rhymeGains.isNotEmpty) 'rhymeGain': round(_mean(rhymeGains)),
      if (marker != null) ...{
        'marker': marker,
        'markerRate': round(_mean(group.map((e) => e.$2.markerRate(marker)))),
        'markerGain': round(_mean(markerGains)),
        'markerUpShare':
            markerPairs == 0 ? null : round(markerUp / markerPairs),
      },
    };
  }
  // The base's marker rate per modifier: what each modifier's rate is compared with.
  final base = groups['base'] ?? const [];
  out['baseMarkerRates'] = {
    for (final m in markerWords.keys)
      m: (_mean(base.map((e) => e.$2.markerRate(m))) * 1000).round() / 1000,
  };
  out['spentUsd'] =
      (answers.fold<double>(0, (s, a) => s + a.costUsd) * 10000).round() /
          10000;
  out['answers'] = answers.length;
  return out;
}

/// A story as plain text to read (the rubric): title, mood, scenes with their lines, effects and
/// stage wishes.
/// With [compact], movements are left out (the rubric reads lines and effects).
String readable(DraftStory story, {bool compact = false}) {
  final out = StringBuffer('# ${story.title} (mood ${story.mood})\n');
  for (final scene in story.scenes) {
    out.writeln('## scene ${scene.number} at ${scene.place}');
    for (final step in scene.steps) {
      switch (step.action) {
        case 'say':
          out.writeln('${step.who}: ${step.text}');
        case 'effect':
          out.writeln('[effect ${step.who}: ${step.text}]');
        case 'wait' || null:
          break;
        case 'move' || 'enter' || 'exit' || 'turn' when compact:
          break;
        default:
          out.writeln('[${step.action} ${step.who}'
              '${step.amount == 0 ? '' : ' ${math.max(step.amount, 0)}'}]');
      }
    }
    if (scene.stageWish.isNotEmpty) out.writeln('[wish: ${scene.stageWish}]');
  }
  return out.toString();
}

// ---------------------------------------------------------------------------------------------
// Round 2 (plan modifiers-round-2): the app writer's records, the round-1-against-round-2
// distance, and the reading rubric.

/// [answer] with every step that holds `parts` (steps played together) replaced by its parts,
/// so a line inside them counts.
Map<String, Object?> flattenParts(Map<String, Object?> answer) {
  List<Object?> flat(Object? steps) => [
        if (steps is List)
          for (final step in steps)
            if (step is Map &&
                step['parts'] is List &&
                (step['parts'] as List).isNotEmpty)
              ...flat(step['parts'])
            else
              step,
      ];
  return {
    ...answer,
    if (answer['scenes'] is List)
      'scenes': [
        for (final scene in answer['scenes']! as List)
          if (scene is Map)
            {...scene.cast<String, Object?>(), 'steps': flat(scene['steps'])}
          else
            scene,
      ],
  };
}

/// Every write job the runner recorded under [dir] (`raw/<model>/<prompt>-write.json`), as
/// [ModifierAnswer]s (the story is the last answer: the repaired one where repaired).
List<ModifierAnswer> readRound2Answers([String? dir]) {
  final root = Directory(dir ?? '$round2Out/raw');
  if (!root.existsSync()) return const [];
  final files = root
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('-write.json'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  return [
    for (final file in files)
      () {
        final json =
            jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
        final id = json['prompt']! as String;
        final split = id.indexOf('__');
        final answers = [
          for (final call in (json['callLog'] as List? ?? const []))
            if (call is Map && call['answer'] is Map<String, Object?>)
              call['answer']! as Map<String, Object?>,
        ];
        final valid = json['valid'] == true;
        final variant = json['variant'] as String?;
        String? idOf(String kind) =>
            variant != null && variant.startsWith('$kind:')
                ? variant.substring(kind.length + 1, variant.indexOf('@'))
                : json[kind] as String?;
        return ModifierAnswer(
          model: json['model']! as String,
          promptId: id,
          input: split < 0 ? id : id.substring(0, split),
          what: split < 0 ? id : id.substring(split + 2),
          language: json['language']! as String,
          valid: valid,
          validFirst: valid && json['repaired'] != true,
          costUsd: (json['costUsd'] as num?)?.toDouble() ?? 0,
          writingMs: (json['latencyMs'] as num?)?.toInt() ?? 0,
          story: valid && answers.isNotEmpty
              ? readStory(flattenParts(answers.last))
              : null,
          tone: idOf('tone'),
          genre: json['genre'] as String?,
          seed: idOf('seed'),
          noPrompt: json['noPrompt'] == true,
        );
      }(),
  ];
}

/// Per round-2 candidate (`tone-funny-r2` …): the mean word distance between its story and
/// round 1's (`-r1`) on the same input and model, and how many pairs.
Map<String, Object?> roundDistances(List<ModifierAnswer> answers) {
  final byKey = {
    for (final a in answers)
      if (a.valid && a.story != null)
        '${a.model}|${a.promptId}': StorySignals(a.story!),
  };
  final out = <String, List<double>>{};
  for (final a in answers) {
    if (!a.what.contains('-r2')) continue;
    final r2 = byKey['${a.model}|${a.promptId}'];
    final r1 = byKey['${a.model}|${a.promptId.replaceFirst('-r2', '-r1')}'];
    if (r1 == null || r2 == null) continue;
    out.putIfAbsent(a.what, () => []).add(wordDistance(r1, r2));
  }
  return {
    for (final MapEntry(:key, :value) in out.entries)
      key: {
        'distance': (_mean(value) * 1000).round() / 1000,
        'pairs': value.length,
      },
  };
}

/// The reading rubric (Decision 3): each 0–2.
const rubricCriteria = ['twist', 'stakes', 'memorable', 'fit', 'childFriendly'];

/// The blind reading of [group] (a run part without its round, e.g. `tone-funny` or
/// `seed-race`; a part without rounds, e.g. `base`, is read as it is): every valid story under
/// a code that hides its round, the two rounds' stories of one input and model next to each
/// other in a shuffled order. Returns the text to read and the key (code → `model|promptId`)
/// the scores are resolved with.
({String text, Map<String, String> key}) blindReading(
    List<ModifierAnswer> answers, String group,
    {int seed = 2}) {
  final random = math.Random(
      seed * 7919 + group.codeUnits.fold(0, (h, c) => (h * 31 + c) & 0xffffff));
  String stem(String what) => what.replaceAll(RegExp(r'-(r1|r2)$'), '');
  final mine = [
    for (final a in answers)
      if (a.valid && a.story != null && stem(a.what) == group) a,
  ];
  final byPair = <String, List<ModifierAnswer>>{};
  for (final a in mine) {
    byPair.putIfAbsent('${a.model}|${a.input}', () => []).add(a);
  }
  final out = StringBuffer();
  final key = <String, String>{};
  const letters = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
  for (final pair in byPair.keys.toList()..sort()) {
    final stories = byPair[pair]!..shuffle(random);
    for (final a in stories) {
      String code;
      do {
        code = String.fromCharCodes([
          for (var i = 0; i < 4; i++)
            letters.codeUnitAt(random.nextInt(letters.length)),
        ]);
      } while (key.containsKey(code));
      key[code] = '${a.model}|${a.promptId}';
      out
        ..writeln('===== $code · ${a.input} · ${a.language}')
        ..writeln(readable(a.story!, compact: true));
    }
  }
  return (text: out.toString(), key: key);
}

/// The rubric's record from the session's [scores] (code → the criteria's scores and a note)
/// and the blind [key]: `model|promptId` → the scores, their sum and the note.
Map<String, Object?> resolveRubric(
        Map<String, Object?> scores, Map<String, String> key) =>
    {
      for (final MapEntry(key: code, :value) in scores.entries)
        if (key[code] case final story?)
          story: () {
            final entry = value! as Map<String, Object?>;
            final numbers = [
              for (final c in rubricCriteria) (entry[c]! as num).toInt(),
            ];
            for (final n in numbers) {
              if (n < 0 || n > 2) throw RangeError.range(n, 0, 2, code);
            }
            return {
              for (final (i, c) in rubricCriteria.indexed) c: numbers[i],
              'sum': numbers.fold<int>(0, (s, n) => s + n),
              if (entry['note'] case final String note) 'note': note,
            };
          }(),
    };

/// Per run part: the rubric's means over the stories scored ([rubric] from [resolveRubric]).
Map<String, Object?> rubricMeans(Map<String, Object?> rubric) {
  final byWhat = <String, List<Map<String, Object?>>>{};
  for (final MapEntry(:key, :value) in rubric.entries) {
    final prompt = key.split('|').last;
    final what = prompt.substring(prompt.indexOf('__') + 2);
    byWhat.putIfAbsent(what, () => []).add(value! as Map<String, Object?>);
  }
  return {
    for (final what in byWhat.keys.toList()..sort())
      what: {
        'stories': byWhat[what]!.length,
        for (final c in [...rubricCriteria, 'sum'])
          c: (_mean(byWhat[what]!.map((e) => e[c]! as num)) * 100).round() /
              100,
      },
  };
}

/// The v5 effect word of [id] (the last word, `night`/`day` for the changes of light), or
/// `other`.
String _wordOf(EffectId? id) => switch (id) {
      null => 'other',
      EffectIds.dayToNight => 'night',
      EffectIds.nightToDay => 'day',
      EffectIds.lightWarm => 'light',
      EffectIds.figureFallOver => 'fallOver',
      _ => id.word,
    };
