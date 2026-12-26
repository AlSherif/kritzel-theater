// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/stories.dart'
    show LookId, StoryMood;

// The tones, genres and story ideas as the Dart constants held them before plan craft-cards
// moved them into `assets/stories/playwright/cards.json`: `story_modifiers.dart` at 7f9c6d31,
// word for word, kept as the expected values of `request_golden_test.dart` (the plan's proof
// that no story changes). Not a second source: nothing but that test reads it, and it is
// frozen; the texts change in the card file from plan new-cards on, and this file and its
// test go then.

/// What a writer input the family can pick is (story modifiers spike; owner, 2026-12-19).
enum ModifierKind {
  /// How the story feels (funny, calm …); sets the story's [StoryMood] ([moodOfTone]).
  tone,

  /// What kind of story it is (fairy tale, rhymes …); no script field.
  genre,

  /// A prepared story idea ("a lost thing is found"), mostly for a family without a prompt.
  seed,
}

/// One writer input: its stable [id] (stored in a story's brief), the labels the family sees
/// ([en], [de]) and the [instruction] the writer sends (English, like every model instruction;
/// a label is more than a word, owner 2026-12-19). The request says
/// `<what>: <English label>. <instruction>`, as the story modifiers spike measured it.
final class StoryModifier {
  const StoryModifier(this.kind, this.id,
      {required this.en, required this.de, required this.instruction});

  final ModifierKind kind;
  final String id;
  final String en;
  final String de;
  final String instruction;

  /// The label in [language] (`de` or `en`; any other: English).
  String label(String language) => language == 'de' ? de : en;
}

/// The tones (plan script-author, Decision 16: the spike's measured texts, the revised
/// `exciting`, `dreamy` from the reserve and the owner's `unbearablyBoring`, revised to be
/// sarcastically funny, plan prompt-screen T1b). Every text is round 2's (plan
/// modifiers-round-2: a goal, a turn, a moment to repeat, an ending that pays off; `serious` and
/// `dreamy` with the length reminder of its one tightening), chosen by the reading rubric in
/// `docs/evaluations/story-modifiers.md`, "Round 2". Pick none or one.
const storyTones = [
  StoryModifier(ModifierKind.tone, 'funny',
      en: 'Funny',
      de: 'Lustig',
      instruction: 'Make it funny: one character wants something and a silly '
          'misunderstanding keeps getting in the way, each try sillier than '
          'the last; a funny word or sound comes back three times, so '
          'children can shout it along; at the end a surprise turns the '
          'whole mix-up around. The characters may tease each other kindly; '
          'nobody is mocked or hurt.'),
  StoryModifier(ModifierKind.tone, 'exciting',
      en: 'Exciting',
      de: 'Spannend',
      instruction:
          'Make it exciting: right at the start something goes wrong (a '
          'thing is lost, stuck, about to fall or to run away) and must be '
          'put right soon, for a reason the listener understands; the first '
          'try fails, the second makes it worse, and just when it seems too '
          'late a turn nobody saw coming saves the day (the smallest one '
          'helps, or the problem itself becomes the answer). Short, quick '
          'lines and one urgent call the characters repeat; thrilling, never '
          'frightening.'),
  StoryModifier(ModifierKind.tone, 'calm',
      en: 'Calm, for bedtime',
      de: 'Ruhig, zum Einschlafen',
      instruction:
          'Make it calm, like a bedtime story: slow and gentle, soft words, '
          'few big movements. Give it one small wish before sleep (a last '
          'thing to find, see or say) and one soft surprise on the way (the '
          'moon answers, a strange sound is a friend snoring); a quiet '
          'phrase comes back like a lullaby, and it ends with the wish '
          'fulfilled and everyone resting or falling asleep.'),
  StoryModifier(ModifierKind.tone, 'spooky',
      en: 'A little spooky',
      de: 'Ein bisschen gruselig',
      instruction:
          'Make it a little spooky but kind: in the dark, a strange noise, a '
          'shadow or a missing thing makes the characters wonder who is '
          'there; they go and find out together, each clue a little stranger '
          '(a creak, a shape, a whisper), with a shivery line the listener '
          'can whisper along; the answer is a surprise that turns the fright '
          'into a laugh or a new friend (the "ghost" is shy, lost or '
          'preparing a party). Nobody is hurt; the ending is cosy.'),
  StoryModifier(ModifierKind.tone, 'sadHopeful',
      en: 'A little sad, but hopeful',
      de: 'Ein bisschen traurig, aber hoffnungsvoll',
      instruction:
          'Let it be a little sad but hopeful: someone misses something or '
          'someone, or feels left out, and says so honestly; the others '
          'first try to cheer them up the wrong way, then really listen; '
          'something small from earlier in the story becomes the key to the '
          'comfort (a song, a keepsake, a new way to stay close), and it '
          'ends warmly. Keep the sadness gentle and real.'),
  StoryModifier(ModifierKind.tone, 'serious',
      en: 'Serious',
      de: 'Ernst',
      instruction: 'Tell it seriously and thoughtfully: no jokes. A real small '
          'problem matters to the characters (a promise that is hard to '
          'keep, something unfair, a choice that costs something); show what '
          'is at stake, let one character make a mistake or a hard choice, '
          'let them talk honestly, and let the way out ask for courage, so '
          'the ending feels earned. Keep it short: a few lines per scene.'),
  StoryModifier(ModifierKind.tone, 'dreamy',
      en: 'Dreamy and magical',
      de: 'Verträumt und zauberhaft',
      instruction:
          'Make it dreamy and magical: something ordinary begins to float, '
          'glow or sparkle and invites the characters into a little wonder; '
          'the magic keeps one simple rule (it only works while they hold '
          'hands, it fades at the first yawn), the rule matters at the '
          'turning point, and a gentle surprise at the end leaves a little '
          'magic behind. Keep it short: a few lines per scene.'),
  StoryModifier(ModifierKind.tone, 'unbearablyBoring',
      en: 'Unbearably boring',
      de: 'Unerträglich langweilig',
      // Revised (owner, 2026-12-20): so boring that it hurts, and funny again because of it;
      // round 2 adds the payoff (the one exciting thing happens, and everyone misses it).
      instruction:
          'Make it so boring that it hurts, and funny again because of it: '
          'the narrator explains tiny, ordinary things at great length and '
          'with deep seriousness; for long stretches nothing happens at all; '
          'the characters notice how little happens, sigh and politely '
          'complain about it; every exciting setup (a strange noise, a '
          'closed door, a map) fizzles into nothing at once, and even what '
          'the family asks for happens in the dullest way possible; one '
          'tedious thing (a counted step, a remark said again) comes back '
          'again and again as a running gag. Grey clouds hang over every '
          'scene. The ending pays it off: the one truly exciting thing '
          'finally happens, and everyone misses it (they are busy counting, '
          'or have dozed off). Keep it kind and child-friendly, and still a '
          'whole story with a beginning and an end.'),
];

/// The genres (Decision 16: the spike's six and the owner's `ballad`). Pick none or one.
const storyGenres = [
  StoryModifier(ModifierKind.genre, 'fairyTale',
      en: 'Fairy tale',
      de: 'Märchen',
      instruction: 'Tell it as a fairy tale: it begins "Once upon a time" '
          '(in the story\'s language), has a wish, a magic helper or a task '
          'tried three times, and ends happily ever after.'),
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
  StoryModifier(ModifierKind.genre, 'ballad',
      en: 'Ballad',
      de: 'Ballade',
      instruction: 'Tell it as a ballad, a rhyming heroic tale: the narrator '
          'and the characters speak in rhyming pairs with a steady, marching '
          'rhythm; a hero faces a challenge, does one brave deed, and the '
          'last lines praise the hero. Courage, never violence.'),
];

/// The story seeds (Decision 16: the spike's ten, the owner's five and six more of the same
/// spirit; plan modifiers-round-2: round 2's texts where they read clearly better, round 1's for
/// `race`, `rescue`, `somethingEscapes` and `unexpectedVisitor`, and four new ideas at the end;
/// the list stays open). Mostly for a family without a prompt.
const storySeeds = [
  StoryModifier(ModifierKind.seed, 'lostAndFound',
      en: 'Something lost is found',
      de: 'Etwas Verlorenes wird gefunden',
      instruction:
          'One character loses something dear and needs it back before '
          'something important (a party, bedtime, a goodbye); the others '
          'help to search, each sure of a different place, and each wrong '
          'place brings a funny find; it was somewhere nobody expected '
          '(someone was using it, sitting on it, or it was looking for its '
          'owner too), and finding it makes the important moment even '
          'better.'),
  StoryModifier(ModifierKind.seed, 'birthdaySurprise',
      en: 'A birthday surprise',
      de: 'Eine Geburtstagsüberraschung',
      instruction:
          'It is one character\'s birthday; the others secretly prepare a '
          'surprise and must keep the birthday child away, with excuses that '
          'get sillier each time and near-misses that almost give it away; '
          'the turn: the birthday child was secretly preparing something for '
          'them too, or the surprise goes wrong and turns out even better.'),
  StoryModifier(ModifierKind.seed, 'newFriend',
      en: 'A new friend',
      de: 'Ein neuer Freund',
      instruction:
          'Someone new arrives who seems strange at first (too loud, too '
          'quiet, too big, or does things differently), and the others keep '
          'their distance; then the newcomer\'s odd habit turns out to be '
          'exactly what saves or delights everyone, and they become friends; '
          'at the end they all do the odd thing together.'),
  StoryModifier(ModifierKind.seed, 'helpingHand',
      en: 'Someone needs help',
      de: 'Jemand braucht Hilfe',
      instruction:
          'One character is stuck or cannot do something alone, and it '
          'matters now; the others try one way after another, each in their '
          'own style, and each try fails in its own funny way; the help that '
          'works comes from the one nobody expected (the smallest, the '
          'shyest, or the one who was stuck), and they cheer together.'),
  StoryModifier(ModifierKind.seed, 'race',
      en: 'A race',
      de: 'Ein Wettrennen',
      instruction: 'The characters hold a race or a contest; something '
          'unexpected happens on the way, and in the end it matters more to '
          'be together than to win.'),
  StoryModifier(ModifierKind.seed, 'hideAndSeek',
      en: 'Hide and seek',
      de: 'Verstecken spielen',
      instruction:
          'The characters play hide and seek; one hides so well that the '
          'others start to worry and search everywhere, calling the same '
          'call again and again; the turn: the hidden one was right in front '
          'of them all along, or fell asleep in the hiding place, or found '
          'something amazing there, and the finding is a happy surprise.'),
  StoryModifier(ModifierKind.seed, 'sharing',
      en: 'Sharing is hard',
      de: 'Teilen ist schwer',
      instruction:
          'Two characters both want the same thing and neither gives in; '
          'they argue, pull and plot, and the quarrel grows sillier until '
          'the thing is nearly lost; then they find out it is much more fun '
          'with two (a game for two, a seesaw, a song with two voices) and '
          'end up using it together.'),
  StoryModifier(ModifierKind.seed, 'brave',
      en: 'Brave for the first time',
      de: 'Zum ersten Mal mutig',
      instruction:
          'One character is afraid to do something for the first time and '
          'has a good reason to want it; they try and back out once, the '
          'others encourage them, each in their own way; at the turning '
          'point someone else needs them, so they do it without thinking. It '
          'goes well, and they say one proud line children will want to say '
          'themselves.'),
  StoryModifier(ModifierKind.seed, 'wish',
      en: 'A wish comes true',
      de: 'Ein Wunsch geht in Erfüllung',
      instruction:
          'One character makes a wish; it comes true, but word for word and '
          'with a catch (a wish for more friends brings a noisy crowd, a '
          'wish to fly means no landing); the fun grows until the catch '
          'becomes a problem, a clever second idea fixes it, and they end up '
          'with what they really wanted.'),
  StoryModifier(ModifierKind.seed, 'weather',
      en: 'The weather changes everything',
      de: 'Das Wetter ändert alles',
      instruction:
          'The characters have a plan they look forward to, then the weather '
          'changes (rain, wind, snow or night falls) and spoils it; they try '
          'to carry on anyway and it goes wrong in a funny way; then someone '
          'finds what the new weather is good for (jumping in puddles, a '
          'kite, a snow friend, stars), and it ends better than the plan.'),
  StoryModifier(ModifierKind.seed, 'rescue',
      en: 'Rescue',
      de: 'Die Rettung',
      instruction: 'Someone is trapped or in trouble (up high, in a hole, on '
          'the far side of water); the others hurry to the rescue, the first '
          'try fails, and a brave, clever idea brings everyone back safe.'),
  StoryModifier(ModifierKind.seed, 'fightTheDragon',
      en: 'Fight the dragon',
      de: 'Kampf gegen den Drachen',
      instruction:
          'A dragon (or the biggest, wildest figure) blocks the way or '
          'guards something the heroes need; they face it with courage, but '
          'the first plan (sneak past, shout, a trick) fails in a funny way; '
          'then they find out why the dragon guards it (it is lonely, '
          'scared, or protecting something small), and in the end the dragon '
          'is outwitted, tamed or becomes a friend. Nobody is hurt.'),
  StoryModifier(ModifierKind.seed, 'thatsMine',
      en: "That's mine!",
      de: 'Das gehört mir!',
      instruction:
          'Two or more characters claim the same thing at the same moment, '
          'each sure it is theirs and with a reason; the quarrel grows '
          'bigger and funnier as everyone takes sides, with "That\'s mine!" '
          'said again and again; a surprise shows whose it really is (the '
          'smallest, quietest one\'s, or nobody\'s at all) or that it belongs '
          'to everyone, and they laugh at the whole quarrel.'),
  StoryModifier(ModifierKind.seed, 'defense',
      en: 'Defense!',
      de: 'Verteidigung!',
      instruction:
          'The characters must defend their place or a treasure against a '
          'playful invader (a gust of wind, a hungry animal, a rival team); '
          'the first defense falls apart, they rebuild with a plan where '
          'everyone has a part, the invader comes back stronger, and they '
          'win by a trick only teamwork makes possible, or by turning the '
          'invader into a friend. A playful contest; nobody gets hurt.'),
  StoryModifier(ModifierKind.seed, 'attack',
      en: 'Attack!',
      de: 'Angriff!',
      instruction:
          'The characters plan a cheeky, playful attack (a tickle raid, a '
          'pillow fight, a surprise splash, storming a sandcastle) with a '
          'secret plan and a battle cry; the plan goes wrong in a funny way '
          '(the target saw it coming, or the attackers get each other), the '
          'target strikes back, and everyone ends up laughing together. '
          'Never mean; nobody gets hurt.'),
  StoryModifier(ModifierKind.seed, 'spellGoesWrong',
      en: 'A spell goes wrong',
      de: 'Ein Zauber geht schief',
      instruction:
          'Someone tries a magic spell or a wish to make things better, but '
          'it goes wrong in a funny way (something shrinks, grows, swaps or '
          'floats away) and keeps getting worse, the magic word said wrong '
          'in a funnier way each time; they must undo it before it is too '
          'late, and it works only when they say it together, leaving one '
          'small, funny change behind.'),
  StoryModifier(ModifierKind.seed, 'swapped',
      en: 'Swapped!',
      de: 'Vertauscht!',
      instruction:
          'Two characters swap places, jobs or voices (by magic or a dare), '
          'each sure the other one\'s life is easier; they find out in funny '
          'trouble how hard the other one\'s day is; at the turning point '
          'each saves the other\'s day with what they know from their own, '
          'and at the end they swap back, a little wiser.'),
  StoryModifier(ModifierKind.seed, 'treasureMap',
      en: 'The treasure map',
      de: 'Die Schatzkarte',
      instruction:
          'The characters find a treasure map; they follow its clues from '
          'place to place and solve a small riddle at each stop, while a '
          'mishap or a rival makes them hurry; the treasure is a surprise '
          'worth more than gold (something that belonged to one of them, a '
          'friend, a memory), and the map was made by someone they know.'),
  StoryModifier(ModifierKind.seed, 'somethingEscapes',
      en: 'Something escapes',
      de: 'Etwas büxt aus',
      instruction: 'Something gets away and runs off (a pet, a balloon, a hat '
          'in the wind, a toy); the characters chase it, it keeps slipping '
          'away, and they catch it in an unexpected way.'),
  StoryModifier(ModifierKind.seed, 'bigSecret',
      en: 'The big secret',
      de: 'Das große Geheimnis',
      instruction:
          'One character has a big secret and tries hard to keep it, with '
          'clumsy excuses; the others notice something strange, get curious '
          'and make wilder and wilder guesses; when the secret comes out it '
          'is a happy surprise, and it was for them all along.'),
  StoryModifier(ModifierKind.seed, 'unexpectedVisitor',
      en: 'An unexpected visitor',
      de: 'Unerwarteter Besuch',
      instruction: 'Someone nobody expected suddenly arrives (from far away, '
          'from the sky or out of a dream); at first it causes confusion, '
          'then the visitor brings something wonderful, or needs help to get '
          'home.'),
  // New in round 2 (plan modifiers-round-2): the ideas that measured as well as the list's.
  StoryModifier(ModifierKind.seed, 'misunderstoodMonster',
      en: 'The misunderstood monster',
      de: 'Das missverstandene Monster',
      instruction:
          'Everyone is afraid of one character, the "monster" (it is big, '
          'loud, odd-looking or growls), and they hide from it or chase it '
          'away; one brave character comes close and finds out what it '
          'really wants (help, a friend, its lost little one); the others '
          'see their mistake, and the monster becomes the hero of the '
          'ending. Nobody is hurt.'),
  StoryModifier(ModifierKind.seed, 'raceAgainstTime',
      en: 'Race against time',
      de: 'Wettlauf gegen die Zeit',
      instruction:
          'Something must be done before a clear moment (before the sun '
          'sets, before the guests arrive, before the ice cream melts); the '
          'characters count down out loud, each step takes longer than '
          'planned, something goes wrong at the worst moment, and they make '
          'it just in time, or a little late in a way that is even better.'),
  StoryModifier(ModifierKind.seed, 'upsideDownDay',
      en: 'Upside-down day',
      de: 'Der verkehrte Tag',
      instruction:
          'One morning everything is the wrong way round (night instead of '
          'day, the cat barks, things fall upwards); the characters try to '
          'find out why and to put it right, each fix making it stranger; '
          'the cause is small and surprising (a wish for one wrong day, a '
          'clock turned backwards), and after putting it right they keep one '
          'wrong-way thing because it was fun.'),
  StoryModifier(ModifierKind.seed, 'bigShow',
      en: 'The big show',
      de: 'Die große Vorstellung',
      instruction:
          'The characters put on a show; each wants their own part to be the '
          'best and practises; at the show everything goes wrong (forgotten '
          'lines, a falling prop, the star gets stage fright), and they save '
          'it by making the mistakes part of the show, which the audience '
          'loves most.'),
];

/// The modifiers of [kind].
List<StoryModifier> modifiersOf(ModifierKind kind) => switch (kind) {
      ModifierKind.tone => storyTones,
      ModifierKind.genre => storyGenres,
      ModifierKind.seed => storySeeds,
    };

/// The modifier of [kind] with [id]; null for null or an id this version doesn't know (a
/// brief keeps such an id as it is).
StoryModifier? modifierOf(ModifierKind kind, String? id) =>
    id == null ? null : modifiersOf(kind).where((m) => m.id == id).firstOrNull;

/// The story mood of each tone (the spike's fixed table, review C6; `dreamy` and
/// `unbearablyBoring` → calm, Decision 16).
const toneMoods = <String, StoryMood>{
  'funny': StoryMood.cheerful,
  'exciting': StoryMood.exciting,
  'calm': StoryMood.calm,
  'spooky': StoryMood.spookyButKind,
  'sadHopeful': StoryMood.calm,
  'serious': StoryMood.calm,
  'dreamy': StoryMood.calm,
  'unbearablyBoring': StoryMood.calm,
};

/// The mood of the tone [id]; null without a tone or for one this version doesn't know (then
/// the writer picks the mood).
StoryMood? moodOfTone(String? id) => id == null ? null : toneMoods[id];

/// The looks a tone starts from (plan writer-looks, Decision 3; the looks spike's "Defaults per
/// tone", `docs/evaluations/looks.md`): the [mood] look, the [weather] and [time] of day with a
/// [note] on where they change, and the effect [variants] the look picks. Ids of the theater's
/// definitions; where the writer starts, not limits ("the story is king", owner 2026-12-20).
final class ToneLooks {
  const ToneLooks(
      {required this.mood,
      required this.weather,
      this.time = const LookId('day'),
      this.note,
      this.variants = const []});

  final LookId mood;
  final LookId weather;
  final LookId time;
  final String? note;
  final List<LookId> variants;
}

/// The looks of each tone (Decision 3), beside the tones as round 2 left them.
const toneLooks = <String, ToneLooks>{
  'funny':
      ToneLooks(mood: LookId('cheerful'), weather: LookId('sunny'), variants: [
    LookId('lightning.sheet'),
    LookId('clouds.fluffy'),
    LookId('sun.bright'),
    LookId('stars.twinkling'),
    LookId('rainbow.bright'),
  ]),
  'exciting': ToneLooks(
      mood: LookId('exciting'),
      weather: LookId('clear'),
      note: 'a storm (stormy) for the climax, sunny after it',
      variants: [
        LookId('lightning.diagonal'),
        LookId('clouds.storm'),
        LookId('rain.downpour'),
        LookId('snow.flurry'),
      ]),
  'calm': ToneLooks(
      mood: LookId('calm'),
      weather: LookId('clear'),
      note: 'the last scene at sunset or a soft night',
      variants: [
        LookId('lightning.sheet'),
        LookId('stars.soft'),
        LookId('moon.full'),
        LookId('rain.drizzle'),
        LookId('snow.light'),
      ]),
  'spooky': ToneLooks(
      mood: LookId('spooky'),
      weather: LookId('foggy'),
      time: LookId('night'),
      note: 'a normal night or a moonlit night',
      variants: [
        LookId('lightning.forked'),
        LookId('clouds.storm'),
        LookId('moon.full'),
        LookId('stars.soft'),
      ]),
  'sadHopeful': ToneLooks(
      mood: LookId('sadHopeful'),
      weather: LookId('cloudy'),
      note: 'rainy where it is sad, sunny with a rainbow at the end, sunset '
          'for the comfort',
      variants: [
        LookId('lightning.sheet'),
        LookId('rain.drizzle'),
        LookId('clouds.rain'),
        LookId('rainbow.glowing'),
      ]),
  'serious': ToneLooks(
      mood: LookId('serious'),
      weather: LookId('clear'),
      note: 'cloudy where it is heavy',
      variants: [
        LookId('lightning.diagonal'),
        LookId('clouds.rain'),
        LookId('rain.rain'),
      ]),
  'dreamy': ToneLooks(
      mood: LookId('dreamy'),
      weather: LookId('clear'),
      note: 'foggy for a misty dream, a moonlit night for the magic',
      variants: [
        LookId('lightning.sheet'),
        LookId('stars.twinkling'),
        LookId('rainbow.glowing'),
        LookId('moon.full'),
        LookId('snow.light'),
      ]),
  'unbearablyBoring': ToneLooks(
      mood: LookId('boring'),
      weather: LookId('cloudy'),
      note: 'cloudy all through',
      variants: [
        LookId('lightning.lame'),
        LookId('clouds.plainGrey'),
        LookId('sun.lame'),
        LookId('moon.lame'),
        LookId('stars.dull'),
        LookId('rainbow.pale'),
        LookId('rain.drizzle'),
      ]),
};

/// The mood look of each story mood, for a story without a tone (the v4 → v5 migration's
/// pairs, `docs/evaluations/looks.md`, "Parameters for format v5").
const moodLooks = <StoryMood, LookId>{
  StoryMood.cheerful: LookId('cheerful'),
  StoryMood.exciting: LookId('exciting'),
  StoryMood.calm: LookId('calm'),
  StoryMood.spookyButKind: LookId('spooky'),
};
