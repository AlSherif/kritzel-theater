// SPDX-License-Identifier: AGPL-3.0-or-later

import 'story_inputs.dart';

// The story modifiers spike's candidates and runs (plan story-modifiers-spike, T1): tones,
// genres and story seeds as the writer would send them, and the prompts each run kind derives
// from the story spike's inputs. Eval code only: the list the app uses moves to
// `stories/writing/domain` with the writer (plan script-author).

/// Where the modifiers spike's results go.
const modifiersOut = 'docs/evaluations/story-modifiers';

/// The tones tried (Decision 2: the plan's five plus the report's own picks, at most 8).
const tones = [
  StoryModifier(ModifierKind.tone, 'funny',
      en: 'Funny',
      de: 'Lustig',
      instruction: 'Make it funny: playful mix-ups, silly sounds and '
          'surprises a small child laughs at. The characters may tease each '
          'other kindly; nobody is mocked or hurt.'),
  StoryModifier(ModifierKind.tone, 'exciting',
      en: 'Exciting',
      de: 'Spannend',
      instruction: 'Make it exciting: a small problem or a race against time '
          'that builds up, a surprising turn, and a relieved, happy ending. '
          'Thrilling, never frightening.'),
  StoryModifier(ModifierKind.tone, 'calm',
      en: 'Calm, for bedtime',
      de: 'Ruhig, zum Einschlafen',
      instruction: 'Make it calm, like a bedtime story: slow and gentle, soft '
          'words, few big movements, and it ends with everyone resting or '
          'falling asleep.'),
  StoryModifier(ModifierKind.tone, 'spooky',
      en: 'A little spooky',
      de: 'Ein bisschen gruselig',
      instruction: 'Make it a little spooky but kind: shadows, strange noises '
          'or a mystery in the dark that turns out to be friendly and '
          'harmless. Nobody is hurt; the ending is cosy.'),
  StoryModifier(ModifierKind.tone, 'sadHopeful',
      en: 'A little sad, but hopeful',
      de: 'Ein bisschen traurig, aber hoffnungsvoll',
      instruction: 'Let it be a little sad but hopeful: someone misses '
          'something or feels alone, the others comfort them, and it ends '
          'warmly. Keep the sadness gentle.'),
  StoryModifier(ModifierKind.tone, 'cozy',
      en: 'Warm and cosy',
      de: 'Warm und gemütlich',
      instruction: 'Make it warm and cosy: friends caring for each other, '
          'small kind acts, sharing and being together. No big conflict.'),
  StoryModifier(ModifierKind.tone, 'serious',
      en: 'Serious',
      de: 'Ernst',
      instruction: 'Tell it seriously and thoughtfully: no jokes, the '
          'characters take a real small problem to heart, talk about it '
          'and find a good way out.'),
  StoryModifier(ModifierKind.tone, 'dreamy',
      en: 'Dreamy and magical',
      de: 'Verträumt und zauberhaft',
      instruction: 'Make it dreamy and magical: wonder, soft magic, things '
          'that float, glow or sparkle, and a gentle surprise.'),
];

/// Revised instructions tried after the first runs (slice 4), against the same base: `exciting`
/// changed the mood and pace every time but the plot only a little.
const revisedTones = [
  StoryModifier(ModifierKind.tone, 'exciting',
      en: 'Exciting',
      de: 'Spannend',
      instruction: 'Make it exciting: early on something goes wrong (a thing '
          'is lost, stuck, about to fall or to run away) and time is short; '
          'the characters hurry, try twice and nearly fail, and a clever idea '
          'saves the day at the last moment. Short, quick lines; thrilling, '
          'never frightening.'),
];

/// The genres tried (Decision 2: the plan's five plus the report's own picks, at most 8).
const genres = [
  StoryModifier(ModifierKind.genre, 'fairyTale',
      en: 'Fairy tale',
      de: 'Märchen',
      instruction: 'Tell it as a fairy tale: it begins "Once upon a time" '
          '(in the story\'s language), has a wish, a magic helper or a task '
          'tried three times, and ends happily ever after.'),
  StoryModifier(ModifierKind.genre, 'adventure',
      en: 'Adventure',
      de: 'Abenteuer',
      instruction: 'Make it an adventure: the characters set out to find or '
          'reach something, meet an obstacle on the way, solve it together '
          'and come back.'),
  StoryModifier(ModifierKind.genre, 'rhyme',
      en: 'In rhymes',
      de: 'In Reimen',
      instruction: 'Write the spoken lines in simple rhymes in the story\'s '
          'language: lines rhyme in pairs, with a steady, sing-song rhythm.'),
  StoryModifier(ModifierKind.genre, 'slapstick',
      en: 'Slapstick',
      de: 'Klamauk',
      instruction: 'Make it slapstick: tumbles, bumps, mix-ups and chases '
          'shown through movement (falls, spins, hops, wobbles), with a big '
          'funny finale. Nobody really gets hurt.'),
  StoryModifier(ModifierKind.genre, 'everyday',
      en: 'Everyday life',
      de: 'Alltag',
      instruction: 'Set it in everyday life: a small, real situation a child '
          'knows (tidying up, sharing, waiting, getting dressed, a visit), '
          'solved in a real way. No magic.'),
  StoryModifier(ModifierKind.genre, 'detective',
      en: 'Little detectives',
      de: 'Kleine Detektive',
      instruction: 'Make it a little detective story: something is missing '
          'or strange, the characters look for clues, ask questions and '
          'solve the riddle at the end.'),
  StoryModifier(ModifierKind.genre, 'fable',
      en: 'Fable with a lesson',
      de: 'Fabel mit Lehre',
      instruction: 'Tell it as a fable: one character makes a small mistake '
          'and learns from it; at the end the narrator says the lesson in '
          'one short sentence.'),
  StoryModifier(ModifierKind.genre, 'musical',
      en: 'With songs',
      de: 'Mit Liedern',
      instruction: 'Make it a little musical: at the important moments the '
          'characters sing a short song, two to four short rhyming lines, one '
          'line per step; the narrator says who starts to sing.'),
];

/// The story seeds for a family without an idea (Decision 2: ten, German and English).
const seeds = [
  StoryModifier(ModifierKind.seed, 'lostAndFound',
      en: 'Something lost is found',
      de: 'Etwas Verlorenes wird gefunden',
      instruction: 'One character loses something dear, the others help to '
          'look for it, and it turns up in an unexpected place.'),
  StoryModifier(ModifierKind.seed, 'birthdaySurprise',
      en: 'A birthday surprise',
      de: 'Eine Geburtstagsüberraschung',
      instruction: 'It is one character\'s birthday; the others secretly '
          'prepare a surprise, and something almost gives it away.'),
  StoryModifier(ModifierKind.seed, 'newFriend',
      en: 'A new friend',
      de: 'Ein neuer Freund',
      instruction: 'Someone new arrives or is shy; at first the others are '
          'unsure, then they find something they all like and become '
          'friends.'),
  StoryModifier(ModifierKind.seed, 'helpingHand',
      en: 'Someone needs help',
      de: 'Jemand braucht Hilfe',
      instruction: 'One character is stuck or cannot do something alone; '
          'the others try different ways to help until one works.'),
  StoryModifier(ModifierKind.seed, 'race',
      en: 'A race',
      de: 'Ein Wettrennen',
      instruction: 'The characters hold a race or a contest; something '
          'unexpected happens on the way, and in the end it matters more to '
          'be together than to win.'),
  StoryModifier(ModifierKind.seed, 'hideAndSeek',
      en: 'Hide and seek',
      de: 'Verstecken spielen',
      instruction: 'The characters play hide and seek; one hides so well that '
          'the others start to worry, and the finding is a happy surprise.'),
  StoryModifier(ModifierKind.seed, 'sharing',
      en: 'Sharing is hard',
      de: 'Teilen ist schwer',
      instruction: 'Two characters both want the same thing; they argue, '
          'then find a way to share it or take turns.'),
  StoryModifier(ModifierKind.seed, 'brave',
      en: 'Brave for the first time',
      de: 'Zum ersten Mal mutig',
      instruction: 'One character is afraid to do something for the first '
          'time; with a little help and encouragement they try, and it goes '
          'well.'),
  StoryModifier(ModifierKind.seed, 'wish',
      en: 'A wish comes true',
      de: 'Ein Wunsch geht in Erfüllung',
      instruction: 'One character makes a wish; it comes true in a '
          'surprising way, a little differently than expected.'),
  StoryModifier(ModifierKind.seed, 'weather',
      en: 'The weather changes everything',
      de: 'Das Wetter ändert alles',
      instruction: 'The characters have a plan, then the weather changes '
          '(rain, wind, snow or night falls), and they make the best of it.'),
];

/// Every modifier by kind and id.
StoryModifier modifier(ModifierKind kind, String id) => switch (kind) {
      ModifierKind.tone => tones,
      ModifierKind.genre => genres,
      ModifierKind.seed => seeds
    }
        .firstWhere((m) => m.id == id);

/// The base prompt per input (one per input, chosen without a tone or genre of its own, so a
/// modifier isn't fighting the prompt): five German, four English.
const basePromptIds = [
  'room-screen',
  'animals-party',
  'cat-hearts',
  'meadow-dance',
  'owl-branch',
  'princess-heart',
  'path-lost',
  'library-winter',
  'scan-home',
];

/// The inputs the seeds run on (no prompt; the base prompt's language): six of the nine.
const seedInputs = [
  'girl-in-her-room',
  'cat-by-tree-sideways',
  'family-on-meadow-sideways',
  'painted-owl-on-branch',
  'path-three-screens',
  'library-prompt-only',
];

/// The combinations tried: a tone with a genre on the base prompt, a seed with a tone.
const comboInputs = [
  'girl-in-her-room',
  'animals-in-enclosures',
  'painted-owl-on-branch'
];
const toneGenreCombos = [
  ('calm', 'fairyTale'),
  ('spooky', 'detective'),
  ('exciting', 'rhyme'),
  ('funny', 'fable'),
];
const seedToneCombos = [
  ('lostAndFound', 'spooky'),
  ('birthdaySurprise', 'calm')
];

/// What a modifiers run sends (`KRITZEL_STORY_MODIFIER_RUNS`).
enum ModifierRun {
  /// The base prompts without a modifier.
  base,

  /// The same again: how much two answers to the same request differ (the noise floor).
  again,

  /// No prompt, no seed (the seed inputs; the base prompt's language).
  blank,

  /// No prompt, no seed, again (the noise floor of the no-prompt case).
  blankAgain,

  /// Each tone on each base prompt.
  tones,

  /// Each genre on each base prompt.
  genres,

  /// Each seed without a prompt on the seed inputs.
  seeds,

  /// Tone with genre, and seed with tone, on the combo inputs.
  combos,

  /// The revised tone instructions ([revisedTones]) on each base prompt, as `tone-<id>-v2`.
  revised,
}

/// The id of a derived prompt: `<input>__<run>[-<modifier ids>]`, e.g.
/// `girl-in-her-room__tone-funny`.
String derivedId(String input, String what) => '${input}__$what';

/// The prompts [runs] derive from the base prompts of [prompts] (the story spike's list),
/// restricted to the given modifier ids (null: all) and inputs (null: all).
List<StoryPrompt> modifierPrompts(
  Set<ModifierRun> runs, {
  List<StoryPrompt> prompts = storyPrompts,
  Set<String>? toneIds,
  Set<String>? genreIds,
  Set<String>? seedIds,
  Set<String>? inputIds,
}) {
  final bases = [
    for (final id in basePromptIds) prompts.firstWhere((p) => p.id == id),
  ].where((p) => inputIds == null || inputIds.contains(p.input)).toList();
  final baseOf = {for (final p in bases) p.input: p};
  bool picked(StoryModifier m, Set<String>? ids) =>
      ids == null || ids.contains(m.id);
  StoryPrompt derive(StoryPrompt base, String what,
          {bool blank = false,
          StoryModifier? tone,
          StoryModifier? genre,
          StoryModifier? seed}) =>
      StoryPrompt(derivedId(base.input, what), base.input, base.language,
          blank ? '' : base.text,
          tests: [
            'base ${base.id}',
            if (blank) 'no prompt',
          ],
          tone: tone,
          genre: genre,
          seed: seed);
  final seedBases = [
    for (final input in seedInputs)
      if (baseOf[input] case final base?) base,
  ];
  return [
    if (runs.contains(ModifierRun.base))
      for (final b in bases) derive(b, 'base'),
    if (runs.contains(ModifierRun.again))
      for (final b in bases) derive(b, 'again'),
    if (runs.contains(ModifierRun.blank))
      for (final b in seedBases) derive(b, 'blank', blank: true),
    if (runs.contains(ModifierRun.blankAgain))
      for (final b in seedBases) derive(b, 'blank-again', blank: true),
    if (runs.contains(ModifierRun.tones))
      for (final b in bases)
        for (final t in tones)
          if (picked(t, toneIds)) derive(b, 'tone-${t.id}', tone: t),
    if (runs.contains(ModifierRun.genres))
      for (final b in bases)
        for (final g in genres)
          if (picked(g, genreIds)) derive(b, 'genre-${g.id}', genre: g),
    if (runs.contains(ModifierRun.seeds))
      for (final b in seedBases)
        for (final s in seeds)
          if (picked(s, seedIds))
            derive(b, 'seed-${s.id}', blank: true, seed: s),
    if (runs.contains(ModifierRun.revised))
      for (final b in bases)
        for (final t in revisedTones)
          if (picked(t, toneIds)) derive(b, 'tone-${t.id}-v2', tone: t),
    if (runs.contains(ModifierRun.combos))
      for (final input in comboInputs)
        if (baseOf[input] case final b?) ...[
          for (final (t, g) in toneGenreCombos)
            derive(b, 'tone-$t-genre-$g',
                tone: modifier(ModifierKind.tone, t),
                genre: modifier(ModifierKind.genre, g)),
          for (final (s, t) in seedToneCombos)
            derive(b, 'seed-$s-tone-$t',
                blank: true,
                seed: modifier(ModifierKind.seed, s),
                tone: modifier(ModifierKind.tone, t)),
        ],
  ];
}

/// The runs a modifiers eval sends, from its environment: the runs named in
/// `KRITZEL_STORY_MODIFIER_RUNS`; without them, the run of each id filter that is set
/// (`KRITZEL_STORY_TONES`, `_GENRES`, `_SEEDS`). With named runs the filters only filter, so a
/// filter never starts a paid run nobody asked for.
Set<ModifierRun> modifierRunsFrom(Map<String, String> env) {
  final named = {
    for (final r in (env['KRITZEL_STORY_MODIFIER_RUNS'] ?? '').split(','))
      if (r.trim().isNotEmpty) ModifierRun.values.byName(r.trim()),
  };
  if (named.isNotEmpty) return named;
  return {
    if (env['KRITZEL_STORY_TONES'] != null) ModifierRun.tones,
    if (env['KRITZEL_STORY_GENRES'] != null) ModifierRun.genres,
    if (env['KRITZEL_STORY_SEEDS'] != null) ModifierRun.seeds,
  };
}
