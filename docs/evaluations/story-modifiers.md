---
type: Evaluation
title: "Story modifiers: tones, genres and story seeds"
description: 'The story modifiers spike of M4 (plan story-modifiers-spike). Eight tones, eight genres and ten story seeds sent with the story spike''s prototype writer through the real ai_access gateway (data_collection deny, text only) on its nine inputs from the six real photos, with Muse Ember 1.1 and Haiku 5.5 at low effort, flow c; 522 stories against a base asked twice (the noise floor) and a no-prompt case. Measured by reading (a rubric) and by cheap signals (mood chosen, lines, effects, punctuation, rhymes, marker words, word distance to the unmodified story). Recommends six tones, six genres and all ten seeds with labels and instruction texts, the fixed table tone to StoryMood, and the names tone, genre, story seed, story mood and effect style (review C6). Spend 0.90 of 1.20 USD. Revised 2026-12-20 (plan prompt-screen): "unbearably boring" made so boring that it hurts and is funny again, checked live on both story models (0.0065 USD). Round 2 (2026-12-21, plan modifiers-round-2): refined texts with a goal, a turn and a payoff for every tone and 21 ideas, run on the app''s own writer against round 1''s texts (192 stories, 0.38 USD) and read blind on a rubric (twist, stakes, memorable moment, fit, child-friendly): all tones and 17 ideas took the new text, four new ideas joined (25 ideas), and the scene counts per model.'
tags: [evaluation, stories, writing, ai, openrouter, story-generation, tone, genre, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-21T12:00:00Z }
---

# Story modifiers: tones, genres and story seeds

> **Removed 2026-12-23:** the pictures and raw records of this page were made from the six real children's drawings
> and left the public repository (plan [replace-real-drawings](../plans/m5-single-replace-real-drawings.md)); links to
> them are plain text now, and the numbers below stay as the record. The committed tests use made-up drawings:
> [Made-up drawings](made-up-drawings.md).

Status: measured 2026-12-19 with plan [story-modifiers-spike](../plans/m4-story-writing-3-story-modifiers-spike.md)
(batch "Story writing", plan 3 of 11). The batch continues with the recommended list (plan Decision 6); the owner can
change it later (it becomes a list in `stories/writing/domain` with the writer, plan
[script-author](../plans/m4-story-writing-5-script-author.md)). Watching a few of the stories in the developer player
is optional.

## Summary
- **Round 2 (2026-12-21):** refined texts for all 8 tones and 17 of the 21 ideas, and 4 new ideas; read blind, they
  scored 7.75 against 5.0 (tones) and 7.7 against 5.6 (ideas) of 10. See [Round 2](#round-2) and its chosen texts.
- **Question:** which few inputs, besides the family's own prompt, change the stories the writer makes from the same
  figures and the same (or no) prompt, and how should they be named?
- **Answer:** six **tones** (funny, exciting, calm for bedtime, a little spooky, a little sad but hopeful, serious),
  six **genres** (fairy tale, in rhymes, slapstick, little detectives, fable with a lesson, with songs) and all ten
  **story seeds** changed the stories clearly, each against the same input without it. Two candidates per kind didn't
  (tone "warm and cosy", genres "adventure" and "everyday life": that is what the writer writes anyway); "dreamy and
  magical" worked but chooses the same mood as calm and is kept in reserve.
- **Mood:** every tone made the model pick one `StoryMood`, 18 of 18 times (dreamy 17 of 18): funny → cheerful,
  exciting → exciting, calm, a little sad but hopeful and serious → calm, a little spooky → spookyButKind. That is
  the fixed table (below). Without a tone the writer picks cheerful (14 of 18) or calm.
- **No prompt:** the writer writes a valid story from the figures alone (12 of 12), built around the most striking
  figure; a seed gives it a plot of its own (the seeds moved the stories much further from the no-prompt story than
  two no-prompt answers differ).
- **Validity and cost:** 485 of 522 answers valid at once, all 522 after one repair round. Muse Ember's first answers
  are less often valid with a modifier (68–81 % against 93 % without: more lines, two steps of one role together); the
  repair round fixes them. A story with a modifier cost 0.0014–0.0016 USD with Muse Ember and 0.0019–0.0021 USD with
  Haiku, repair included (without: 0.0012 and 0.0017). The spike spent **0.8963 USD** of 1.20.
- **Names (review C6):** "tone" and "genre" are the writer's inputs, kept with the story's brief, never in the
  script; "story mood" (`StoryMood`) is the effect pace, set from the tone; "effect style" (`StoryStyle`, paper or
  crayon) is the effect look; the AI scan's tag categories `mood:` and `style:` keep their names (they describe
  drawings). Glossary entries in the [architecture, §12](../architecture/architecture.md#12-glossary).

## Method
- **Tooling:** the story spike's eval (`test/eval/`, [story generation](story-generation.md)) with flow c (one call),
  the same nine inputs and the same instructions word for word. The modifiers travel in the request text after the
  family's prompt (`describeWish` in `story_format.dart`), each as its English label and instruction:
  `Tone (how the story feels): Funny. Make it funny: …`. With no prompt the request says
  `The family gave no prompt. Make up a story in <language> that fits these figures and places.` and a seed follows
  as `Story idea: <label>. <instruction>`. The repair round carries them too. Candidates and runs:
  `test/eval/story_modifiers.dart`; signals: `story_modifiers_signals.dart`.
- **Models:** Muse Ember 1.1 and Haiku 5.5, both at `low` (the writer's default and fallback, plan script-author),
  through `PolicyGateway` and `OpenRouterClient` (`provider.data_collection: "deny"`), text only, no images.
- **Base prompts:** one per input, picked without a tone of its own so a modifier doesn't fight the prompt:
  `room-screen`, `animals-party`, `cat-hearts`, `meadow-dance`, `owl-branch`, `princess-heart`, `path-lost`,
  `library-winter`, `scan-home` (five German, four English).
- **Runs** (`KRITZEL_STORY_MODIFIER_RUNS`): `base` and `again` (the base asked twice: how much two answers to the
  same request differ, the noise floor); each of 8 tones and 8 genres on each base prompt; `blank` and `blankAgain`
  (no prompt, no seed) and each of 10 seeds without a prompt on six inputs (`girl-in-her-room`,
  `cat-by-tree-sideways`, `family-on-meadow-sideways`, `painted-owl-on-branch`, `path-three-screens`,
  `library-prompt-only`); 4 tone-and-genre and 2 seed-and-tone combinations on three inputs; and, after reading the
  first runs, a revised `exciting` instruction (`revised`). Every modifier ran on all nine inputs (seeds on six): the
  budget didn't ask for a subset.
- **Measure (plan Decision 3):**
  - *Reading (the rubric):* stories of each modifier read next to the same input's base story, with both models and
    German and English inputs, 2 to 5 per modifier (about 70 stories, seeds and combinations included): does it show the modifier in plot, wording, ending or
    the effects used? 2 = clearly, 1 = visible but the story is nearly the base, 0 = not. A modifier is recommended
    when most stories read show it clearly or all show it and the signals agree.
  - *Signals* (all 522; `signals.json`): validity, the mood chosen, scenes, lines, words, effects and their kinds,
    exclamations and questions per line, the share of neighbouring lines that rhyme, marker words per 100 words (a
    short German and English stem list per modifier, `markerWords`) against the same input's and model's base story
    ("marker gain", and in how many pairs it rises), and the word distance to the base story (Jaccard over content
    words; a seed is compared with the no-prompt story). The word distance between two answers to the same request is
    **0.72** (base vs again) and **0.74** (blank vs blank): a modifier's distance only counts above that.
- **Not measured:** other models, flows a and b, the change round with modifiers, the story language as an input
  (plan 5 adds it), how children like the stories (the owner can watch them, below).

## Results
Tones and genres (each 18 answers: 9 inputs × 2 models; "rises in": the share of pairs with the base where the
modifier's marker words rise):

| Run | Valid (first / after repair) | Mood chosen | Lines | Effects | "!" per line | Rhyme share | Distance to base | Marker gain (rises in) | Read: clearly shows it |
|---|---|---|---|---|---|---|---|---|---|
| `base` | 17 / 18 of 18 | cheerful 14, calm 4 | 8.4 | 1.4 | 0.69 | 0.05 | 0.72 |  |  |
| `again` | 17 / 18 of 18 | cheerful 14, calm 4 | 7.6 | 1.9 | 0.78 | 0.05 | 0.72 |  |  |
| `tone-funny` | 16 / 18 of 18 | cheerful 18 | 9.6 | 1.9 | 1.35 | 0.02 | 0.81 | +2.5 (78 %) | 2 of 4 (4 visible) |
| `tone-exciting` | 16 / 18 of 18 | exciting 18 | 9.2 | 2.2 | 1.25 | 0.03 | 0.80 | +2.6 (83 %) | 1 of 5 (5 visible) |
| `tone-exciting-v2` | 17 / 18 of 18 | exciting 18 | 9.8 | 2.9 | 1.51 | 0.07 | 0.83 | +3.6 (94 %) | 2 of 3 (3 visible) |
| `tone-calm` | 16 / 18 of 18 | calm 18 | 7.9 | 3.7 | 0.12 | 0.04 | 0.79 | +8.6 (100 %) | 3 of 3 |
| `tone-spooky` | 17 / 18 of 18 | spookyButKind 18 | 9.2 | 3.4 | 0.60 | 0.03 | 0.81 | +4.0 (100 %) | 3 of 3 |
| `tone-sadHopeful` | 17 / 18 of 18 | calm 18 | 8.3 | 2.2 | 0.39 | 0.07 | 0.79 | +4.0 (100 %) | 2 of 3 (3 visible) |
| `tone-serious` | 16 / 18 of 18 | calm 18 | 9.5 | 1.4 | 0.07 | 0.08 | 0.82 | +1.2 (72 %) | 3 of 3 |
| `tone-dreamy` | 15 / 18 of 18 | calm 17, cheerful 1 | 8.4 | 3.5 | 0.62 | 0.08 | 0.78 | +5.7 (100 %) | 3 of 3 |
| `tone-cozy` | 16 / 18 of 18 | cheerful 11, calm 7 | 8.6 | 2.1 | 0.51 | 0.10 | 0.75 | +2.9 (78 %) | 0 of 3 (2 visible) |
| `genre-fairyTale` | 16 / 18 of 18 | cheerful 17, calm 1 | 9.4 | 1.6 | 0.70 | 0.05 | 0.77 | +5.0 (100 %) | 3 of 3 |
| `genre-rhyme` | 13 / 18 of 18 | cheerful 15, calm 3 | 10.7 | 1.7 | 0.47 | 0.30 | 0.83 | rhyme share +0.25 | 3 of 3 |
| `genre-slapstick` | 15 / 18 of 18 | cheerful 18 | 8.9 | 5.1 | 1.23 | 0.07 | 0.79 | +4.1 (94 %) | 1 of 3 (3 visible) |
| `genre-detective` | 15 / 18 of 18 | cheerful 16, calm 1, exciting 1 | 9.9 | 1.7 | 0.84 | 0.06 | 0.81 | +7.3 (100 %) | 3 of 3 |
| `genre-fable` | 15 / 18 of 18 | cheerful 12, calm 6 | 8.7 | 1.7 | 0.51 | 0.06 | 0.83 | +1.1 (83 %) | 3 of 3 |
| `genre-musical` | 15 / 18 of 18 | cheerful 17, calm 1 | 13.0 | 1.2 | 0.48 | 0.17 | 0.77 | +6.1 (100 %) | 2 of 2 |
| `genre-adventure` | 15 / 18 of 18 | cheerful 15, exciting 2, calm 1 | 9.2 | 1.9 | 0.80 | 0.10 | 0.77 | +2.0 (72 %) | 0 of 3 (3 visible) |
| `genre-everyday` | 17 / 18 of 18 | cheerful 12, calm 6 | 8.5 | 0.7 | 0.55 | 0.08 | 0.75 | +0.5 (17 %) | 0 of 4 (2 visible) |

Story seeds and combinations (seeds and blank: 6 inputs × 2 models; combinations: 3 × 2; the distance of a
combination with a prompt is to the base):

| Run | Valid (first / after repair) | Mood chosen | Lines | Effects | Distance to blank |
|---|---|---|---|---|---|
| `blank` | 12 / 12 of 12 | cheerful 8, calm 4 | 7.2 | 2.1 | 0.74 |
| `blank-again` | 12 / 12 of 12 | cheerful 7, calm 5 | 7.1 | 2.2 | 0.74 |
| `seed-birthdaySurprise` | 11 / 12 of 12 | cheerful 12 | 9.3 | 1.8 | 0.88 |
| `seed-brave` | 8 / 12 of 12 | cheerful 12 | 7.8 | 1.6 | 0.88 |
| `seed-helpingHand` | 10 / 12 of 12 | cheerful 10, calm 2 | 8.3 | 2.2 | 0.89 |
| `seed-hideAndSeek` | 12 / 12 of 12 | cheerful 12 | 8.8 | 2.2 | 0.88 |
| `seed-lostAndFound` | 11 / 12 of 12 | cheerful 10, calm 2 | 8.8 | 1.3 | 0.86 |
| `seed-newFriend` | 11 / 12 of 12 | cheerful 10, calm 2 | 8.2 | 1.5 | 0.80 |
| `seed-race` | 10 / 12 of 12 | cheerful 12 | 7.6 | 2.1 | 0.87 |
| `seed-sharing` | 11 / 12 of 12 | cheerful 8, calm 4 | 8.5 | 1.3 | 0.89 |
| `seed-weather` | 11 / 12 of 12 | cheerful 11, calm 1 | 8.6 | 3.6 | 0.86 |
| `seed-wish` | 11 / 12 of 12 | cheerful 11, calm 1 | 7.0 | 2.1 | 0.84 |
| `seed-birthdaySurprise-tone-calm` | 6 / 6 of 6 | calm 6 | 9.3 | 4.5 | 0.88 |
| `seed-lostAndFound-tone-spooky` | 6 / 6 of 6 | spookyButKind 6 | 8.2 | 3.5 | 0.90 |
| `tone-calm-genre-fairyTale` | 6 / 6 of 6 | calm 6 | 11.5 | 4.3 | 0.81 |
| `tone-exciting-genre-rhyme` | 4 / 6 of 6 | exciting 6 | 9.5 | 2.3 | 0.88 |
| `tone-funny-genre-fable` | 6 / 6 of 6 | cheerful 6 | 9.0 | 1.2 | 0.85 |
| `tone-spooky-genre-detective` | 5 / 6 of 6 | spookyButKind 6 | 9.5 | 3.3 | 0.86 |

Further measurements:
- **By model:** Muse Ember 204 of 261 valid at once (base, again, blank: 28 of 30; tones 66 of 81, genres 49 of 72,
  seeds 46 of 60, combinations 15 of 18), all after the repair; 0.3732 USD, 6.8 s per story. Haiku 260 of 261 valid
  at once; 0.5231 USD, 12.5 s per story. The first answers' problems: one role doing two things together (44), too
  long for 90 seconds (29), a role entering twice (2), two lines together (1), a role not in the cast (1).
- **Lengths:** the modifiers add a line or two (8.4 lines in the base; songs 13.0, rhymes 10.7); the calm tone shortens
  and slows (no "!": 0.12 per line), slapstick triples the effects (5.1 per story: fall over 25, rest 23, wobble 12).
- **Effects follow the tone:** calm plays night (16) and rest (37), spooky night (20) and then light or day (13),
  dreamy sparkle (45 against 13 in the base), the weather seed rain, snow, wind and night (3.6 effects per story).
  The calm and spooky stories change the light in the middle of the story, so the writer's end-step rule (plan
  script-author, Decision 15) matters most for them.
- **Combinations** keep both: the mood follows the tone every time (calm + fairy tale: calm 6 of 6; spooky +
  detectives: spookyButKind 6 of 6), and the genre shows as well (exciting + rhymes rhymes; spooky + detectives has
  clues in the dark).
- **The revised exciting text** (slice 4) moved the plot, not only the pace: marker gain +3.6 (rises in 94 %)
  against +2.6 (83 %), 2 of 3 read clearly against 1 of 5, e.g. Quaki's foot is stuck in the fence, two tries fail,
  a song frees him.

## Examples
From the recorded answers (`raw/<model>/<input>__<run>-c.json`), all on the same inputs:
- *Cat looking for her hearts* (Muse Ember, German). Base: "Gefunden! Alle Herzen sind wieder bei mir." **Calm:**
  "Es wird Abend … Wo seid ihr? Ich suche euch ganz leise." → night, rest, "Die kleine Katze schließt die Augen und
  schläft friedlich ein." **A little spooky:** "Es raschelt im Dunkeln – aber es ist nur ein Blatt." → night, then day.
  **In rhymes:** "Die kleine Katze sitzt ganz fein, / ihr Schwanz steht hoch, so froh und klein." **Fairy tale:** "Es
  war einmal …" to "Und wenn sie nicht gestorben sind …". **Fable:** the cat hurries and loses the hearts; "Wer ruhig
  sucht und gut aufpasst, findet Verlorenes wieder." **With songs:** "Ein Herz, zwei Herz, drei Herzchen klein …".
  **Detectives:** "Ich bin eine Detektivin. Ich suche Spuren!". **Serious:** "Ich habe euch gesucht und nicht
  aufgegeben … Wenn etwas verloren geht, suchen wir es gemeinsam."
- *The grumpy branch and the owl* (Haiku, English). **Funny:** "Owl, that sounded like a tooting horn!" **A little
  sad but hopeful:** "My red leaves blew away in the wind. Now I feel all alone." … "Maybe I am not so lonely now."
  **Detectives:** "Clue one: the wind was here. Clue two: the branch looks very sneaky." **Fable:** "The lesson: even
  when you need to rest, look after the ones who share your home." **Slapstick:** "Ha-ha-achoo!" … "Ooh, I am upside
  down! Help!"
- *The animals' party, Quaki is late* (Muse Ember, German). **Funny:** "Wir haben schon deine Quaks gezählt – es waren
  null!" **Warm and cosy** (not recommended): "Wir teilen alles mit dir" – otherwise the base story again.
- *Seeds without a prompt* (girl in her room, Muse Ember): something lost (the red ribbon turns up in the box), a
  birthday surprise ("Psst! Die Überraschung ist fast fertig." – "Nichts! Äh … wir spielen nur Verstecken!"), a race
  ("Auf die Plätze, fertig, los!"), the weather (rain, then night: "dann machen wir es uns gemütlich"). The owl
  (Haiku): a shy new leaf, two leaves who want the same spot, the owl's first flight.

## Recommendation
The list for the writer (plan script-author) and the maker screen (plan prompt-screen); ids are what a story's brief
stores (plan script-format-v3); labels are the chips' texts; the instruction is sent in English after the prompt as
measured (`Tone (how the story feels): <English label>. <instruction>`, `Genre (what kind of story): …`,
`Story idea: …`).

### Tones (pick none or one)
| Id | English | German | Story mood | Instruction |
|---|---|---|---|---|
| `funny` | Funny | Lustig | cheerful | Make it funny: playful mix-ups, silly sounds and surprises a small child laughs at. The characters may tease each other kindly; nobody is mocked or hurt. |
| `exciting` | Exciting | Spannend | exciting | Make it exciting: early on something goes wrong (a thing is lost, stuck, about to fall or to run away) and time is short; the characters hurry, try twice and nearly fail, and a clever idea saves the day at the last moment. Short, quick lines; thrilling, never frightening. (the revised text) |
| `calm` | Calm, for bedtime | Ruhig, zum Einschlafen | calm | Make it calm, like a bedtime story: slow and gentle, soft words, few big movements, and it ends with everyone resting or falling asleep. |
| `spooky` | A little spooky | Ein bisschen gruselig | spookyButKind | Make it a little spooky but kind: shadows, strange noises or a mystery in the dark that turns out to be friendly and harmless. Nobody is hurt; the ending is cosy. |
| `sadHopeful` | A little sad, but hopeful | Ein bisschen traurig, aber hoffnungsvoll | calm | Let it be a little sad but hopeful: someone misses something or feels alone, the others comfort them, and it ends warmly. Keep the sadness gentle. |
| `serious` | Serious | Ernst | calm | Tell it seriously and thoughtfully: no jokes, the characters take a real small problem to heart, talk about it and find a good way out. |

In reserve (measured, works, not in the list): `dreamy` (Dreamy and magical / Verträumt und zauberhaft, calm): "Make
it dreamy and magical: wonder, soft magic, things that float, glow or sparkle, and a gentle surprise." It reads
clearly (sparkle three times the base) but shares calm's mood; it could replace `serious` if the owner prefers
magic over seriousness for small children. Dropped: `cozy` (warm and cosy), which read like the base story.

### Genres (pick none or one)
| Id | English | German | Instruction |
|---|---|---|---|
| `fairyTale` | Fairy tale | Märchen | Tell it as a fairy tale: it begins "Once upon a time" (in the story's language), has a wish, a magic helper or a task tried three times, and ends happily ever after. |
| `rhyme` | In rhymes | In Reimen | Write the spoken lines in simple rhymes in the story's language: lines rhyme in pairs, with a steady, sing-song rhythm. |
| `slapstick` | Slapstick | Klamauk | Make it slapstick: tumbles, bumps, mix-ups and chases shown through movement (falls, spins, hops, wobbles), with a big funny finale. Nobody really gets hurt. |
| `detective` | Little detectives | Kleine Detektive | Make it a little detective story: something is missing or strange, the characters look for clues, ask questions and solve the riddle at the end. |
| `fable` | Fable with a lesson | Fabel mit Lehre | Tell it as a fable: one character makes a small mistake and learns from it; at the end the narrator says the lesson in one short sentence. |
| `musical` | With songs | Mit Liedern | Make it a little musical: at the important moments the characters sing a short song, two to four short rhyming lines, one line per step; the narrator says who starts to sing. |

Dropped: `adventure` (read as the base story with a little more searching, also on the three-screen path) and
`everyday` (the writer's default; marker words rose in 17 % of pairs). Slapstick shows mostly in movement (the effects
triple) and less in the words; it stays, as the stage is where slapstick happens.

### Story seeds (for "no idea"; "Surprise me" picks one at random)
| Id | English | German | Instruction |
|---|---|---|---|
| `lostAndFound` | Something lost is found | Etwas Verlorenes wird gefunden | One character loses something dear, the others help to look for it, and it turns up in an unexpected place. |
| `birthdaySurprise` | A birthday surprise | Eine Geburtstagsüberraschung | It is one character's birthday; the others secretly prepare a surprise, and something almost gives it away. |
| `newFriend` | A new friend | Ein neuer Freund | Someone new arrives or is shy; at first the others are unsure, then they find something they all like and become friends. |
| `helpingHand` | Someone needs help | Jemand braucht Hilfe | One character is stuck or cannot do something alone; the others try different ways to help until one works. |
| `race` | A race | Ein Wettrennen | The characters hold a race or a contest; something unexpected happens on the way, and in the end it matters more to be together than to win. |
| `hideAndSeek` | Hide and seek | Verstecken spielen | The characters play hide and seek; one hides so well that the others start to worry, and the finding is a happy surprise. |
| `sharing` | Sharing is hard | Teilen ist schwer | Two characters both want the same thing; they argue, then find a way to share it or take turns. |
| `brave` | Brave for the first time | Zum ersten Mal mutig | One character is afraid to do something for the first time; with a little help and encouragement they try, and it goes well. |
| `wish` | A wish comes true | Ein Wunsch geht in Erfüllung | One character makes a wish; it comes true in a surprising way, a little differently than expected. |
| `weather` | The weather changes everything | Das Wetter ändert alles | The characters have a plan, then the weather changes (rain, wind, snow or night falls), and they make the best of it. |

### Tone → story mood (fixed table, review C6)
| Tone | `StoryMood` | Measured (the model's own pick, not told) |
|---|---|---|
| funny | cheerful | 18 of 18 |
| exciting | exciting | 18 of 18 (revised text 18 of 18) |
| calm | calm | 18 of 18 |
| spooky | spookyButKind | 18 of 18 |
| sadHopeful | calm | 18 of 18 |
| serious | calm | 18 of 18 |
| (dreamy, in reserve) | calm | 17 of 18 |
| no tone | the writer's pick | cheerful 14, calm 4 of 18 |

The app sets the mood from the table when a tone is picked; the request says it too (`Mood: calm`), so the text and
the effects agree. The models already chose the table's mood every time unprompted, so stating it costs nothing and
makes it certain. How an answer that still names another mood is kept (never dropped) is plan script-author's call.
The table also feeds `EffectMood` for the lighting spike's strength steps (the four moods are the same).

### How the writer and the maker take them
- **Combinable:** one tone, one genre and, without a prompt, one seed; all three together work (combinations above).
  A seed with a prompt was not measured: the maker offers seeds only while the prompt is empty (or puts the seed's
  text into the prompt field as a starting point).
- **No prompt** stays allowed: the writer writes from the chosen stage set and figures (valid 12 of 12).
- **Repair round** stays (Muse Ember's first answers with a modifier are valid 68–81 %); "one role doing two things
  together" is the most common problem it fixes.
- **Look and weather:** the modifiers don't choose the look (paper or crayon stays the writer's pick from the
  drawings' style tags, overridden by the stage setting; plan script-author, revision 3), and the end-step rule for
  weather and light that stops mid-scene applies unchanged (the calm and spooky tones and the weather seed use it
  most).
- **Language:** labels in German and English; the instruction stays English (as every model instruction) and the
  model writes in the story's language (rhymes worked in both).
- **Sample stories** (plan sample-stories) showcase each tone and genre at least once from this list.

### Revised: unbearably boring
The owner's feedback of 2026-12-20 ("make it so boring that it hurts, so that is sarcastically funny again"), plan
[prompt-screen](../plans/m4-story-writing-7-prompt-screen.md), T1b. The new instruction (`unbearablyBoring`, mood calm,
labels unchanged): "Make it so boring that it hurts, and funny again because of it: the narrator explains tiny,
ordinary things at great length and with deep seriousness; for long stretches nothing happens at all; the characters
notice how little happens, sigh and politely complain about it; every exciting setup (a strange noise, a closed door, a
map) fizzles into nothing at once, and even what the family asks for happens in the dullest way possible; one tedious
thing (a counted step, a remark said again) comes back again and again as a running gag. Grey clouds hang over every
scene. Keep it kind and child-friendly, and still a whole story with a beginning and an end."

Live check (2026-12-20, the app's writer on `room-box`, German, one story per model of the `story` slot at `low`):
- *Run 1* (the text without the last clause): both valid at once, mood calm, clouds first in every scene. Muse Ember
  1.1 (3 scenes) read as intended (rubric 2: "Jetzt erklären wir den Deckel. Er liegt oben auf der Kiste. Das nennt
  man oben." – "Ich bin müde vom Zuhören." – "Wie spannend."); Haiku 5.5 (1 scene) mostly only boring (rubric 1: the
  narrator lists the furniture, the girl sighs, but the hedgehog the prompt asks for is found as an ordinary surprise,
  no running gag). `meta/muse-ember-1.1:free` is no longer offered for free ("This model is unavailable for free";
  `modelUnsupported`, nothing paid): not checked.
- *The one tightening:* "even what the family asks for happens in the dullest way possible" and the running gag
  made concrete ("a counted step, a remark said again").
- *Run 2:* both valid at once, mood calm, clouds first in every scene, both read as intended (rubric 2). Haiku: the
  narrator describes the lamp's bulb ("Sie leuchtet ein bisschen, nicht sehr viel, aber ein bisschen"), "Oh je, die
  Lampe leuchtet immer noch.", the box holds a button "genau wie die Knöpfe an den Schubladen", "Wie überraschend.
  Eins, zwei, drei." as the running gag. Muse Ember (2 scenes): "Schritt eins. Schritt zwei. Das war es fast schon."
  three times, "Ein Knopf! Welch ein Ereignis.", "Fast gar nichts ist passiert, und das war wunderschön langweilig."
  The kids' rules held in all four.
- *Spend:* 0.0065 USD by the runner (0.0032 + 0.0033) of the plan's 0.05 USD; key usage 3.0223 → 3.0289 USD.

## Round 2
Measured 2026-12-21 with plan [modifiers-round-2](../plans/m4-one-tap-story-8-modifiers-round-2.md) (batch "One-tap
story", plan 8 of 8). The owner asked for refined texts per idea and per tone and for more surprising and compelling
story ideas (FIRST_DRAFT.md, "Story modifiers"), and let the session apply what measures better and report it ("do it
your way, then report on the chosen texts").

### Summary
- **Question:** do refined texts (a goal, a turn nobody saw coming, a moment to say along, an ending that pays off)
  make the stories more surprising and compelling than round 1's, without losing what round 1 measured (the tone's
  mood, a clear change against the same input without it, valid scripts)? And which new ideas are as good as the list's?
- **Answer:** yes, for every tone and for 17 of the 21 ideas. In a blind reading (rubric 0–10) the tones rose from
  **5.0 to 7.75** on average and the ideas from **5.6 to 7.7**; base and no-prompt stories scored 4.25 and 3.75. The
  moods held for every tone, and every round-2 text stays well above the noise floor. Four ideas read no better and
  keep round 1's text (`race`, `rescue`, `somethingEscapes`, `unexpectedVisitor`). Four of six new ideas join the
  list (`misunderstoodMonster`, `raceAgainstTime`, `upsideDownDay`, `bigShow`), so it holds 25 ideas.
- **Length:** round 2's longer `serious` and `dreamy` each wrote one story too long for 90 s (after the repair round);
  one tightening ("Keep it short: a few lines per scene.") made both valid 4 of 4 and is in the applied texts.
- **Scenes (plan 4's note):** Haiku writes one scene mostly on a one-screen input without a prompt, not with a tone.
  The refined idea texts lower that share from 13 of 21 to 9 of 21 stories but don't remove it (below).
- **Cost:** 0.3764 USD of the 0.40 cap (key usage 3.1381 → 3.5145), 192 stories at about 0.002 USD each.

### Method
- **The app's own writer**, not round 1's prototype: the eval drives `buildStoryRequest`, `OpenRouterScriptAuthor`
  (one retry, one repair round) and the `PolicyGateway` with `OpenRouterClient` (`data_collection: deny`, text only),
  with Muse Ember 1.1 and Haiku 5.5 at low effort. So round 1's texts ran again on the same writer (the `-r1` jobs),
  and both rounds meet on the same inputs and models.
- **Candidate texts without changing the app:** a candidate replaces its line in the request text before each send
  (`WriterPrompt.rewrites`; strict: a line not found stops the job unsent, checked in the dry run). A new idea is built
  with the carrier idea `wish` and its line swapped.
- **Inputs** (round 1's): tones on `cat-by-tree-sideways` (German, one screen, the cat with her hearts) and
  `path-three-screens` (English, three screens, the lost frog's way home); ideas without a prompt on
  `girl-in-her-room` (German, one screen) and `path-three-screens`; base, again, blank and blank again on them (the
  noise floor on this writer); two combinations with genres (`exciting` + `rhyme`, `calm` + `fairyTale`) on the cat.
- **Design, adapted to the cap:** tones on both inputs × both models × both rounds (64); each of the 21 ideas on one of
  the two inputs in turn × both models × both rounds (84, not the planned 168); each new idea on one input × both
  models (12, not 24); combinations (8, three Haiku ones skipped by a run's budget); the pilot (16) and the tightening
  (8). The pilot showed 0.0018 USD a story on the app's writer (round 1's estimate: 0.0017), so the ideas ran on one
  input each to leave room for the tightening.
- **Blind reading:** the session read every valid story of a group (one modifier, both rounds, both models; or base,
  blank, a new idea, a combination) under random four-letter codes, shuffled, without knowing the round, and scored
  it on the plan's rubric: twist, stakes, memorable moment, fit to the modifier, child-friendly, 0–2 each. The keys
  and the scores are in `story-modifiers/round-2/reading/`, resolved into `round-2/rubric.json`. The combinations were
  scored the same way but per combination, so they are not blind to the round.
- **Signals** (round 1's, `round-2/signals.json`): mood chosen, lines, scenes per model, marker words, word distance to
  the base story and between the two rounds' stories on the same input and model.
- **The bar** (Decision 4, made concrete): a round-2 text replaces round 1's when its rubric mean is at least 1.0
  higher on the same inputs and models, its stories stay valid as often, a tone keeps its mood and the stories stay
  above the noise floor's word distance (0.665 with a prompt, 0.766 without). A new idea joins at 7.0 or more, the
  lowest score of an applied list idea.

### Results
| | Round 1 | Round 2 |
|---|---|---|
| Tones: rubric mean (8 tones, 0–10) | 5.0 | 7.75 (`serious`, `dreamy` tightened: 6.25, 7.5) |
| Ideas: rubric mean (21 ideas) | 5.6 | 7.7 |
| Twist (0–2), tones / ideas | 0.2 / 0.6 | 1.4 / 1.6 |
| Memorable moment (0–2), tones / ideas | 0.4 / 0.4 | 1.5 / 1.1 |
| Valid, tones | 31 of 32 (`unbearablyBoring` 3 of 4) | 29 of 32 (`serious`, `dreamy`, `unbearablyBoring` 3 of 4 each); 31 of 32 with the tightened `serious` and `dreamy` |
| Valid, ideas | 42 of 42 | 42 of 42 |

- **References:** base 4.25 (no twist, no memorable moment), blank (no prompt) 3.75. Base asked twice differs by a word
  distance of 0.665, blank by 0.766: the noise floor. Every tone's round-2 stories lie 0.76–0.84 from the base and
  0.73–0.84 from round 1's story on the same input and model; every idea's round-2 stories 0.83–0.96 from the blank.
- **Moods:** unchanged in both rounds (funny → cheerful, exciting → exciting, spooky → spookyButKind, the rest →
  calm), 4 of 4 per tone and round.
- **Lines:** round 2's stories are a little longer (tones 10.2 → 10.9 lines a story, ideas 9.5 → 10.6), well within
  the 90 s limit after the tightening.
- **Marker words** (round 1's counts of words like "giggle", "shadow", "dream") rose for `spooky` and fell for
  `exciting`, `dreamy`, `funny` and `unbearablyBoring`: round 2 asks for a plot shape, not for words, so the reading,
  not the markers, decided.
- **Combinations** (not blind): `calm` + `fairyTale` 5 → 9 (Muse only), `exciting` + `rhyme` 7 → 8; the genre showed in
  both rounds (rhymes, "once upon a time"), so the refined tones don't drown the genres.
- **Why the four ideas keep round 1:** `race` (6.0 → 6.5) and `unexpectedVisitor` (6.5 → 7.0) gained too little;
  `rescue` (6.5 → 6.5) and `somethingEscapes` (7.5 → 6.5) not at all (round 1's `somethingEscapes` already reads well:
  the girl stops chasing and the box comes back by itself).
- **New ideas:** `raceAgainstTime` 9.0, `upsideDownDay` 8.5, `bigShow` 8.0, `misunderstoodMonster` 7.5 join;
  `invention` 6.5 (the invention works at once in one story) and `whoIsWho` 4.5 (confusing with the few figures of one
  picture) don't.

### Scene counts (plan 4's note)
Plan 4's live check saw Haiku write only one scene in 7 of 8 stories. Here, valid stories by scenes:

| Model | Input and run | Round 1 | Round 2 |
|---|---|---|---|
| Haiku 5.5 | ideas on the one-screen room (German) | 1 scene in 9 of 11 | 1 scene in 6 of 11 |
| Haiku 5.5 | ideas on the three-screen path (English) | 1 scene in 4 of 10 | 1 scene in 3 of 10 |
| Haiku 5.5 | tones (cat and path; round 2 with the tightening) | 0 of 15 (2–3 scenes) | 0 of 18 (2–4 scenes) |
| Haiku 5.5 | no modifier (base, blank): room / path | 2 of 2 / 0 of 4 | |
| Muse Ember 1.1 | ideas | 1 of 21 | 0 of 21 |
| Muse Ember 1.1 | tones | 0 of 16 (3–4 scenes) | 0 of 19 (3–4 scenes) |

- Haiku's single scene belongs to a one-screen input without a prompt: there is one place and no wish to stretch.
  With a tone, even on the one-screen cat, it wrote 2–3 scenes in both rounds.
- The refined idea texts change it somewhat (13 of 21 → 9 of 21 one-scene stories), because a turn and a payoff
  invite a second scene, but they don't remove it. A one-scene story is valid and plays; if more scenes are wanted on
  one-screen inputs, that is a writer instruction (scenes per place), not a modifier text: left for the writer's next
  revision (`TASKS.md`).

### Examples
- **Funny, round 2** (Muse, path): Quaki's "Ribbit-boing!" comes back after every try; Little Cat takes it for "spin"
  and spins them dizzy; the owl wakes from the very sound and shows the way: "Home is back past the fence, along my hop
  circle!" Round 1 on the same input: the friends simply walk Quaki home.
- **A little spooky, round 2** (Haiku, cat, German): "Ein leises Knarren kommt aus der Dunkelheit ... Husch, husch,
  was schleicht da herum?" – the whisper is a shy little ghost who kept the hearts safe and invites the cat to a party.
  Round 1: a search in the dark that finds the hearts.
- **Unbearably boring, round 2** (Muse, cat, German): "Der Strich ist grau. Er ist lang. Er ist nicht besonders
  spannend." – "Eins, zwei, drei." as the running gag – "Oh, jetzt passiert das Aufregendste überhaupt. Aber die Katze
  zählt weiter und schläft fast ein." – "Habe ich etwas verpasst?"
- **That's mine!, round 2** (Haiku, room, German): "Meins, meins, meins!" back and forth, then a note pops out of the
  box: "Diese Kiste gehört allen zusammen!"
- **The spell goes wrong, round 2** (Muse, path): "Trippel-Trappel-Puss!" makes Hoppel tiny instead of the box; the owl
  says the word only works when friends say it together; a giggle-hop stays as a magic leftover.
- **New: upside-down day** (Haiku, path): the cat barks; the owl had wished for one wrong day; afterwards the cat may
  bark on Sundays.

### Chosen texts
Applied in `stories/writing/domain/story_modifiers.dart`; labels unchanged, the new ideas with labels in both
languages (in the list, like every modifier). Each line: the rubric mean round 1 → round 2 (0–10) and valid stories.
The owner can remove or revert any of them.

#### Tones (all eight take round 2's text)

- **Funny** (`funny`; Lustig): rubric 5 → 7.5, valid 4/4 → 4/4.
  - Round 1: Make it funny: playful mix-ups, silly sounds and surprises a small child laughs at. The characters may tease each other kindly; nobody is mocked or hurt.
  - **Now:** Make it funny: one character wants something and a silly misunderstanding keeps getting in the way, each try sillier than the last; a funny word or sound comes back three times, so children can shout it along; at the end a surprise turns the whole mix-up around. The characters may tease each other kindly; nobody is mocked or hurt.
- **Exciting** (`exciting`; Spannend): rubric 6 → 7.75, valid 4/4 → 4/4.
  - Round 1: Make it exciting: early on something goes wrong (a thing is lost, stuck, about to fall or to run away) and time is short; the characters hurry, try twice and nearly fail, and a clever idea saves the day at the last moment. Short, quick lines; thrilling, never frightening.
  - **Now:** Make it exciting: right at the start something goes wrong (a thing is lost, stuck, about to fall or to run away) and must be put right soon, for a reason the listener understands; the first try fails, the second makes it worse, and just when it seems too late a turn nobody saw coming saves the day (the smallest one helps, or the problem itself becomes the answer). Short, quick lines and one urgent call the characters repeat; thrilling, never frightening.
- **Calm, for bedtime** (`calm`; Ruhig, zum Einschlafen): rubric 5.25 → 7.5, valid 4/4 → 4/4.
  - Round 1: Make it calm, like a bedtime story: slow and gentle, soft words, few big movements, and it ends with everyone resting or falling asleep.
  - **Now:** Make it calm, like a bedtime story: slow and gentle, soft words, few big movements. Give it one small wish before sleep (a last thing to find, see or say) and one soft surprise on the way (the moon answers, a strange sound is a friend snoring); a quiet phrase comes back like a lullaby, and it ends with the wish fulfilled and everyone resting or falling asleep.
- **A little spooky** (`spooky`; Ein bisschen gruselig): rubric 4.25 → 8.25, valid 4/4 → 4/4.
  - Round 1: Make it a little spooky but kind: shadows, strange noises or a mystery in the dark that turns out to be friendly and harmless. Nobody is hurt; the ending is cosy.
  - **Now:** Make it a little spooky but kind: in the dark, a strange noise, a shadow or a missing thing makes the characters wonder who is there; they go and find out together, each clue a little stranger (a creak, a shape, a whisper), with a shivery line the listener can whisper along; the answer is a surprise that turns the fright into a laugh or a new friend (the "ghost" is shy, lost or preparing a party). Nobody is hurt; the ending is cosy.
- **A little sad, but hopeful** (`sadHopeful`; Ein bisschen traurig, aber hoffnungsvoll): rubric 4.25 → 8, valid 4/4 → 4/4.
  - Round 1: Let it be a little sad but hopeful: someone misses something or feels alone, the others comfort them, and it ends warmly. Keep the sadness gentle.
  - **Now:** Let it be a little sad but hopeful: someone misses something or someone, or feels left out, and says so honestly; the others first try to cheer them up the wrong way, then really listen; something small from earlier in the story becomes the key to the comfort (a song, a keepsake, a new way to stay close), and it ends warmly. Keep the sadness gentle and real.
- **Serious** (`serious`; Ernst): rubric 5 → 6.25, valid 4/4 → 4/4 (the tightened text; round 2 without it: 7.67, valid 3/4).
  - Round 1: Tell it seriously and thoughtfully: no jokes, the characters take a real small problem to heart, talk about it and find a good way out.
  - **Now:** Tell it seriously and thoughtfully: no jokes. A real small problem matters to the characters (a promise that is hard to keep, something unfair, a choice that costs something); show what is at stake, let one character make a mistake or a hard choice, let them talk honestly, and let the way out ask for courage, so the ending feels earned. Keep it short: a few lines per scene.
- **Dreamy and magical** (`dreamy`; Verträumt und zauberhaft): rubric 4.25 → 7.5, valid 4/4 → 4/4 (the tightened text; round 2 without it: 7, valid 3/4).
  - Round 1: Make it dreamy and magical: wonder, soft magic, things that float, glow or sparkle, and a gentle surprise.
  - **Now:** Make it dreamy and magical: something ordinary begins to float, glow or sparkle and invites the characters into a little wonder; the magic keeps one simple rule (it only works while they hold hands, it fades at the first yawn), the rule matters at the turning point, and a gentle surprise at the end leaves a little magic behind. Keep it short: a few lines per scene.
- **Unbearably boring** (`unbearablyBoring`; Unerträglich langweilig): rubric 6 → 8.33, valid 3/4 → 3/4.
  - Round 1: Make it so boring that it hurts, and funny again because of it: the narrator explains tiny, ordinary things at great length and with deep seriousness; for long stretches nothing happens at all; the characters notice how little happens, sigh and politely complain about it; every exciting setup (a strange noise, a closed door, a map) fizzles into nothing at once, and even what the family asks for happens in the dullest way possible; one tedious thing (a counted step, a remark said again) comes back again and again as a running gag. Grey clouds hang over every scene. Keep it kind and child-friendly, and still a whole story with a beginning and an end.
  - **Now:** Make it so boring that it hurts, and funny again because of it: the narrator explains tiny, ordinary things at great length and with deep seriousness; for long stretches nothing happens at all; the characters notice how little happens, sigh and politely complain about it; every exciting setup (a strange noise, a closed door, a map) fizzles into nothing at once, and even what the family asks for happens in the dullest way possible; one tedious thing (a counted step, a remark said again) comes back again and again as a running gag. Grey clouds hang over every scene. The ending pays it off: the one truly exciting thing finally happens, and everyone misses it (they are busy counting, or have dozed off). Keep it kind and child-friendly, and still a whole story with a beginning and an end.

#### Story ideas

- **Something lost is found** (`lostAndFound`; Etwas Verlorenes wird gefunden): rubric 4.5 → 7.5.
  - Round 1: One character loses something dear, the others help to look for it, and it turns up in an unexpected place.
  - **Now:** One character loses something dear and needs it back before something important (a party, bedtime, a goodbye); the others help to search, each sure of a different place, and each wrong place brings a funny find; it was somewhere nobody expected (someone was using it, sitting on it, or it was looking for its owner too), and finding it makes the important moment even better.
- **A birthday surprise** (`birthdaySurprise`; Eine Geburtstagsüberraschung): rubric 5.5 → 8.5.
  - Round 1: It is one character's birthday; the others secretly prepare a surprise, and something almost gives it away.
  - **Now:** It is one character's birthday; the others secretly prepare a surprise and must keep the birthday child away, with excuses that get sillier each time and near-misses that almost give it away; the turn: the birthday child was secretly preparing something for them too, or the surprise goes wrong and turns out even better.
- **A new friend** (`newFriend`; Ein neuer Freund): rubric 3.5 → 7.5.
  - Round 1: Someone new arrives or is shy; at first the others are unsure, then they find something they all like and become friends.
  - **Now:** Someone new arrives who seems strange at first (too loud, too quiet, too big, or does things differently), and the others keep their distance; then the newcomer's odd habit turns out to be exactly what saves or delights everyone, and they become friends; at the end they all do the odd thing together.
- **Someone needs help** (`helpingHand`; Jemand braucht Hilfe): rubric 4.5 → 7.
  - Round 1: One character is stuck or cannot do something alone; the others try different ways to help until one works.
  - **Now:** One character is stuck or cannot do something alone, and it matters now; the others try one way after another, each in their own style, and each try fails in its own funny way; the help that works comes from the one nobody expected (the smallest, the shyest, or the one who was stuck), and they cheer together.
- **A race** (`race`; Ein Wettrennen): rubric 6 → 6.5: **round 1's text kept.**
  - Kept: The characters hold a race or a contest; something unexpected happens on the way, and in the end it matters more to be together than to win.
  - Round 2, not taken: The characters hold a race or a contest for a prize everyone wants; one is sure to win and boasts a little; on the way something unexpected happens (a shortcut goes wrong, someone stops to help another), and the end turns it around: the helper is cheered, or they cross the line together. Being together matters more than winning.
- **Hide and seek** (`hideAndSeek`; Verstecken spielen): rubric 6.5 → 8.
  - Round 1: The characters play hide and seek; one hides so well that the others start to worry, and the finding is a happy surprise.
  - **Now:** The characters play hide and seek; one hides so well that the others start to worry and search everywhere, calling the same call again and again; the turn: the hidden one was right in front of them all along, or fell asleep in the hiding place, or found something amazing there, and the finding is a happy surprise.
- **Sharing is hard** (`sharing`; Teilen ist schwer): rubric 4.5 → 7.5.
  - Round 1: Two characters both want the same thing; they argue, then find a way to share it or take turns.
  - **Now:** Two characters both want the same thing and neither gives in; they argue, pull and plot, and the quarrel grows sillier until the thing is nearly lost; then they find out it is much more fun with two (a game for two, a seesaw, a song with two voices) and end up using it together.
- **Brave for the first time** (`brave`; Zum ersten Mal mutig): rubric 5.5 → 9.
  - Round 1: One character is afraid to do something for the first time; with a little help and encouragement they try, and it goes well.
  - **Now:** One character is afraid to do something for the first time and has a good reason to want it; they try and back out once, the others encourage them, each in their own way; at the turning point someone else needs them, so they do it without thinking. It goes well, and they say one proud line children will want to say themselves.
- **A wish comes true** (`wish`; Ein Wunsch geht in Erfüllung): rubric 6 → 8.
  - Round 1: One character makes a wish; it comes true in a surprising way, a little differently than expected.
  - **Now:** One character makes a wish; it comes true, but word for word and with a catch (a wish for more friends brings a noisy crowd, a wish to fly means no landing); the fun grows until the catch becomes a problem, a clever second idea fixes it, and they end up with what they really wanted.
- **The weather changes everything** (`weather`; Das Wetter ändert alles): rubric 4 → 7.5.
  - Round 1: The characters have a plan, then the weather changes (rain, wind, snow or night falls), and they make the best of it.
  - **Now:** The characters have a plan they look forward to, then the weather changes (rain, wind, snow or night falls) and spoils it; they try to carry on anyway and it goes wrong in a funny way; then someone finds what the new weather is good for (jumping in puddles, a kite, a snow friend, stars), and it ends better than the plan.
- **Rescue** (`rescue`; Die Rettung): rubric 6.5 → 6.5: **round 1's text kept.**
  - Kept: Someone is trapped or in trouble (up high, in a hole, on the far side of water); the others hurry to the rescue, the first try fails, and a brave, clever idea brings everyone back safe.
  - Round 2, not taken: Someone is trapped or in trouble (up high, in a hole, on the far side of water) and it is getting worse (the water rises, the branch bends, night falls); the others hurry to the rescue, the first try fails, the second nearly works, and a brave, clever idea with something seen earlier in the story brings everyone back safe.
- **Fight the dragon** (`fightTheDragon`; Kampf gegen den Drachen): rubric 6 → 8.
  - Round 1: A dragon (or the biggest, wildest figure) blocks the way or guards something; the heroes face it with courage, tricks and wit. Nobody is hurt: in the end the dragon is outwitted, tamed or turns out to need a friend.
  - **Now:** A dragon (or the biggest, wildest figure) blocks the way or guards something the heroes need; they face it with courage, but the first plan (sneak past, shout, a trick) fails in a funny way; then they find out why the dragon guards it (it is lonely, scared, or protecting something small), and in the end the dragon is outwitted, tamed or becomes a friend. Nobody is hurt.
- **That's mine!** (`thatsMine`; Das gehört mir!): rubric 7.5 → 9.
  - Round 1: Two or more characters claim the same thing at the same moment, each sure it is theirs; the quarrel grows bigger and funnier until a surprise shows whose it really is, or that it belongs to everyone.
  - **Now:** Two or more characters claim the same thing at the same moment, each sure it is theirs and with a reason; the quarrel grows bigger and funnier as everyone takes sides, with "That's mine!" said again and again; a surprise shows whose it really is (the smallest, quietest one's, or nobody's at all) or that it belongs to everyone, and they laugh at the whole quarrel.
- **Defense!** (`defense`; Verteidigung!): rubric 4.5 → 8.
  - Round 1: The characters must defend their place or a treasure against a playful invader (a gust of wind, a hungry animal, a rival team); they build, block and plan together, and their teamwork holds. A playful contest; nobody gets hurt.
  - **Now:** The characters must defend their place or a treasure against a playful invader (a gust of wind, a hungry animal, a rival team); the first defense falls apart, they rebuild with a plan where everyone has a part, the invader comes back stronger, and they win by a trick only teamwork makes possible, or by turning the invader into a friend. A playful contest; nobody gets hurt.
- **Attack!** (`attack`; Angriff!): rubric 4.5 → 6.5.
  - Round 1: The characters plan a cheeky, playful attack (a tickle raid, a pillow fight, a surprise splash, storming a sandcastle); it goes wonderfully right or wrong, and everyone laughs together at the end. Never mean; nobody gets hurt.
  - **Now:** The characters plan a cheeky, playful attack (a tickle raid, a pillow fight, a surprise splash, storming a sandcastle) with a secret plan and a battle cry; the plan goes wrong in a funny way (the target saw it coming, or the attackers get each other), the target strikes back, and everyone ends up laughing together. Never mean; nobody gets hurt.
- **A spell goes wrong** (`spellGoesWrong`; Ein Zauber geht schief): rubric 6.5 → 9.
  - Round 1: Someone tries a magic spell or a wish, but it goes wrong in a funny way (something shrinks, grows, swaps or floats away); they must undo it before it is too late.
  - **Now:** Someone tries a magic spell or a wish to make things better, but it goes wrong in a funny way (something shrinks, grows, swaps or floats away) and keeps getting worse, the magic word said wrong in a funnier way each time; they must undo it before it is too late, and it works only when they say it together, leaving one small, funny change behind.
- **Swapped!** (`swapped`; Vertauscht!): rubric 5 → 7.5.
  - Round 1: Two characters swap places, jobs or voices (by magic or a dare) and find out how hard the other one's day is; at the end they swap back, a little wiser.
  - **Now:** Two characters swap places, jobs or voices (by magic or a dare), each sure the other one's life is easier; they find out in funny trouble how hard the other one's day is; at the turning point each saves the other's day with what they know from their own, and at the end they swap back, a little wiser.
- **The treasure map** (`treasureMap`; Die Schatzkarte): rubric 6.5 → 8.
  - Round 1: The characters find a treasure map; they follow its clues from place to place, solve a small riddle at each stop, and the treasure at the end is a surprise.
  - **Now:** The characters find a treasure map; they follow its clues from place to place and solve a small riddle at each stop, while a mishap or a rival makes them hurry; the treasure is a surprise worth more than gold (something that belonged to one of them, a friend, a memory), and the map was made by someone they know.
- **Something escapes** (`somethingEscapes`; Etwas büxt aus): rubric 7.5 → 6.5: **round 1's text kept.**
  - Kept: Something gets away and runs off (a pet, a balloon, a hat in the wind, a toy); the characters chase it, it keeps slipping away, and they catch it in an unexpected way.
  - Round 2, not taken: Something gets away and runs off (a pet, a balloon, a hat in the wind, a toy) and must be caught before something happens; the characters chase it, it keeps slipping away in funnier ways, each try ends with someone in a heap, and at last they catch it in an unexpected way (it comes back on its own, or leads them somewhere wonderful).
- **The big secret** (`bigSecret`; Das große Geheimnis): rubric 6.5 → 8.5.
  - Round 1: One character has a big secret and tries hard to keep it; the others notice something strange and get curious, and when the secret comes out it is a happy surprise.
  - **Now:** One character has a big secret and tries hard to keep it, with clumsy excuses; the others notice something strange, get curious and make wilder and wilder guesses; when the secret comes out it is a happy surprise, and it was for them all along.
- **An unexpected visitor** (`unexpectedVisitor`; Unerwarteter Besuch): rubric 6.5 → 7: **round 1's text kept.**
  - Kept: Someone nobody expected suddenly arrives (from far away, from the sky or out of a dream); at first it causes confusion, then the visitor brings something wonderful, or needs help to get home.
  - Round 2, not taken: Someone nobody expected suddenly arrives (from far away, from the sky or out of a dream) and does everything a little wrong at first (misunderstands words, uses things the wrong way), which causes confusion; then the visitor brings something wonderful, or needs help to get home, and the welcome or the goodbye is the moment everyone remembers.

#### New story ideas

- **The misunderstood monster** / **Das missverstandene Monster** (`misunderstoodMonster`): rubric 7.5, valid 2/2: **joined the list**.
  - Everyone is afraid of one character, the "monster" (it is big, loud, odd-looking or growls), and they hide from it or chase it away; one brave character comes close and finds out what it really wants (help, a friend, its lost little one); the others see their mistake, and the monster becomes the hero of the ending. Nobody is hurt.
- **Race against time** / **Wettlauf gegen die Zeit** (`raceAgainstTime`): rubric 9, valid 2/2: **joined the list**.
  - Something must be done before a clear moment (before the sun sets, before the guests arrive, before the ice cream melts); the characters count down out loud, each step takes longer than planned, something goes wrong at the worst moment, and they make it just in time, or a little late in a way that is even better.
- **Who is who?** / **Wer ist wer?** (`whoIsWho`): rubric 4.5, valid 2/2: not taken.
  - Two characters are mixed up (they look alike, wear the same hat, or a name gets confused); everyone treats each like the other, which leads to funnier and funnier trouble; the two notice and play along for a while, until the truth comes out in a big, funny reveal.
- **The invention** / **Die Erfindung** (`invention`): rubric 6.5, valid 2/2: not taken.
  - One character builds an invention to help (a tidying machine, a flying chair, a helper robot); it works at first, then does far too much (tidies away everything, flies off, helps too hard); the others chase it and try to stop it, and in the end its too-much is useful exactly once before it is switched off.
- **The big show** / **Die große Vorstellung** (`bigShow`): rubric 8, valid 2/2: **joined the list**.
  - The characters put on a show; each wants their own part to be the best and practises; at the show everything goes wrong (forgotten lines, a falling prop, the star gets stage fright), and they save it by making the mistakes part of the show, which the audience loves most.
- **Upside-down day** / **Der verkehrte Tag** (`upsideDownDay`): rubric 8.5, valid 2/2: **joined the list**.
  - One morning everything is the wrong way round (night instead of day, the cat barks, things fall upwards); the characters try to find out why and to put it right, each fix making it stranger; the cause is small and surprising (a wish for one wrong day, a clock turned backwards), and after putting it right they keep one wrong-way thing because it was fun.

### Cost
| Run | Jobs | Runner's spend (USD) |
|---|---|---|
| Pilot: base, again, blank, blank again | 16 | 0.0290 |
| Tones and combinations (three Haiku tone jobs rerun) | 69 | 0.1491 + 0.0144 |
| New ideas | 12 | 0.0216 |
| The 21 ideas, both rounds | 84 | 0.1561 |
| Tightening of `serious` and `dreamy` | 8 | 0.0194 |
| | **189 sent** (3 skipped) | **0.3896**; key usage 3.1381 → 3.5145 (0.3764) |

### Deviations from the plan
- Round 2 ran on the app's writer, so round 1's texts ran again (`-r1`): plans 1–7 changed the writer since round 1.
- The 21 ideas and the new ideas ran on one input each, not two: the pilot's cost per story left too little room
  otherwise; tones kept both inputs.
- Three Haiku combinations were skipped when a run reached its own budget; the combination check rests on Muse and
  one Haiku story.
- The new ideas' labels are in the list's `en` and `de` fields like every modifier's, not in the ARB files (the plan
  named l10n): the list carries its labels since plan script-author.

### Reproduce (round 2)
From the repository root (paid; the key is read inside the command only):
```sh
KRITZEL_EVAL_OPENROUTER_KEY="$(cat ~/.config/kritzel-eval/openrouter.key)" \
  KRITZEL_EVAL_MODELS=meta/muse-ember-1.1@low,anthropic/claude-haiku-5.5@low \
  KRITZEL_STORY_ROUND2=base,again,blank,blankAgain,tones,seeds,newSeeds,combos,tightened \
  KRITZEL_EVAL_BUDGET_USD=0.40 KRITZEL_EVAL_CONCURRENCY=8 flutter test test/eval/story_eval_test.dart
KRITZEL_STORY_SIGNALS=round2 KRITZEL_STORY_READ=build/eval/read \
  flutter test test/eval/story_modifiers_signals_test.dart   # signals.json, blind texts + new keys
# score each group into build/eval/read/<group>.scores.json (code → twist, stakes, memorable, fit, childFriendly, note)
KRITZEL_STORY_SIGNALS=round2 KRITZEL_STORY_SCORES=build/eval/read \
  flutter test test/eval/story_modifiers_signals_test.dart   # rubric.json, signals.json with the rubric
```
`KRITZEL_STORY_ROUND2_ROUNDS=r1|r2` limits to one round; `KRITZEL_STORY_TONES` and `KRITZEL_STORY_SEEDS` to some
modifiers. Results: `story-modifiers/round-2/raw/<model>/<input>__<run>-write.json` (answers and call records, no key,
no request text), `scripts/`, `results.json`, `signals.json`, `rubric.json`, `reading/` (codes, keys, scores).

## How to watch the stories
The developer player (see [story generation](story-generation.md#how-to-watch-the-stories)) also bundles these
stories: `KRITZEL_STORY_BUNDLE=1 flutter test test/eval/story_player_bundle_test.dart` writes them under
`build/eval/story-player/stories/modifiers/` (last run: 698 stories in all, 522 of them from this spike, 41 figures,
16 plates). The list's filter finds them by `modifiers`, a tone, genre or seed id (e.g. `spooky`, `rhyme`,
`birthdaySurprise`) or an input (`cat-by-tree`). Suggested: `cat-by-tree-sideways__tone-calm`,
`__tone-spooky`, `__genre-rhyme`, `animals-in-enclosures__tone-exciting-v2`, `girl-in-her-room__seed-birthdaySurprise`.

## Cost
| Slice | Runs | Jobs | Runner's spend (USD) | Key usage before → after |
|---|---|---|---|---|
| 1 | base, again, blank, blankAgain, 7 tones | 186 | 0.3054 | 0.0164 → 0.3298 |
| 2 | 8 genres, tone serious | 162 | 0.2972 | 0.3298 → 0.6351 |
| 3 | 10 seeds, 6 combinations | 156 | 0.2602 | 0.6351 → 0.8929 |
| 4 | revised exciting | 18 | 0.0335 | 0.8929 → 0.9248 |
| | | **522** | **0.8963** | 0.9084 (0.0121 of it from the parallel spikes on the same key) |

## Owner decisions
None blocking (plan Decision 6: the batch continues with this list). Open to change at any time:
1. `serious` or `dreamy` as the sixth tone (both read clearly; recommended: `serious`, as listed by the owner).
2. Whether slapstick stays (it shows mostly in the movements).
3. Optional: watch a few stories in the developer player.

## Reproduce
From the repository root (paid; the key is read inside the command only):
```sh
KRITZEL_EVAL_OPENROUTER_KEY="$(cat ~/.config/kritzel-eval/openrouter.key)" \
  KRITZEL_EVAL_MODELS=meta/muse-ember-1.1@low,anthropic/claude-haiku-5.5@low \
  KRITZEL_STORY_MODIFIER_RUNS=base,again,blank,blankAgain,tones KRITZEL_EVAL_BUDGET_USD=0.40 \
  KRITZEL_EVAL_CONCURRENCY=8 flutter test test/eval/story_eval_test.dart
KRITZEL_STORY_SIGNALS=1 flutter test test/eval/story_modifiers_signals_test.dart   # signals.json
```
Results: `story-modifiers/raw/<model>/<input>__<run>-c.json` (answers and call records, no key, no request text),
`scripts/` (the playable scripts), `results.json`, `signals.json`.
