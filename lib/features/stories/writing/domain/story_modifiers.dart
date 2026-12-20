// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../script/script.dart' show StoryMood;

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
/// sarcastically funny, plan prompt-screen T1b). Pick none or one.
const storyTones = [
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
      // Revised (owner, 2026-12-20): so boring that it hurts, and funny again because of it.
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
/// spirit; the list stays open). Mostly for a family without a prompt.
const storySeeds = [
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
