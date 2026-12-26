// SPDX-License-Identifier: AGPL-3.0-or-later

import '../features/stories/playwright/craft_deck_fixture.dart';

import 'story_eval.dart' show WriterPrompt;
import 'story_inputs.dart';

import '../support/test_photos.dart' show recordsDir;

// The story modifiers spike's candidates and runs (plan story-modifiers-spike, T1): tones,
// genres and story seeds as the writer would send them, and the prompts each run kind derives
// from the story spike's inputs. Eval code only: the list the app uses moves to
// `stories/writing/domain` with the writer (plan script-author).

/// Where the modifiers spike's results go.
final modifiersOut = recordsDir('docs/evaluations/story-modifiers');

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
  'kitchen-clock',
  'tanks-party',
  'dog-ball',
  'knights-dance',
  'elephant-grass',
  'robots-star',
  'way-lost',
  'library-winter',
  'scan-home',
];

/// The inputs the seeds run on (no prompt; the base prompt's language): six of the nine.
const seedInputs = [
  'boy-in-the-kitchen',
  'dog-on-a-rug-sideways',
  'knights-and-dragon-sideways',
  'painted-elephant-with-balloons',
  'way-three-screens',
  'library-prompt-only',
];

/// The combinations tried: a tone with a genre on the base prompt, a seed with a tone.
const comboInputs = [
  'boy-in-the-kitchen',
  'sea-animals-in-tanks',
  'painted-elephant-with-balloons'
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
/// `boy-in-the-kitchen__tone-funny`.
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

// ---------------------------------------------------------------------------------------------
// Round 2 (plan modifiers-round-2): refined texts per tone and story idea, written for a story
// worth telling (a goal and what stands in the way, a turn the listener doesn't see coming, a
// moment kids will repeat, an ending that pays off), measured against the app's texts (round 1)
// with the app's own writer, and new story ideas. Labels stay the app's for the variants.

/// Where round 2's results go.
final round2Out = '$modifiersOut/round-2';

/// Round 1's tone texts: the app's list before round 2 (the `-r1` jobs send them, so the runs
/// stay reproducible after the list took round 2's texts).
const round1Tones = [
  StoryModifier(ModifierKind.tone, 'funny',
      en: 'Funny',
      de: 'Lustig',
      instruction: 'Make it funny: playful mix-ups, silly sounds and '
          'surprises a small child laughs at. The characters may tease each '
          'other kindly; nobody is mocked or hurt.'),
  StoryModifier(ModifierKind.tone, 'exciting',
      en: 'Exciting',
      de: 'Spannend',
      instruction: 'Make it exciting: early on something goes wrong (a thing '
          'is lost, stuck, about to fall or to run away) and time is short; '
          'the characters hurry, try twice and nearly fail, and a clever idea '
          'saves the day at the last moment. Short, quick lines; thrilling, '
          'never frightening.'),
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
  StoryModifier(ModifierKind.tone, 'unbearablyBoring',
      en: 'Unbearably boring',
      de: 'Unerträglich langweilig',
      instruction: 'Make it so boring that it hurts, and funny again because '
          'of it: the narrator explains tiny, ordinary things at great length '
          'and with deep seriousness; for long stretches nothing happens at '
          'all; the characters notice how little happens, sigh and politely '
          'complain about it; every exciting setup (a strange noise, a closed '
          'door, a map) fizzles into nothing at once, and even what the '
          'family asks for happens in the dullest way possible; one tedious '
          'thing (a counted step, a remark said again) comes back again and '
          'again as a running gag. Grey clouds hang over every scene. Keep it '
          'kind and child-friendly, and still a whole story with a beginning '
          'and an end.'),
];

/// Round 1's story idea texts: the app's list before round 2.
const round1Seeds = [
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
  StoryModifier(ModifierKind.seed, 'rescue',
      en: 'Rescue',
      de: 'Die Rettung',
      instruction: 'Someone is trapped or in trouble (up high, in a hole, on '
          'the far side of water); the others hurry to the rescue, the first '
          'try fails, and a brave, clever idea brings everyone back safe.'),
  StoryModifier(ModifierKind.seed, 'fightTheDragon',
      en: 'Fight the dragon',
      de: 'Kampf gegen den Drachen',
      instruction: 'A dragon (or the biggest, wildest figure) blocks the way '
          'or guards something; the heroes face it with courage, tricks and '
          'wit. Nobody is hurt: in the end the dragon is outwitted, tamed or '
          'turns out to need a friend.'),
  StoryModifier(ModifierKind.seed, 'thatsMine',
      en: "That's mine!",
      de: 'Das gehört mir!',
      instruction: 'Two or more characters claim the same thing at the same '
          'moment, each sure it is theirs; the quarrel grows bigger and '
          'funnier until a surprise shows whose it really is, or that it '
          'belongs to everyone.'),
  StoryModifier(ModifierKind.seed, 'defense',
      en: 'Defense!',
      de: 'Verteidigung!',
      instruction: 'The characters must defend their place or a treasure '
          'against a playful invader (a gust of wind, a hungry animal, a '
          'rival team); they build, block and plan together, and their '
          'teamwork holds. A playful contest; nobody gets hurt.'),
  StoryModifier(ModifierKind.seed, 'attack',
      en: 'Attack!',
      de: 'Angriff!',
      instruction: 'The characters plan a cheeky, playful attack (a tickle '
          'raid, a pillow fight, a surprise splash, storming a sandcastle); '
          'it goes wonderfully right or wrong, and everyone laughs together '
          'at the end. Never mean; nobody gets hurt.'),
  StoryModifier(ModifierKind.seed, 'spellGoesWrong',
      en: 'A spell goes wrong',
      de: 'Ein Zauber geht schief',
      instruction: 'Someone tries a magic spell or a wish, but it goes wrong '
          'in a funny way (something shrinks, grows, swaps or floats away); '
          'they must undo it before it is too late.'),
  StoryModifier(ModifierKind.seed, 'swapped',
      en: 'Swapped!',
      de: 'Vertauscht!',
      instruction: 'Two characters swap places, jobs or voices (by magic or '
          'a dare) and find out how hard the other one\'s day is; at the end '
          'they swap back, a little wiser.'),
  StoryModifier(ModifierKind.seed, 'treasureMap',
      en: 'The treasure map',
      de: 'Die Schatzkarte',
      instruction: 'The characters find a treasure map; they follow its clues '
          'from place to place, solve a small riddle at each stop, and the '
          'treasure at the end is a surprise.'),
  StoryModifier(ModifierKind.seed, 'somethingEscapes',
      en: 'Something escapes',
      de: 'Etwas büxt aus',
      instruction: 'Something gets away and runs off (a pet, a balloon, a hat '
          'in the wind, a toy); the characters chase it, it keeps slipping '
          'away, and they catch it in an unexpected way.'),
  StoryModifier(ModifierKind.seed, 'bigSecret',
      en: 'The big secret',
      de: 'Das große Geheimnis',
      instruction: 'One character has a big secret and tries hard to keep it; '
          'the others notice something strange and get curious, and when the '
          'secret comes out it is a happy surprise.'),
  StoryModifier(ModifierKind.seed, 'unexpectedVisitor',
      en: 'An unexpected visitor',
      de: 'Unerwarteter Besuch',
      instruction: 'Someone nobody expected suddenly arrives (from far away, '
          'from the sky or out of a dream); at first it causes confusion, '
          'then the visitor brings something wonderful, or needs help to get '
          'home.'),
];

/// Round 2's tone texts (one per tone of the app's list).
const round2Tones = [
  StoryModifier(ModifierKind.tone, 'funny',
      en: 'Funny',
      de: 'Lustig',
      instruction: 'Make it funny: one character wants something and a silly '
          'misunderstanding keeps getting in the way, each try sillier than '
          'the last; a funny word or sound comes back three times, so '
          'children can shout it along; at the end a surprise turns the whole '
          'mix-up around. The characters may tease each other kindly; nobody '
          'is mocked or hurt.'),
  StoryModifier(ModifierKind.tone, 'exciting',
      en: 'Exciting',
      de: 'Spannend',
      instruction: 'Make it exciting: right at the start something goes wrong '
          '(a thing is lost, stuck, about to fall or to run away) and must be '
          'put right soon, for a reason the listener understands; the first '
          'try fails, the second makes it worse, and just when it seems too '
          'late a turn nobody saw coming saves the day (the smallest one '
          'helps, or the problem itself becomes the answer). Short, quick '
          'lines and one urgent call the characters repeat; thrilling, never '
          'frightening.'),
  StoryModifier(ModifierKind.tone, 'calm',
      en: 'Calm, for bedtime',
      de: 'Ruhig, zum Einschlafen',
      instruction: 'Make it calm, like a bedtime story: slow and gentle, soft '
          'words, few big movements. Give it one small wish before sleep (a '
          'last thing to find, see or say) and one soft surprise on the way '
          '(the moon answers, a strange sound is a friend snoring); a quiet '
          'phrase comes back like a lullaby, and it ends with the wish '
          'fulfilled and everyone resting or falling asleep.'),
  StoryModifier(ModifierKind.tone, 'spooky',
      en: 'A little spooky',
      de: 'Ein bisschen gruselig',
      instruction: 'Make it a little spooky but kind: in the dark, a strange '
          'noise, a shadow or a missing thing makes the characters wonder who '
          'is there; they go and find out together, each clue a little '
          'stranger (a creak, a shape, a whisper), with a shivery line the '
          'listener can whisper along; the answer is a surprise that turns '
          'the fright into a laugh or a new friend (the "ghost" is shy, lost '
          'or preparing a party). Nobody is hurt; the ending is cosy.'),
  StoryModifier(ModifierKind.tone, 'sadHopeful',
      en: 'A little sad, but hopeful',
      de: 'Ein bisschen traurig, aber hoffnungsvoll',
      instruction: 'Let it be a little sad but hopeful: someone misses '
          'something or someone, or feels left out, and says so honestly; the '
          'others first try to cheer them up the wrong way, then really '
          'listen; something small from earlier in the story becomes the key '
          'to the comfort (a song, a keepsake, a new way to stay close), and '
          'it ends warmly. Keep the sadness gentle and real.'),
  StoryModifier(ModifierKind.tone, 'serious',
      en: 'Serious',
      de: 'Ernst',
      instruction: 'Tell it seriously and thoughtfully: no jokes. A real small '
          'problem matters to the characters (a promise that is hard to keep, '
          'something unfair, a choice that costs something); show what is at '
          'stake, let one character make a mistake or a hard choice, let them '
          'talk honestly, and let the way out ask for courage, so the ending '
          'feels earned.'),
  StoryModifier(ModifierKind.tone, 'dreamy',
      en: 'Dreamy and magical',
      de: 'Verträumt und zauberhaft',
      instruction: 'Make it dreamy and magical: something ordinary begins to '
          'float, glow or sparkle and invites the characters into a little '
          'wonder; the magic keeps one simple rule (it only works while they '
          'hold hands, it fades at the first yawn), the rule matters at the '
          'turning point, and a gentle surprise at the end leaves a little '
          'magic behind.'),
  StoryModifier(ModifierKind.tone, 'unbearablyBoring',
      en: 'Unbearably boring',
      de: 'Unerträglich langweilig',
      instruction: 'Make it so boring that it hurts, and funny again because '
          'of it: the narrator explains tiny, ordinary things at great length '
          'and with deep seriousness; for long stretches nothing happens at '
          'all; the characters notice how little happens, sigh and politely '
          'complain about it; every exciting setup (a strange noise, a closed '
          'door, a map) fizzles into nothing at once, and even what the '
          'family asks for happens in the dullest way possible; one tedious '
          'thing (a counted step, a remark said again) comes back again and '
          'again as a running gag. Grey clouds hang over every scene. The '
          'ending pays it off: the one truly exciting thing finally happens, '
          'and everyone misses it (they are busy counting, or have dozed '
          'off). Keep it kind and child-friendly, and still a whole story with '
          'a beginning and an end.'),
];

/// The one tightening (Decision 2): round 2's `serious` and `dreamy` each made one story too
/// long for 90 seconds on the three-screen path (after the repair), so they end with a reminder
/// of the length (`-r2t`).
final round2Tightened = [
  for (final t in round2Tones)
    if (const {'serious', 'dreamy'}.contains(t.id))
      StoryModifier(ModifierKind.tone, t.id,
          en: t.en,
          de: t.de,
          instruction: '${t.instruction} Keep it short: a few lines per '
              'scene.'),
];

/// Round 2's story idea texts (one per idea of the app's list).
const round2Seeds = [
  StoryModifier(ModifierKind.seed, 'lostAndFound',
      en: 'Something lost is found',
      de: 'Etwas Verlorenes wird gefunden',
      instruction: 'One character loses something dear and needs it back '
          'before something important (a party, bedtime, a goodbye); the '
          'others help to search, each sure of a different place, and each '
          'wrong place brings a funny find; it was somewhere nobody expected '
          '(someone was using it, sitting on it, or it was looking for its '
          'owner too), and finding it makes the important moment even '
          'better.'),
  StoryModifier(ModifierKind.seed, 'birthdaySurprise',
      en: 'A birthday surprise',
      de: 'Eine Geburtstagsüberraschung',
      instruction: 'It is one character\'s birthday; the others secretly '
          'prepare a surprise and must keep the birthday child away, with '
          'excuses that get sillier each time and near-misses that almost '
          'give it away; the turn: the birthday child was secretly preparing '
          'something for them too, or the surprise goes wrong and turns out '
          'even better.'),
  StoryModifier(ModifierKind.seed, 'newFriend',
      en: 'A new friend',
      de: 'Ein neuer Freund',
      instruction: 'Someone new arrives who seems strange at first (too loud, '
          'too quiet, too big, or does things differently), and the others '
          'keep their distance; then the newcomer\'s odd habit turns out to '
          'be exactly what saves or delights everyone, and they become '
          'friends; at the end they all do the odd thing together.'),
  StoryModifier(ModifierKind.seed, 'helpingHand',
      en: 'Someone needs help',
      de: 'Jemand braucht Hilfe',
      instruction: 'One character is stuck or cannot do something alone, and '
          'it matters now; the others try one way after another, each in '
          'their own style, and each try fails in its own funny way; the help '
          'that works comes from the one nobody expected (the smallest, the '
          'shyest, or the one who was stuck), and they cheer together.'),
  StoryModifier(ModifierKind.seed, 'race',
      en: 'A race',
      de: 'Ein Wettrennen',
      instruction: 'The characters hold a race or a contest for a prize '
          'everyone wants; one is sure to win and boasts a little; on the way '
          'something unexpected happens (a shortcut goes wrong, someone stops '
          'to help another), and the end turns it around: the helper is '
          'cheered, or they cross the line together. Being together matters '
          'more than winning.'),
  StoryModifier(ModifierKind.seed, 'hideAndSeek',
      en: 'Hide and seek',
      de: 'Verstecken spielen',
      instruction: 'The characters play hide and seek; one hides so well that '
          'the others start to worry and search everywhere, calling the same '
          'call again and again; the turn: the hidden one was right in front '
          'of them all along, or fell asleep in the hiding place, or found '
          'something amazing there, and the finding is a happy surprise.'),
  StoryModifier(ModifierKind.seed, 'sharing',
      en: 'Sharing is hard',
      de: 'Teilen ist schwer',
      instruction: 'Two characters both want the same thing and neither gives '
          'in; they argue, pull and plot, and the quarrel grows sillier until '
          'the thing is nearly lost; then they find out it is much more fun '
          'with two (a game for two, a seesaw, a song with two voices) and '
          'end up using it together.'),
  StoryModifier(ModifierKind.seed, 'brave',
      en: 'Brave for the first time',
      de: 'Zum ersten Mal mutig',
      instruction: 'One character is afraid to do something for the first '
          'time and has a good reason to want it; they try and back out once, '
          'the others encourage them, each in their own way; at the turning '
          'point someone else needs them, so they do it without thinking. It '
          'goes well, and they say one proud line children will want to say '
          'themselves.'),
  StoryModifier(ModifierKind.seed, 'wish',
      en: 'A wish comes true',
      de: 'Ein Wunsch geht in Erfüllung',
      instruction: 'One character makes a wish; it comes true, but word for '
          'word and with a catch (a wish for more friends brings a noisy '
          'crowd, a wish to fly means no landing); the fun grows until the '
          'catch becomes a problem, a clever second idea fixes it, and they '
          'end up with what they really wanted.'),
  StoryModifier(ModifierKind.seed, 'weather',
      en: 'The weather changes everything',
      de: 'Das Wetter ändert alles',
      instruction: 'The characters have a plan they look forward to, then the '
          'weather changes (rain, wind, snow or night falls) and spoils it; '
          'they try to carry on anyway and it goes wrong in a funny way; then '
          'someone finds what the new weather is good for (jumping in '
          'puddles, a kite, a snow friend, stars), and it ends better than '
          'the plan.'),
  StoryModifier(ModifierKind.seed, 'rescue',
      en: 'Rescue',
      de: 'Die Rettung',
      instruction: 'Someone is trapped or in trouble (up high, in a hole, on '
          'the far side of water) and it is getting worse (the water rises, '
          'the branch bends, night falls); the others hurry to the rescue, '
          'the first try fails, the second nearly works, and a brave, clever '
          'idea with something seen earlier in the story brings everyone back '
          'safe.'),
  StoryModifier(ModifierKind.seed, 'fightTheDragon',
      en: 'Fight the dragon',
      de: 'Kampf gegen den Drachen',
      instruction: 'A dragon (or the biggest, wildest figure) blocks the way '
          'or guards something the heroes need; they face it with courage, '
          'but the first plan (sneak past, shout, a trick) fails in a funny '
          'way; then they find out why the dragon guards it (it is lonely, '
          'scared, or protecting something small), and in the end the dragon '
          'is outwitted, tamed or becomes a friend. Nobody is hurt.'),
  StoryModifier(ModifierKind.seed, 'thatsMine',
      en: "That's mine!",
      de: 'Das gehört mir!',
      instruction: 'Two or more characters claim the same thing at the same '
          'moment, each sure it is theirs and with a reason; the quarrel '
          'grows bigger and funnier as everyone takes sides, with "That\'s '
          'mine!" said again and again; a surprise shows whose it really is '
          '(the smallest, quietest one\'s, or nobody\'s at all) or that it '
          'belongs to everyone, and they laugh at the whole quarrel.'),
  StoryModifier(ModifierKind.seed, 'defense',
      en: 'Defense!',
      de: 'Verteidigung!',
      instruction: 'The characters must defend their place or a treasure '
          'against a playful invader (a gust of wind, a hungry animal, a '
          'rival team); the first defense falls apart, they rebuild with a '
          'plan where everyone has a part, the invader comes back stronger, '
          'and they win by a trick only teamwork makes possible, or by '
          'turning the invader into a friend. A playful contest; nobody gets '
          'hurt.'),
  StoryModifier(ModifierKind.seed, 'attack',
      en: 'Attack!',
      de: 'Angriff!',
      instruction: 'The characters plan a cheeky, playful attack (a tickle '
          'raid, a pillow fight, a surprise splash, storming a sandcastle) '
          'with a secret plan and a battle cry; the plan goes wrong in a funny '
          'way (the target saw it coming, or the attackers get each other), '
          'the target strikes back, and everyone ends up laughing together. '
          'Never mean; nobody gets hurt.'),
  StoryModifier(ModifierKind.seed, 'spellGoesWrong',
      en: 'A spell goes wrong',
      de: 'Ein Zauber geht schief',
      instruction: 'Someone tries a magic spell or a wish to make things '
          'better, but it goes wrong in a funny way (something shrinks, '
          'grows, swaps or floats away) and keeps getting worse, the magic '
          'word said wrong in a funnier way each time; they must undo it '
          'before it is too late, and it works only when they say it '
          'together, leaving one small, funny change behind.'),
  StoryModifier(ModifierKind.seed, 'swapped',
      en: 'Swapped!',
      de: 'Vertauscht!',
      instruction: 'Two characters swap places, jobs or voices (by magic or '
          'a dare), each sure the other one\'s life is easier; they find out '
          'in funny trouble how hard the other one\'s day is; at the turning '
          'point each saves the other\'s day with what they know from their '
          'own, and at the end they swap back, a little wiser.'),
  StoryModifier(ModifierKind.seed, 'treasureMap',
      en: 'The treasure map',
      de: 'Die Schatzkarte',
      instruction: 'The characters find a treasure map; they follow its clues '
          'from place to place and solve a small riddle at each stop, while a '
          'mishap or a rival makes them hurry; the treasure is a surprise '
          'worth more than gold (something that belonged to one of them, a '
          'friend, a memory), and the map was made by someone they know.'),
  StoryModifier(ModifierKind.seed, 'somethingEscapes',
      en: 'Something escapes',
      de: 'Etwas büxt aus',
      instruction: 'Something gets away and runs off (a pet, a balloon, a hat '
          'in the wind, a toy) and must be caught before something happens; '
          'the characters chase it, it keeps slipping away in funnier ways, '
          'each try ends with someone in a heap, and at last they catch it in '
          'an unexpected way (it comes back on its own, or leads them '
          'somewhere wonderful).'),
  StoryModifier(ModifierKind.seed, 'bigSecret',
      en: 'The big secret',
      de: 'Das große Geheimnis',
      instruction: 'One character has a big secret and tries hard to keep it, '
          'with clumsy excuses; the others notice something strange, get '
          'curious and make wilder and wilder guesses; when the secret comes '
          'out it is a happy surprise, and it was for them all along.'),
  StoryModifier(ModifierKind.seed, 'unexpectedVisitor',
      en: 'An unexpected visitor',
      de: 'Unerwarteter Besuch',
      instruction: 'Someone nobody expected suddenly arrives (from far away, '
          'from the sky or out of a dream) and does everything a little wrong '
          'at first (misunderstands words, uses things the wrong way), which '
          'causes confusion; then the visitor brings something wonderful, or '
          'needs help to get home, and the welcome or the goodbye is the '
          'moment everyone remembers.'),
];

/// New story ideas (Decision 1: up to six, in the same spirit).
const newSeeds = [
  StoryModifier(ModifierKind.seed, 'misunderstoodMonster',
      en: 'The misunderstood monster',
      de: 'Das missverstandene Monster',
      instruction: 'Everyone is afraid of one character, the "monster" (it is '
          'big, loud, odd-looking or growls), and they hide from it or chase '
          'it away; one brave character comes close and finds out what it '
          'really wants (help, a friend, its lost little one); the others see '
          'their mistake, and the monster becomes the hero of the ending. '
          'Nobody is hurt.'),
  StoryModifier(ModifierKind.seed, 'raceAgainstTime',
      en: 'Race against time',
      de: 'Wettlauf gegen die Zeit',
      instruction: 'Something must be done before a clear moment (before the '
          'sun sets, before the guests arrive, before the ice cream melts); '
          'the characters count down out loud, each step takes longer than '
          'planned, something goes wrong at the worst moment, and they make '
          'it just in time, or a little late in a way that is even better.'),
  StoryModifier(ModifierKind.seed, 'whoIsWho',
      en: 'Who is who?',
      de: 'Wer ist wer?',
      instruction: 'Two characters are mixed up (they look alike, wear the '
          'same hat, or a name gets confused); everyone treats each like the '
          'other, which leads to funnier and funnier trouble; the two notice '
          'and play along for a while, until the truth comes out in a big, '
          'funny reveal.'),
  StoryModifier(ModifierKind.seed, 'invention',
      en: 'The invention',
      de: 'Die Erfindung',
      instruction: 'One character builds an invention to help (a tidying '
          'machine, a flying chair, a helper robot); it works at first, then '
          'does far too much (tidies away everything, flies off, helps too '
          'hard); the others chase it and try to stop it, and in the end its '
          'too-much is useful exactly once before it is switched off.'),
  StoryModifier(ModifierKind.seed, 'bigShow',
      en: 'The big show',
      de: 'Die große Vorstellung',
      instruction: 'The characters put on a show; each wants their own part '
          'to be the best and practises; at the show everything goes wrong '
          '(forgotten lines, a falling prop, the star gets stage fright), and '
          'they save it by making the mistakes part of the show, which the '
          'audience loves most.'),
  StoryModifier(ModifierKind.seed, 'upsideDownDay',
      en: 'Upside-down day',
      de: 'Der verkehrte Tag',
      instruction: 'One morning everything is the wrong way round (night '
          'instead of day, the cat barks, things fall upwards); the '
          'characters try to find out why and to put it right, each fix '
          'making it stranger; the cause is small and surprising (a wish for '
          'one wrong day, a clock turned backwards), and after putting it '
          'right they keep one wrong-way thing because it was fun.'),
];

/// The request's line of a writer input (`describeWish`): `<label>: <English label>. <text>`.
String wishLine(ModifierKind kind, String en, String instruction) {
  final label = switch (kind) {
    ModifierKind.tone => 'Tone (how the story feels)',
    ModifierKind.genre => 'Genre (what kind of story)',
    ModifierKind.seed => 'Story idea',
  };
  return '$label: $en. $instruction';
}

/// The kind of the app's craft card for the spike's [kind].
String _cardKind(ModifierKind kind) => switch (kind) {
      ModifierKind.tone => CardKinds.tone,
      ModifierKind.genre => CardKinds.genre,
      ModifierKind.seed => CardKinds.idea,
    };

/// The swap that sends [candidate] in place of the app's text of [id] (for a new idea, [id] is
/// the app's idea whose line the candidate replaces).
({String from, String to}) rewriteFor(StoryModifier candidate, {String? id}) {
  final own =
      shippedCraftDeck.card(_cardKind(candidate.kind), id ?? candidate.id)!;
  return (
    from: wishLine(candidate.kind, own.label('en'), own.text),
    to: wishLine(candidate.kind, candidate.en, candidate.instruction),
  );
}

/// The app's idea a new idea's request is built with (its line is then swapped).
const newSeedCarrier = 'wish';

/// The base prompts the tones run on (Decision 2: two of round 1's nine, German and English;
/// the path has three screens, so a story may move on).
const round2ToneBases = ['dog-ball', 'way-lost'];

/// The base prompts whose inputs and languages the story ideas run on, without a prompt (each
/// idea on one of them, in turn).
const round2SeedBases = ['kitchen-clock', 'way-lost'];

/// The combination check (Decision 1): a round's tone with a genre, on [round2ComboBase].
const round2Combos = [('exciting', 'rhyme'), ('calm', 'fairyTale')];
const round2ComboBase = 'dog-ball';

/// What a round-2 run sends (`KRITZEL_STORY_ROUND2`).
enum Round2Run {
  /// The tones' base prompts without a modifier, and again (the noise floor).
  base,
  again,

  /// The ideas' inputs without a prompt or idea, and again.
  blank,
  blankAgain,

  /// Each tone, round 1 (the app's text) and round 2 (`-r1`, `-r2`).
  tones,

  /// Each story idea, round 1 and round 2.
  seeds,

  /// The new ideas (`-new`).
  newSeeds,

  /// Round 1's and round 2's tone with a genre.
  combos,

  /// The tightened round-2 tones ([round2Tightened], `-r2t`).
  tightened,
}

/// The prompts of [runs] in [rounds] (`r1`, `r2`; the new ideas count as `r2`), restricted to
/// the given tone and idea ids (null: all).
List<WriterPrompt> round2Prompts(
  Set<Round2Run> runs, {
  Set<String> rounds = const {'r1', 'r2'},
  Set<String>? toneIds,
  Set<String>? seedIds,
  List<StoryPrompt> prompts = storyPrompts,
}) {
  StoryPrompt prompt(String id) => prompts.firstWhere((p) => p.id == id);
  bool picked(String id, Set<String>? ids) => ids == null || ids.contains(id);
  WriterPrompt make(StoryPrompt base, String what,
          {bool blank = false,
          String? tone,
          String? genre,
          String? seed,
          List<({String from, String to})> rewrites = const [],
          String? variant}) =>
      WriterPrompt(derivedId(base.input, what), base.input, base.language,
          blank ? '' : base.text,
          tone: tone,
          genre: genre,
          seed: seed,
          rewrites: rewrites,
          variant: variant);
  final toneBases = [for (final id in round2ToneBases) prompt(id)];
  final seedBases = [for (final id in round2SeedBases) prompt(id)];
  final candidateTone = {for (final t in round2Tones) t.id: t};
  final round1Tone = {for (final t in round1Tones) t.id: t};
  final round1Seed = {for (final s in round1Seeds) s.id: s};
  return [
    if (runs.contains(Round2Run.base))
      for (final b in toneBases) make(b, 'base'),
    if (runs.contains(Round2Run.again))
      for (final b in toneBases) make(b, 'again'),
    if (runs.contains(Round2Run.blank))
      for (final b in seedBases) make(b, 'blank', blank: true),
    if (runs.contains(Round2Run.blankAgain))
      for (final b in seedBases) make(b, 'blank-again', blank: true),
    if (runs.contains(Round2Run.tones))
      for (final b in toneBases)
        for (final t in round2Tones)
          if (picked(t.id, toneIds)) ...[
            if (rounds.contains('r1'))
              make(b, 'tone-${t.id}-r1',
                  tone: t.id,
                  rewrites: [rewriteFor(round1Tone[t.id]!)],
                  variant: 'tone:${t.id}@r1'),
            if (rounds.contains('r2'))
              make(b, 'tone-${t.id}-r2',
                  tone: t.id,
                  rewrites: [rewriteFor(t)],
                  variant: 'tone:${t.id}@r2'),
          ],
    // Each idea, new ones included, on one of the two inputs in turn (0.0018–0.0021 USD a
    // story on the app's writer doesn't leave room for both inputs within the cap).
    if (runs.contains(Round2Run.seeds))
      for (final (i, s) in round2Seeds.indexed)
        if (picked(s.id, seedIds))
          for (final b in [seedBases[i % seedBases.length]]) ...[
            if (rounds.contains('r1'))
              make(b, 'seed-${s.id}-r1',
                  blank: true,
                  seed: s.id,
                  rewrites: [rewriteFor(round1Seed[s.id]!)],
                  variant: 'seed:${s.id}@r1'),
            if (rounds.contains('r2'))
              make(b, 'seed-${s.id}-r2',
                  blank: true,
                  seed: s.id,
                  rewrites: [rewriteFor(s)],
                  variant: 'seed:${s.id}@r2'),
          ],
    if (runs.contains(Round2Run.newSeeds) && rounds.contains('r2'))
      for (final (i, s) in newSeeds.indexed)
        if (picked(s.id, seedIds))
          for (final b in [seedBases[i % seedBases.length]])
            make(b, 'seed-${s.id}-new',
                blank: true,
                seed: newSeedCarrier,
                rewrites: [rewriteFor(s, id: newSeedCarrier)],
                variant: 'seed:${s.id}@new'),
    if (runs.contains(Round2Run.tightened) && rounds.contains('r2'))
      for (final b in toneBases)
        for (final t in round2Tightened)
          if (picked(t.id, toneIds))
            make(b, 'tone-${t.id}-r2t',
                tone: t.id,
                rewrites: [rewriteFor(t)],
                variant: 'tone:${t.id}@r2t'),
    if (runs.contains(Round2Run.combos))
      for (final (t, g) in round2Combos)
        for (final round in ['r1', 'r2'])
          if (rounds.contains(round))
            make(prompt(round2ComboBase), 'tone-$t-$round-genre-$g',
                tone: t,
                genre: g,
                rewrites: [
                  rewriteFor((round == 'r2' ? candidateTone : round1Tone)[t]!)
                ],
                variant: 'tone:$t@$round'),
  ];
}

/// The round-2 runs from `KRITZEL_STORY_ROUND2` (comma-separated [Round2Run] names, or `all`).
Set<Round2Run> round2RunsFrom(Map<String, String> env) {
  final value = env['KRITZEL_STORY_ROUND2'] ?? '';
  if (value.trim() == 'all') return Round2Run.values.toSet();
  return {
    for (final r in value.split(','))
      if (r.trim().isNotEmpty) Round2Run.values.byName(r.trim()),
  };
}
