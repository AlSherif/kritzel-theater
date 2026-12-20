---
type: Evaluation
title: "Story modifiers: tones, genres and story seeds"
description: 'The story modifiers spike of M4 (plan story-modifiers-spike). Eight tones, eight genres and ten story seeds sent with the story spike''s prototype writer through the real ai_access gateway (data_collection deny, text only) on its nine inputs from the six real photos, with Muse Ember 1.1 and Haiku 5.5 at low effort, flow c; 522 stories against a base asked twice (the noise floor) and a no-prompt case. Measured by reading (a rubric) and by cheap signals (mood chosen, lines, effects, punctuation, rhymes, marker words, word distance to the unmodified story). Recommends six tones, six genres and all ten seeds with labels and instruction texts, the fixed table tone to StoryMood, and the names tone, genre, story seed, story mood and effect style (review C6). Spend 0.90 of 1.20 USD. Revised 2026-12-20 (plan prompt-screen): "unbearably boring" made so boring that it hurts and is funny again, checked live on both story models (0.0065 USD).'
tags: [evaluation, stories, writing, ai, openrouter, story-generation, tone, genre, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-19T23:30:00Z }
---

# Story modifiers: tones, genres and story seeds
Status: measured 2026-12-19 with plan [story-modifiers-spike](../plans/m4-story-writing-3-story-modifiers-spike.md)
(batch "Story writing", plan 3 of 11). The batch continues with the recommended list (plan Decision 6); the owner can
change it later (it becomes a list in `stories/writing/domain` with the writer, plan
[script-author](../plans/m4-story-writing-5-script-author.md)). Watching a few of the stories in the developer player
is optional.

## Summary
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
