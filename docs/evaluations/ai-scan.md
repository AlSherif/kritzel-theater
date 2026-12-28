---
type: Evaluation
title: "AI scan: vision models on the six real photos"
description: The AI scan request (one straightened drawing in; per figure a rough box, name, default role, orientation, size class, description and tags) and the parts request (one cut-out figure in; its movable parts with attach points and links) run on the six real photos for several paid and free vision models through OpenRouter with data_collection deny; boxes measured against expected.json, roles, names and tags side by side, parts drawn as local overlays; cost and time per model. Plus asking again for one figure (plan ask-the-ai-again, 13 of 13 valid, every family name kept, a sent "what" only repeated so only the family's is sent, 0.0086 USD), the mouth in the parts answer, per figure against per drawing (plan mouths, 20 of 20 drawn mouths found both ways, per drawing chosen for the one-tap chain, 0.022 USD), the one-tap chain on the six photos (plan one-tap-story, a prompt naming a figure reached the scan and the story 6 of 6, 6 stories, 0.021 USD for both runs), the cut assist measured offline with the recorded answers (actors acceptable without a tap 2 → 15 of 18) and the parts request again on the cut-out figures on white as the app sends them (plan figure-parts, 17 of 17 valid for both recommended models, 0.017 USD, the 200 px threshold stays).
tags: [evaluation, drawings, ai, openrouter, vision, ai-scan, m3]
generated: { by: test/eval/ai_scan_eval_test.dart, at: 2026-12-16T01:14:33Z }
---

# AI scan: vision models on the six real photos

> **Removed 2026-12-23:** the pictures and raw records of this page were made from the six real children's drawings
> and left the public repository (plan [replace-real-drawings](../plans/m5-single-replace-real-drawings.md)); links to
> them are plain text now, and the numbers below stay as the record. The committed tests use made-up drawings:
> [Made-up drawings](made-up-drawings.md).

Status: measured 2026-12-16 with plan [ai-scan-contract](../plans/m3-ai-scan-2-ai-scan-contract.md) (T4 harness, run with a credit-limited key of the owner); findings and recommendation: T5; the owner's decision and a confirmation run with English tags at the top of the findings. The cut assist measured offline on 2026-12-17 (plan [ai-cut-assist](../plans/m3-ai-scan-4-ai-cut-assist.md)) and the parts on the cut-out figures the same day (plan [figure-parts](../plans/m3-ai-scan-7-figure-parts.md)), first in the findings.

## Findings
Written 2026-12-16 from round 2 (the tables below this section; owner's decision of 2026-12-16: every model on the same
six photos and the same 18 parts crops, each at the reasoning effort picked by the sweep). Judgements of names,
tags and parts are marked *(judgement)*. Round 1 (2026-12-15, five models at their default effort) is summarised at
the end of this section; its raw answers are in the git history (commit `b81fc3a`).

### Drawn clouds (plan drawn-clouds, 2026-12-28)
Plan [drawn-clouds](../plans/m5-lights-stage-6-drawn-clouds.md), Decision 5: does the scan name a drawn cloud with
the kind word `cloud` often enough for the stage to find it (`SkyTags`, the open `kind` tag)? Counted with
`test/eval/drawn_clouds_inventory_test.dart` over kept answers, **0 USD**, no request: a drawing has a drawn cloud
when its expected answers name an item or actor "cloud"; an answer names it when a figure's kind words name a cloud;
a cloud is matched when such a figure's box lies on it (IoU ≥ 0.25).

| Set (answers) | Drawings with a drawn cloud | Answer names one | Drawn clouds | Answer cloud on it | Answer clouds on none |
|---|---|---|---|---|---|
| made-up set (committed, `meta/muse-ember-1.1` minimal) | 8 | 8 | 10 | 10 | 0 |
| sample pack (its stored scans) | 2 | 2 | 2 | 2 | 0 |
| real set, `meta/muse-ember-1.1` minimal (local records) | 1 | 1 | 1 | 1 | 0 |
| real set, `meta/muse-ember-1.1:free` minimal | 1 | 1 | 1 | 1 | 0 |
| real set, the other 16 kept models | 1 each | 8 of 16 | 1 each | 7 of 16 | 5 |

The app's scan model names 11 of 11 drawn clouds (100 %, at or above the plan's 80 %): the scan question stays as it is
and no paid re-measurement is needed. The real set has only one drawn cloud (a cloud drawn into a rainbow), so its
number says little; older models (`meta/muse-ember` before 1.1, the Gemini 3.1 models, Claude Haiku 5.5) often leave a
cloud out or call it scenery without the word.

### Asking again for one figure (plan ask-the-ai-again, 2026-12-21)
Plan [ask-the-ai-again](../plans/m4-one-tap-story-7-ask-the-ai-again.md) sends one cut-out figure (its sprite on white,
as the parts request) with its name and "what" as text and asks the scan's figure fields again (no box, no colours).
Run with `test/eval/assessment_eval_test.dart` (`meta/muse-ember-1.1`, reasoning `minimal`, German, through the app's
gateway and client with `data_collection: deny`) on the 13 actors of the six photos the app asks (cut out as the app
cuts them, at least 200 px on the long side; the other 5 of the 18 are smaller, so the app doesn't offer the action),
in three passes: **after the scan** (the recorded scan's name and "what" sent), **family's names** (the names of
`expected.json`, e.g. "tallest person", sent as the figure's name, with the scan's "what") and **family's names
only** (no "what"). Spent **0.0049 USD** by the harness's count (a first run of the first two passes 0.0037 USD; the
key's usage rose by 0.0073 USD for both; cap 0.05).

| Pass | Sends | Valid answers | Name sent | Name kept | Role actor | "What" repeated word for word | Extras | Time mean | Cost |
|---|---|---|---|---|---|---|---|---|---|
| after the scan | 13 | 13/13 | 9 | 9 of 9 | 13 of 13 | 13 of 13 | 0 | 1.5 s | 0.0017 USD |
| family's names | 13 | 13/13 | 13 | 13 of 13 | 13 of 13 | 13 of 13 | 0 | 1.3 s | 0.0016 USD |
| family's names only | 13 | 13/13 | 13 | 13 of 13 | 13 of 13 | – | 0 | 1.5 s | 0.0016 USD |

- **Valid and the name kept:** every answer valid, every name sent came back exactly (also English names in a German
  request), every actor stayed an actor; no unknown fields. The four unnamed actors stayed unnamed after the scan in
  this run (the first run named one "Mia" and one "kleinstes Mädchen in Rosa").
- **A sent "what" is only repeated:** with the scan's "what" as text the answer's "what" was the same, word for word,
  26 of 26 times, also where it is wrong (`animals-in-enclosures` #2, an owl, stays "braunes Tier mit Kapuze"). Without
  it the model looked again *(judgement)*: "Eule mit Kapuze" for that owl, "Prinzessin mit Krone" / "mit Stern" /
  "mit Brille und Krone" for the four princesses the scan called girls or "große Figur", shorter words elsewhere
  ("Katze", "Eule", "Mädchen"). **Consequence (in the plan's T3):** the app sends the "what" only when the family set it
  (then it wins anyway); the AI's earlier "what" stays home, so asking again gives a fresh look.

| Photo | # | Expected | Scan's name, "what" | After the scan | Family's name | Family's name only |
|---|---|---|---|---|---|---|
| family-on-meadow-sideways | 0 | tallest person | die große Schwester, Mädchen in rosa Kleid | die große Schwester, Mädchen in rosa Kleid | tallest person, Mädchen in rosa Kleid | tallest person, große Person mit Kleid |
| family-on-meadow-sideways | 1 | person in blue | –, Figur in blauem Oberteil | –, Figur in blauem Oberteil | person in blue, Figur in blauem Oberteil | person in blue, Person in Blau |
| family-on-meadow-sideways | 2 | middle person | –, Mädchen mit Pferdeschwanz | –, Mädchen mit Pferdeschwanz | middle person, Mädchen mit Pferdeschwanz | middle person, Person in der Mitte |
| family-on-meadow-sideways | 3 | second smallest | –, kleines Mädchen in Rosa | –, kleines Mädchen in Rosa | second smallest, kleines Mädchen in Rosa | second smallest, Mädchen mit Kleid |
| family-on-meadow-sideways | 4 | smallest | –, kleinstes Mädchen in Rosa | kleinstes Mädchen in Rosa, kleinstes Mädchen in Rosa | smallest, kleinstes Mädchen in Rosa | smallest, Mädchen mit Zopf |
| cat-by-tree-sideways | 0 | cat | die kleine Katze, kleine Katze mit Streifen | die kleine Katze, kleine Katze mit Streifen | cat, kleine Katze mit Streifen | cat, Katze |
| painted-owl-on-branch | 0 | owl | die Eule, Eule mit geschlossenen Augen | die Eule, Eule mit geschlossenen Augen | owl, Eule mit geschlossenen Augen | owl, Eule |
| pencil-princesses-sideways | 0 | princess left | das Mädchen mit Pferdeschwanz, Mädchen mit Pferdeschwanz | (same as sent) | princess left, Mädchen mit Pferdeschwanz | princess left, Prinzessin mit Krone |
| pencil-princesses-sideways | 1 | princess with star | das Mädchen mit Zopf, Mädchen mit Zopf und Stern | (same as sent) | princess with star, Mädchen mit Zopf und Stern | princess with star, Prinzessin mit Stern |
| pencil-princesses-sideways | 3 | large princess | die Prinzessin mit Tasche, Prinzessin mit Krone und Tasche | (same as sent) | large princess, Prinzessin mit Krone und Tasche | large princess, Prinzessin mit Krone |
| pencil-princesses-sideways | 4 | princess with glasses | die große Figur rechts, große Figur mit Herz-Hut | (same as sent) | princess with glasses, große Figur mit Herz-Hut | princess with glasses, Prinzessin mit Brille und Krone |
| animals-in-enclosures | 2 | owl | Brauni, braunes Tier mit Kapuze | (same as sent) | owl, braunes Tier mit Kapuze | owl, Eule mit Kapuze |
| girl-in-her-room | 0 | girl | das Mädchen, Mädchen mit langen Haaren | (same as sent) | girl, Mädchen mit langen Haaren | girl, Mädchen |

### Parts: the mouth (plan mouths, 2026-12-21)
Plan [mouths](../plans/m4-one-tap-story-6-mouths.md) adds the mouth to the parts answer (parts format 2: one box around
the drawn mouth, a beak or a snout's mouth, `[]` when none is drawn) and asks the one-tap chain for every actor's parts.
Run with `test/eval/mouths_eval_test.dart` (`meta/muse-ember-1.1`, reasoning `minimal`, German, through the app's
gateway and client with `data_collection: deny`): the 13 actors of the six photos the app asks (cut out as the app cuts
them, at least 200 px on the long side; `pencil-princesses-sideways` #2 has no cut), each **per figure** (the sprite on
white, as "Find parts of figures" sends it) and **per drawing** (the straightened picture as the scan sends it, with
the actors' boxes, names and "what" as text; the answers mapped into each figure's box on the device), two rounds
each, against a new truth file `test/fixtures/drawings/real/mouths.json` (made by looking at the cut-outs: 10 actors
with a drawn mouth, 1 without (the princess with the star turns her head away), 2 too faint to tell). Then the
one-tap chain's parts step per photo (the scan with the one-tap prompt, the cut assist with its boxes, the parts of
every actor the scan names, with the chosen request). Spent **0.022 USD** by the harness's count (the key's usage
rose by 0.019 USD; cap 0.10).

| Request | Sends | Valid answers | Mouths found (drawn) | Missed | Found where none | Box inside the figure | Parts per figure | Time mean | Cost |
|---|---|---|---|---|---|---|---|---|---|
| per figure | 26 | 26/26 | 20 of 20 | 0 | 0 | 24 of 24 | 6.2 | 2.2 s | 0.0086 USD |
| per drawing | 12 | 26/26 | 20 of 20 | 0 | 2 | 26 of 26 | 6.2 | 3.0 s per request | 0.0064 USD |

- **Choice: per drawing for the one-tap chain** (Decision 10's rule: mouths found and missed within one actor of per
  figure, parts per figure within about 20 %, no more invalid answers; all hold: 20 vs 20 found, 0 vs 0 missed, 6.2 vs
  6.2 parts, 0 vs 0 invalid). It needs one request per picture instead of one per actor (12 instead of 26), costs about
  a quarter less and makes the gate's bound exact; "Find parts of figures" keeps its per-figure request. The chain asks
  at most eight actors per request (`drawingPartsActors`), so an answer stays well under its token cap.
- **Where per drawing is weaker** *(judgement)*: both rounds put a mouth on the princess whose head is turned away
  (where a mouth would be; per figure left it out both times, as the instructions ask), and its boxes sit a little off
  the per-figure ones on the small faces (about a tenth of the figure's width on two princesses). Two figures of
  per figure's 24 mouths reached past the sprite and were clamped (kept as written in the extras), none per drawing.
  Within the rule; worth a look on the device (the owner's check of a one-tap story's actors talking).
- **The chain step:** 14 actors asked on the six photos (the scan names them actors), 14 valid answers, 13 mouths
  (one faint `family-on-meadow-sideways` figure without), 6.4 parts per figure, one request per photo (5 to 12 s,
  0.0008 to 0.0017 USD each, the scan included).

### Parts on the cut-out figures (plan figure-parts, 2026-12-17)
The owner's condition for plan 7: measure the parts request again on the figure as the app sends it. Run with
`KRITZEL_EVAL_PARTS=cutout` (`test/eval/ai_scan_eval_test.dart`): each expected actor cut out as the app cuts it (local
segmentation plus the cut assist on the default model's recorded scan, the figure holding the actor's seed and no
other's, best box IoU ≥ 0.5; else a cut in the expected box), its sprite laid on white and scaled to at most 768 px
exactly as `OpenRouterDrawingAnalyzer` prepares a `PartsInput`, with the recorded scan's name and "what"; German; the
two recommended paid models at their chosen efforts. 17 of 18 actors were cut (14 as the app cut them, IoU 0.50–0.96;
3 in the expected box; pencil-princesses #0, the half-hidden princess, gave no cut and was not sent). **Spent: 0.0170
USD** for 34 requests (budget 0.50 USD). Raw answers: `ai-scan/parts-cutout/<model>/<photo>-parts.json` (with each
figure's long side and how it was cut).

| Model | Valid | Parts per figure | Without box / attach outside / broken links | Time mean (max) | Cost |
|---|---|---|---|---|---|
| `meta/muse-ember-1.1` at `minimal` | 17/17 | 5.6 | 0 / 0 / 0 | 2.5 s (4.0 s) | 0.0054 USD |
| `anthropic/claude-haiku-5.5` at `medium` | 17/17 | 3.8 | 0 / 0 / 0 | 6.2 s (11.2 s) | 0.0116 USD |

| Model | under 200 px (5 figures): valid, parts per figure | 200 px and more (12): valid, parts per figure |
|---|---|---|
| `meta/muse-ember-1.1` at `minimal` | 5/5, 5.0 | 12/12, 5.8 |
| `anthropic/claude-haiku-5.5` at `medium` | 5/5, 2.2 | 12/12, 4.5 |

- **Same as on the crops** *(judgement)*: per figure about as many parts as from the sheet crops (Muse Ember 5.6 vs
  5.7–6.3, Haiku 3.8 vs 3.7–4.0) and the same kinds: head, arms, legs, ponytails and plaits on the head, crowns and
  hats worn, a bag or a thing held by an arm, shoes worn on a leg; boxes as rough as before, good for heads, crowns,
  wings and held things, rough for limbs inside clothing. The white background did not add or lose parts; Haiku again
  links a few parts with no `link` (the cat's ears, the owl's claws), kept as they come.
- **The 200 px threshold stays.** Under 200 px (the five animals of the enclosure photo and a small princess cut in
  her box) the answers are valid but Haiku finds half as many parts (2.2) and Muse Ember keeps finding five, partly
  invented (four limbs and a feather crest on a 109 px bird; crowded, overlapping boxes on the 152 px princess) *(judgement)*.
  The smallest figure the app would send (204 px, the hooded child) got sensible parts from both.
- **Time and cost per figure:** Muse Ember about 0.0003 USD and 2.5 s, Haiku about 0.0007 USD and 6 s; "Find parts
  of 5 figures" costs well under a cent.

Overlays (local, not committed), under `/Users/patric.sherif/private/development/kritzel-theater-next/build/eval/parts-cutout/ai-scan-parts/`:
`meta-muse-ember-1.1-minimal/family-on-meadow-sideways-1.png` (typical: head, arms, legs on a 466 px figure),
`meta-muse-ember-1.1-minimal/animals-in-enclosures-3.png` (under the threshold: parts on a 109 px bird),
`anthropic-claude-haiku-5.5-medium/pencil-princesses-sideways-3.png` (bag held by the left arm, crown).

### Cut assist (plan ai-cut-assist, 2026-12-17)
The AI's boxes help the local cut (plan [ai-cut-assist](../plans/m3-ai-scan-4-ai-cut-assist.md), ADR-0017): pieces
of one figure lying inside a finding's box are joined (owner, 2026-12-17), a local figure holding findings is split at
their centres inside their boxes, the other figures take the findings they match, and a finding no figure shows is cut
inside its box with GrabCut, kept to the ink. The masks stay local. Measured offline by
`test/features/drawings/ai_cut_assist_eval_test.dart` (runs in `flutter test`, no network; each answer set without
and with the join) on the six real photos with the recorded answers: the confirmed default `meta/muse-ember-1.1`
@minimal (confirmation run of 2026-12-16, scan format 2, `ai-scan/meta-muse-ember-1.1-minimal/`; asserted), the free
variant of the same model (round 2) and `anthropic/claude-haiku-5.5` @medium (confirmation run,
`ai-scan/anthropic-claude-haiku-5.5-medium/`). *Ideal* and *acceptable* as in `test/fixtures/drawings/real/README.md`:
a proposed figure with box IoU ≥ 0.7 or ≥ 0.6 against the expected box that holds no other actor's (or item's) seed,
**without any tap** (the README's *acceptable* counts after seed taps; here the proposals alone).

| Proposals | Actors ideal (≥ 0.7) | Actors acceptable (≥ 0.6) | Items ideal | Items acceptable | Figures proposed | Found by the AI |
| --- | --- | --- | --- | --- | --- | --- |
| Local presort alone | 2/18 | 2/18 | 7/36 | 8/36 | 32 | 0 |
| Cut assist without the join, `meta/muse-ember-1.1` @minimal (default) | 10/18 | 13/18 | 18/36 | 20/36 | 67 | 28 |
| **Cut assist with the join**, `meta/muse-ember-1.1` @minimal (default) | **12/18** | **15/18** | **18/36** | **20/36** | 66 | 30 |
| Cut assist without the join, `meta/muse-ember-1.1:free` @minimal (round 2) | 10/18 | 11/18 | 16/36 | 19/36 | 66 | 28 |
| Cut assist with the join, `meta/muse-ember-1.1:free` @minimal (round 2) | 12/18 | 13/18 | 16/36 | 19/36 | 65 | 30 |
| Cut assist without the join, `anthropic/claude-haiku-5.5` @medium | 9/18 | 12/18 | 15/36 | 16/36 | 57 | 21 |
| Cut assist with the join, `anthropic/claude-haiku-5.5` @medium | 11/18 | 14/18 | 15/36 | 16/36 | 55 | 22 |

Per photo, presort alone → cut assist without the join → with the join (counts out of 5, 1, 1, 5, 5, 1 actors and
the photos' items):

| Photo | Model | Actors acceptable | Actors ideal | Items acceptable | Items ideal |
| --- | --- | --- | --- | --- | --- |
| family-on-meadow-sideways | default | 1 → 5 → 5 | 1 → 3 → 3 | 1 → 2 → 2 | 1 → 1 → 1 |
| | free | 1 → 4 → 4 | 1 → 4 → 4 | 1 → 1 → 1 | 1 → 1 → 1 |
| | Haiku | 1 → 5 → 5 | 1 → 4 → 4 | 1 → 2 → 2 | 1 → 2 → 2 |
| cat-by-tree-sideways | default | 0 → 1 → 1 | 0 → 1 → 1 | 0 → 0 → 0 | 0 → 0 → 0 |
| | free | 0 → 1 → 1 | 0 → 1 → 1 | 0 → 0 → 0 | 0 → 0 → 0 |
| | Haiku | 0 → 1 → 1 | 0 → 1 → 1 | 0 → 0 → 0 | 0 → 0 → 0 |
| painted-owl-on-branch | default | 1 → 1 → 1 | 1 → 1 → 1 | 0 → 5 → 5 | 0 → 5 → 5 |
| | free | 1 → 1 → 1 | 1 → 1 → 1 | 0 → 5 → 5 | 0 → 5 → 5 |
| | Haiku | 1 → 1 → 1 | 1 → 1 → 1 | 0 → 3 → 3 | 0 → 3 → 3 |
| pencil-princesses-sideways | default | 0 → 0 → **2** | 0 → 0 → **2** | 1 → 3 → 3 | 0 → 2 → 2 |
| | free | 0 → 0 → **2** | 0 → 0 → **2** | 1 → 3 → 3 | 0 → 2 → 2 |
| | Haiku | 0 → 2 → **4** | 0 → 1 → **3** | 1 → 3 → 3 | 0 → 2 → 2 |
| animals-in-enclosures | default | 0 → 5 → 5 | 0 → 4 → 4 | 0 → 3 → 3 | 0 → 3 → 3 |
| | free | 0 → 4 → 4 | 0 → 3 → 3 | 0 → 3 → 3 | 0 → 2 → 2 |
| | Haiku | 0 → 2 → 2 | 0 → 1 → 1 | 0 → 1 → 1 | 0 → 1 → 1 |
| girl-in-her-room | default | 0 → 1 → 1 | 0 → 1 → 1 | 6 → 7 → 7 | 6 → 7 → 7 |
| | free | 0 → 1 → 1 | 0 → 1 → 1 | 6 → 7 → 7 | 6 → 6 → 6 |
| | Haiku | 0 → 1 → 1 | 0 → 1 → 1 | 6 → 7 → 7 | 6 → 7 → 7 |

- **The assist helps a lot and loses nothing:** with the default model's answers 15 of 18 actors are acceptable
  without a tap (2 before; the seed taps reached 3 with one tap per actor and 7 with extra background taps), 12
  ideal; items 20 of 36 (8 before). No actor acceptable before falls below (the owl goes from 0.88 to 0.76: split
  from the leaves the AI found on it). The animals come out of their fences, the cat off its ground, the girl off the
  furniture, the family's people off the rainbow and the hill line, the two large princesses are whole again.
- **The join (owner, 2026-12-17)** changes only the pencil princesses, for every model, and makes no photo worse
  (asserted for the default): the local search cut the two large ones into a head-and-body piece and a skirt-and-legs
  piece each; joined inside the AI's box they reach 0.85 and 0.96. Joined without clipping to the box, the large
  princess took the child standing in front of her skirt (14 of 18); clipped, the part outside stays a figure of its
  own (15 of 18).
- **What stays:** three actors with the default's answers, all on the princess photo. The two left girls are one
  local figure that the split divides badly (the left girl's head goes with her neighbour: 0.34 and 0.02; Haiku's
  boxes divide them well); the faint child is found only as its legs (0.30). Seeding the split in the upper third of
  each box instead of its centre fixes the girls (3 of 5) but costs the family a person and two items, so it was
  dropped. Follow-up in `TASKS.md`.
- **Cost to the family:** twice the proposals (66 instead of 32): a merge leaves its rest (fence, ground, scribble) as
  a figure of its own, so no pixel is lost, and the family deletes what it doesn't want. Time on the host: 0.1–1.2 s
  per photo for the assist (GrabCut on a large box is the slow part).
- **Tuning (recorded in the plan's execution notes):** the plan's watershed on the whole merged figure pulled fences
  into the animals (3 of 18); kept inside the findings' grown boxes, with the rest as its own figure: 10 of 18; a
  figure counting as a merge from one finding covering less than 70 % of its box (planned: two): 13 of 18. Box growth
  0.04 (0: 12, 0.08: 10). Tried and dropped: GrabCut in the box for merged findings (11), the better of both by
  agreement with the AI's box (12, 3× slower). The join's thresholds are not sensitive: inside share 0.6–0.9, IoU
  0.4–0.65 and gain 0.05–0.1 give the same result (kept: 0.8, 0.5, 0.1); gain 0.2 loses a princess (14); a second
  join pass for the clipped rests changes nothing.
- The free variant of the same model and Haiku land close (13 and 14 of 18): the assist doesn't depend on one model.

#### Better split seeds (plan scan-follow-ups, 2026-12-17)
The split of a local figure holding several findings was seeded at the findings' box centres. Measured by the same
evaluation (now asserting at least 17 of 18 acceptable actors and 20 of 36 acceptable items for the default), with the
join, acceptable actors and items per answer set (default · free · Haiku):

| Seeds | Actors acceptable | Actors ideal | Items acceptable | Items ideal | Losses against the centres (acceptable) |
| --- | --- | --- | --- | --- | --- |
| Box centres (before) | 15 · 13 · 14 | 12 · 12 · 11 | 20 · 19 · 16 | 18 · 16 · 15 | – |
| Upper third of each box (tried in ai-cut-assist) | 13 · 15 · 13 | 12 · 12 · 12 | 17 · 18 · 16 | 14 · 16 · 14 | family 3 people, princess and animal items, a Haiku princess |
| A vertical band of seeds (20–80 % of the box height) | 16 · 16 · 13 | 14 · 15 · 12 | 20 · 17 · 15 | 16 · 13 · 13 | the bunny, an owl item, princess items, a Haiku princess |
| Each finding's own area (its box's figure pixels no other box covers) | 16 · 16 · 14 | 14 · 14 · 13 | 19 · 17 · 15 | 18 · 16 · 14 | the bunny, owl items (all three) |
| Own area, only the central half of each box | 15 · 16 · 13 | 11 · 14 · 11 | 17 · 19 · 15 | 16 · 16 · 13 | the bunny, family and owl items, a Haiku princess |
| Own area or centres, whichever agrees better with the AI's boxes | 16 · 16 · 14 | 14 · 14 · 13 | 20 · 18 · 15 | 19 · 17 · 14 | the bunny, owl items |
| Own area + the sliver rule at 0.2 (below) | 17 · 16 · 14 | 15 · 14 · 13 | 19 · 17 · 16 | 18 · 16 · 15 | owl items (the bottom-left heart 0.77 → 0.19) |
| **Kept: own area for a merge of two or more figure findings (else the centres), an inner box keeps its pixels, the sliver rule at 0.4** | **17 · 16 · 14** | **14 · 14 · 12** | **20 · 19 · 17** | **19 · 17 · 16** | **none** |

Per photo with the kept seeds, the changes against the centres: the pencil princesses 2 → 4 acceptable actors for the
default and the free variant (the two left girls 0.34 and 0.02 → 0.89 and 0.95; Haiku's ideal 3 → 4), the family 4 →
5 for the free variant, Haiku's animals one more item; the default's family one more ideal item and the free variant's
animals one ideal actor less (both still acceptable). The bunny (0.73) needed the sliver rule: the own area left it
only a sliver of the merged figure, the rest of the bunny lies in another local figure, and cut in its box it is whole
again. The sliver rule's threshold is flat from 0.2 to 0.6 (0.1 loses the bunny; 0.4–0.6 one more item with Haiku's
answers): kept 0.4. A merge with one figure finding keeps the centres, because own areas cost the owl's bottom-left
heart (its box lies inside the branch's and partly in the owl's). **What stays:** the faint child on the princess photo
(0.30, found only as its legs), the one actor of 18 still not acceptable with the default's answers.

### Owner's decision and the confirmation run (2026-12-16)
The owner chose, after this report: default `meta/muse-ember-1.1:free` at `minimal`, then `meta/muse-ember` (paid)
at `minimal`, then `anthropic/claude-haiku-5.5` at `medium`. After the free variant was withdrawn the same day (below)
he followed the recommendation of this section: **default `meta/muse-ember-1.1` (paid) at `minimal`**; in the model
picker in this order: `meta/muse-ember-1.1:free` at `minimal` (shown only while OpenRouter offers it),
`meta/muse-ember-1.1`, `anthropic/claude-haiku-5.5` at `medium` (`assets/ai_access/models.json`). This replaces the
recommendation below (Haiku as default). Then he decided that
tags are stored in English (fixed word lists for form, style, mood, character, pose and technique; kind, theme and
setting open), scan format 2. A confirmation run of the scan with the new instructions and schema (all six photos,
no parts, language `de`; raw answers kept locally, not committed) gave:

| Model | Actors @0.5 / @0.3 | Items @0.5 / @0.3 | Mean IoU | Roles | Time mean | Cost per drawing | Round 2 (same model) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `meta/muse-ember-1.1` (paid) @minimal | 18/18 / 18/18 | 23/36 / 25/36 | 0.78 | 43/43 | 5.5 s | $0.0008 | free variant: 18/18, 25/36, 0.79, 45/45 |
| `meta/muse-ember` @minimal | 18/18 / 18/18 | 22/36 / 25/36 | 0.76 | 42/43 | 4.1 s | $0.0009 | 18/18, 24/36, 0.75, 44/44 |
| `anthropic/claude-haiku-5.5` @medium | 16/18 / 17/18 | 21/36 / 21/36 | 0.81 | 38/38 | 11.4 s | $0.0016 | 18/18, 21/36, 0.78, 40/41 |

- **The free variant is gone.** `meta/muse-ember-1.1:free` had no endpoint on the day of this run (its model page
  lists none, it is no longer in the model list), and a request answers 404 "This model is unavailable for free. The
  paid version is available now - use this slug instead: meta/muse-ember-1.1". So the confirmation ran the same model
  through its paid slug, `meta/muse-ember-1.1` ($0.07 / $0.35 per M tokens, the cheapest of the three: about 0.08
  cent per drawing, served by Meta and Google with `data_collection: deny`); its results match the free variant's in
  round 2. No other free vision model qualifies (round 1: no structured outputs or no endpoint with
  `data_collection: deny`). So the default became the paid slug (owner, 2026-12-16); a parent who chose the free one gets
  "model not supported" (the app maps any 404 to that, so the parent is sent to choose another model).
- **Tags:** in all 124 figures and 18 drawings every word of a fixed list was a list word (the schema's enum held
  with all three) and every open word (kind, theme, setting) was English: none German, none capitalised. Character
  and pose are left empty for scenery and things (as asked).
- **Nothing else got worse** *(judgement)*: the two Muse Embers match round 2; texts (names, what, titles,
  summaries) stay German. Haiku at `medium` missed one actor this time (the two birds in the enclosures as one
  figure) and on the cat photo listed only the cat (the hearts only in the summary), within its run-to-run spread.
- Cost: $0.020 (key usage 2.83 → 2.85 USD).

### Recommendation (before the owner's decision)
- **`vision` default: `anthropic/claude-haiku-5.5` at its default effort `medium`**. At this effort it found every actor in both of its full runs (round 1 and round 2's
  repeat) and kept every text in German, is cheap ($0.0017 per drawing, $0.0007 per
  figure's parts) and answers in about 11 s. At `low` it is faster (6.5 s) but leaves most actors unnamed
  (16 of 40 names empty, e.g. four of the five family members), so `medium`.
- **Runner-up: `meta/muse-ember` (paid) at `minimal`**: 18/18 in both runs, the most items (24–25 of 36), every
  role right and every figure named, 5 s and $0.0010 per drawing. Against it *(judgement)*: on the owl photo it wrote
  all tags in English in both runs, and it is the older Muse Ember (the free one is 1.1).
- **Free option: `meta/muse-ember-1.1:free` at `minimal`: good enough to recommend** (assessment below). It is as
  good as the best paid models here: 18/18 actors in both runs, 24–25 items, all 45 roles right, every figure named,
  about 6 s, no failure in 48 requests at `minimal`.
- **Parts (plan 7): go**, with the same conditions as before (see "Parts").
- **Not recommended:** the large models (Sonnet 5.5, GPT-6 Sol, Gemini 3.1 Pro) are no better than the best cheap
  ones (18/18, 20–23 items) at 10–25× the cost; GPT-6 Luna (cheapest, 18/18, but it took the owl for a bear in both
  runs and leaves names empty: none for the five family members); Gemini 3.1 Flash Lite (18/18 at `low` now, but the
  fewest items, 11–13 of 36); Gemini 3.8 Flash (good at its default, $0.011 per drawing; at `low` English tags and
  16/18); Qwen 3.8 Flash (40–120 s, 5 of 18 parts requests failed); Qwen3 VL 235B (good boxes, 51 s); GLM 5.3
  Flash (16/18, cheap, a candidate to watch); Gemma 4 31B, Mistral Small and DeepSeek V4 Flash vision (weak boxes:
  13, 2 and 7 of 18; DeepSeek's provider also rate-limited 6 of its 18 parts requests).
- **Plan's stop condition** (no model reaching an actor recall of 0.5 at IoU ≥ 0.3): not hit.

### Round 2: all models on the same inputs
Each model once on the six photos (scan) and the 18 expected actors (parts), language German, at the effort the sweep
picked. "Repeat" are the same inputs again for the five candidates and Haiku at `low` (local run, about $0.11), to
see how stable a result is.

| Model @ effort | Actors @0.5 (repeat) | Items @0.5 (repeat) | Mean IoU | Roles | Names empty | English tags | Time per scan | Cost per drawing | Parts valid · per figure |
|---|---|---|---|---|---|---|---|---|---|
| `meta/muse-ember-1.1:free` @minimal | 18/18 (18/18) | 25/36 (24/36) | 0.79 | 45/45 | 0 of 45 | 0 (12 of 46) | 5.5 s | free | 18/18 · 6.3 |
| `meta/muse-ember` @minimal | 18/18 (18/18) | 24/36 (25/36) | 0.75 | 44/44 | 0 of 45 | 5 of 45 (6) | 5.0 s | $0.0010 | 18/18 · 5.7 |
| `anthropic/claude-haiku-5.5` (default `medium`, repeat only) | (18/18) | (21/36) | 0.78 | 40/41 | 12 of 42 | 0 | 11.3 s | $0.0017 | 18/18 · 4.0 |
| `anthropic/claude-haiku-5.5` @low | 16/18 (18/18) | 19/36 (20/36) | 0.79 | 36/36 | 20 of 38 | 2 of 38 | 7.5 s | $0.0012 | 18/18 · 3.7 |
| `openai/gpt-6-luna` @low | 18/18 (18/18) | 23/36 (22/36) | 0.78 | 42/43 | 11 of 45 | 0 | 7.5 s | $0.0007 | 18/18 · 4.9 |
| `google/gemini-3.8-flash` (default `medium`) | 18/18 | 21/36 | 0.82 | 39/40 | 0 of 40 | 0 | 15.0 s | $0.0109 | 18/18 · 5.3 |
| `google/gemini-3.8-flash` @low | 16/18 | 20/36 | 0.79 | 38/39 | 0 of 44 | 10 of 44 | 11.3 s | $0.0084 | 18/18 · 5.0 |
| `google/gemini-3.1-flash-lite` @low | 18/18 (18/18) | 13/36 (11/36) | 0.77 | 31/31 | 0 of 31 | 0 | 5.6 s | $0.0037 | 18/18 · 4.3 |
| `z-ai/glm-5.3-flash` @low | 16/18 | 23/36 | 0.72 | 42/44 | 5 of 48 | 0 | 7.5 s | $0.0007 | 18/18 · 5.9 |
| `qwen/qwen3-vl-235b-a22b-instruct` | 17/18 | 20/36 | 0.75 | 37/39 | 0 of 41 | 9 of 41 | 51.4 s | $0.0028 | 17/18 · 5.9 |
| `qwen/qwen3.8-flash` @low | 17/18 | 14/36 | 0.80 | 34/34 | 0 of 36 | 0 | 74.3 s | $0.0026 | 13/18 · 5.9 |
| `google/gemma-4-31b-it` | 13/18 | 14/36 | 0.68 | 34/34 | 0 of 40 | 0 | 7.9 s | $0.0006 | 18/18 · 4.8 |
| `deepseek/deepseek-v4-flash-vision-exp` @none | 7/18 | 5/36 | 0.52 | 22/23 | 0 of 46 | 11 of 46 | 16.0 s | $0.0010 | 12/18 · 4.8 |
| `mistralai/mistral-small-2603` | 2/18 | 2/36 | 0.44 | 13/16 | 0 of 50 | 0 | 8.2 s | $0.0011 | 18/18 · 4.8 |
| `anthropic/claude-sonnet-5.5` @low | 18/18 | 20/36 | 0.79 | 40/41 | 25 of 41 | 0 | 8.9 s | $0.0239 | 18/18 · 5.4 |
| `openai/gpt-6-sol` @none | 18/18 | 21/36 | 0.80 | 42/42 | 5 of 44 | 0 | 7.8 s | $0.0120 | 18/18 · 5.8 |
| `google/gemini-3.1-pro-preview` @low | 18/18 | 23/36 | 0.73 | 44/46 | 0 of 46 | 0 | 16.9 s | $0.0293 | 18/18 · 5.1 |

"Names empty": figures without a name (allowed for things; the models differ in whether they name actors). "English
tags": figures with English tag words although German was asked, round 2 (repeat in brackets where run). Not
qualified (no request answered, no cost): `google/gemma-4-31b-it:free` and `google/gemma-4-26b-a4b-it:free` (no
endpoint with structured outputs), `nvidia/nemotron-3.5-super-vl:free` (no endpoint under `data_collection: deny`).

### Reasoning effort
The app can now set OpenRouter's `reasoning.effort` per slot and model in `assets/ai_access/models.json` (owner,
2026-12-16). The live model list names each model's efforts and default (`reasoning.supported_efforts`,
`default_effort`): Muse Ember's default is `max`, which explains round 1's 32 s and its cut-off answers. Sweep: every
variant on two photos (cat, owl: 2 scans, 2 parts), $0.46 in all.

| Variant | Scans valid | Actors @0.5 | Items @0.5 | Mean IoU | Unmatched | Roles | Time per scan | Output tokens (reasoning) | Finish | Cost per photo | Parts valid · per figure |
|---|---|---|---|---|---|---|---|---|---|---|---|
| `anthropic/claude-haiku-5.5` | 2/2 | 2/2 | 5/9 | 0.85 | 2/9 | 7/7 | 8.0 s | 1523 (480) | stop 2 | $0.0012 | 2/2 · 5.5 |
| `anthropic/claude-haiku-5.5@none` | 2/2 | 2/2 | 6/9 | 0.73 | 0/9 | 9/9 | 8.3 s | 1025 (0) | stop 2 | $0.0010 | 2/2 · 4.5 |
| `anthropic/claude-haiku-5.5@low` | 2/2 | 2/2 | 6/9 | 0.80 | 1/9 | 8/8 | 5.0 s | 987 (0) | stop 2 | $0.0010 | 2/2 · 4.5 |
| `google/gemini-3.8-flash` | 2/2 | 2/2 | 8/9 | 0.82 | 0/10 | 9/10 | 20.5 s | 2968 (1835) | stop 2 | $0.0136 | 2/2 · 4.5 |
| `google/gemini-3.8-flash@low` | 2/2 | 2/2 | 5/9 | 0.73 | 0/9 | 9/9 | 8.6 s | 1024 (0) | stop 2 | $0.0063 | 2/2 · 4.0 |
| `google/gemini-3.1-flash-lite` | 2/2 | 1/2 | 0/9 | 0.89 | 4/5 | 1/1 | 2.9 s | 589 (0) | stop 2 | $0.0017 | 2/2 · 2.0 |
| `google/gemini-3.1-flash-lite@low` | 2/2 | 2/2 | 4/9 | 0.80 | 0/6 | 6/6 | 3.8 s | 929 (103) | stop 2 | $0.0022 | 2/2 · 3.0 |
| `meta/muse-ember-1.1:free@minimal` | 2/2 | 2/2 | 6/9 | 0.75 | 0/10 | 10/10 | 4.7 s | 839 (160) | stop 2 | $0.0000 | 2/2 · 5.5 |
| `meta/muse-ember-1.1:free@low` | 2/2 | 2/2 | 6/9 | 0.72 | 0/10 | 10/10 | 8.2 s | 1522 (570) | stop 2 | $0.0000 | 2/2 · 7.0 |
| `meta/muse-ember-1.1:free@medium` | 2/2 | 2/2 | 6/9 | 0.73 | 0/10 | 10/10 | 10.1 s | 2107 (1229) | stop 2 | $0.0000 | 2/2 · 6.0 |
| `qwen/qwen3.8-flash` | 2/2 | 1/2 | 7/9 | 0.79 | 2/10 | 8/8 | 59.6 s | 5350 (4037) | stop 2 | $0.0029 | 2/2 · 5.5 |
| `qwen/qwen3.8-flash@low` | 2/2 | 2/2 | 4/9 | 0.72 | 0/9 | 9/9 | 40.2 s | 3557 (2470) | stop 2 | $0.0017 | 1/2 · 7.0 |
| `openai/gpt-6-luna` | 2/2 | 2/2 | 4/9 | 0.82 | 4/10 | 5/6 | 9.5 s | 1366 (561) | stop 2 | $0.0010 | 2/2 · 6.5 |
| `openai/gpt-6-luna@none` | 2/2 | 2/2 | 5/9 | 0.71 | 3/11 | 6/8 | 4.6 s | 675 (0) | stop 2 | $0.0006 | 2/2 · 4.5 |
| `openai/gpt-6-luna@low` | 2/2 | 2/2 | 5/9 | 0.71 | 1/10 | 8/9 | 5.6 s | 856 (201) | stop 2 | $0.0007 | 2/2 · 6.5 |
| `google/gemma-4-31b-it` | 2/2 | 2/2 | 1/9 | 0.52 | 1/9 | 8/8 | 4.4 s | 904 (0) | stop 2 | $0.0005 | 2/2 · 4.5 |
| `z-ai/glm-5.3-flash` | 2/2 | 2/2 | 4/9 | 0.76 | 0/6 | 6/6 | 20.8 s | 4040 (3240) | stop 2 | $0.0020 | 1/2 · 6.0 |
| `z-ai/glm-5.3-flash@low` | 2/2 | 2/2 | 5/9 | 0.72 | 0/7 | 7/7 | 6.0 s | 987 (130) | stop 2 | $0.0005 | 2/2 · 4.5 |
| `mistralai/mistral-small-2603` | 2/2 | 1/2 | 1/9 | 0.62 | 8/10 | 2/2 | 5.3 s | 886 (0) | stop 2 | $0.0009 | 2/2 · 4.0 |
| `deepseek/deepseek-v4-flash-vision-exp` | 1/2 | 0/2 | 0/9 | 0.46 | 3/4 | 1/1 | 88.4 s | 6729 (5875) | stop 1 | $0.0024 | – · – |
| `deepseek/deepseek-v4-flash-vision-exp@none` | 2/2 | 1/2 | 3/9 | 0.56 | 6/11 | 5/5 | 9.3 s | 1043 (0) | stop 2 | $0.0010 | 0/2 · 0.0 |
| `deepseek/deepseek-v4-flash-vision-exp@low` | 1/2 | 1/2 | 0/9 | 0.64 | 3/4 | 1/1 | 76.0 s | 3242 (2406) | stop 1 | $0.0011 | – · – |
| `qwen/qwen3-vl-235b-a22b-instruct` | 2/2 | 2/2 | 4/9 | 0.86 | 0/6 | 6/6 | 17.0 s | 815 (0) | stop 2 | $0.0021 | 2/2 · 5.0 |
| `anthropic/claude-sonnet-5.5@low` | 2/2 | 2/2 | 5/9 | 0.73 | 0/10 | 10/10 | 8.3 s | 1195 (0) | stop 2 | $0.0214 | 2/2 · 4.5 |
| `anthropic/claude-sonnet-5.5@medium` | 2/2 | 2/2 | 5/9 | 0.77 | 1/10 | 9/9 | 8.7 s | 1152 (0) | stop 2 | $0.0210 | 2/2 · 4.5 |
| `openai/gpt-6-sol@none` | 2/2 | 2/2 | 4/9 | 0.70 | 0/9 | 9/9 | 5.6 s | 582 (0) | stop 2 | $0.0119 | 2/2 · 5.5 |
| `openai/gpt-6-sol@low` | 2/2 | 2/2 | 4/9 | 0.69 | 0/9 | 9/9 | 6.7 s | 643 (72) | stop 2 | $0.0125 | 2/2 · 6.0 |
| `google/gemini-3.1-pro-preview@low` | 2/2 | 2/2 | 5/9 | 0.69 | 0/10 | 10/10 | 13.0 s | 1364 (0) | stop 2 | $0.0231 | 2/2 · 4.5 |
| `google/gemini-3.1-pro-preview@medium` | 2/2 | 2/2 | 5/9 | 0.68 | 0/10 | 9/10 | 13.4 s | 1356 (0) | stop 2 | $0.0230 | 2/2 · 5.0 |

Picks *(judgement: quality first, then time, then cost; two photos are a small sample)*: Haiku `low` for the round
(same recall, 5 s instead of 8 s; the round then showed its empty names, so the recommendation is its default
`medium`); Gemini 3.8 Flash `low` (9 s instead of 21 s, half the cost, fewer items: its default also ran in the round);
Flash Lite `low` (found the owl only at `low`); Muse Ember `minimal` (4.7 s instead of 32 s at its default `max`, same
results; `low` and `medium` add time, not quality); Qwen 3.8 Flash `low` (OpenRouter maps it to a reasoning budget;
still 40 s); GPT-6 Luna `low` (`none` loses roles); GLM 5.3 Flash `low` (6 s instead of 21 s; its default hit the token
cap); DeepSeek V4 Flash vision `none` (`low` and its default time out at 120 s); Sonnet 5.5 `low`, GPT-6 Sol `none`,
Gemini 3.1 Pro `low` (higher efforts the same quality and cost here). Sonnet 5.5 and Gemini 3.1 Pro reported no
reasoning tokens at `low` or `medium` on these requests, Haiku none at `low` (480 at its default).

Proposed bundled setting with the recommendation (set once the owner confirms):
`"reasoning": {"vision": {"anthropic/claude-haiku-5.5": "medium", "meta/muse-ember": "minimal",
"meta/muse-ember-1.1:free": "minimal"}}`.

### The free model: `meta/muse-ember-1.1:free`
- **Quality:** on par with the best paid models in this evaluation (table above): every actor in both runs, the most
  items, every role right, a German name for every figure ("Hoppel", "Königin Mira", "die Kleinste"). Weak spots
  *(judgement)*: like most models it read the owl's hearts as leaves, and in the repeat it wrote the tags of three
  photos partly in English (12 of 46 figures).
- **Time:** about 6 s per drawing and 4–5 s per figure's parts at `minimal`; at its default `max` 32 s and up to
  12,000 tokens of reasoning (round 1). **The effort setting is what makes it usable.**
- **Reliability:** at `minimal` no failure in 48 requests (two full runs, 24 each); at `max` (round 1) three
  answers cut off at the token cap. One provider (Meta) serves it under `data_collection: deny`.
- **OpenRouter's free-tier limits** (its limits page, 2026-12-16): 20 requests per minute; per day 50 for an
  account that has bought less than 10 USD of credits, 1,000 with 10 USD or more (the owner's account has 1,000;
  this evaluation used 60 today). A drawing costs one scan request plus one parts request per figure, so a new
  account manages about 8 drawings with parts (or 50 scans without) a day. Over a limit OpenRouter answers 429
  "Rate limit exceeded"; the app shows `AiRateLimited` as "Too many requests. Try again in a moment.", which is wrong
  for the daily limit (it resets at 00:00 UTC). With a negative balance even free models answer 402.
- **Verdict:** good enough to recommend as the free option, on condition that the app (follow-up work, not this
  plan) offers it as a "free" choice in the AI settings with its effort set, explains the daily limit when a 429 comes
  back for a `:free` model (with the reset time from `X-RateLimit-Reset`, and the way out: a paid model or 10 USD of
  credits), and treats a lost data-policy endpoint (404 "No endpoints found matching your data policy") as "the free
  model is not available right now" rather than a broken model. The parent still needs an OpenRouter account and a key.

### Tags
The categories stay as fixed by the spike (figure: kind, form, mood, character, pose; drawing: theme, setting, style,
mood, technique): the new models fill them the same way. What varies is the language: Gemini 3.8 Flash at `low`, Qwen3
VL, DeepSeek, both Muse Embers (on some photos) and Haiku at `low` (twice) wrote some or all tags in English although
German was asked; the instructions already ask for every tag word in German. Since the owner's decision of 2026-12-16
tags are English by design (see "Owner's decision and the confirmation run").

### Parts (for plan 7)
Unchanged recommendation: **go**, with conditions: parts are suggestions the family confirms or redraws; figures
below about 200 px on their long side get no parts request; plan 7 measures again on the cut-out on white. Every
paid candidate and the free Muse Ember gave valid parts for all 18 actors (Haiku 3.7–4.0 parts per figure, Muse
Ember 5.7–6.3, with shoes, ponytails and held things). The boxes are as rough as in round 1 *(judgement)*: good for
heads, crowns, wings, tails and held things, rough for limbs inside clothing, invented on the tiny birds (a crown from
Muse Ember, four limbs from GPT-6 Luna; Haiku gave none or one).

Overlays (local, not committed), under `/Users/patric.sherif/private/development/kritzel-theater-next/build/eval/`:
- `ai-scan-parts/meta-muse-ember-1.1-free-minimal/pencil-princesses-sideways-3.png` (typical, good: crown, head,
  arms, bag held, legs);
- `ai-scan-parts/meta-muse-ember-1.1-free-minimal/family-on-meadow-sideways-2.png` (typical, rough: crowded
  boxes on a small figure);
- `ai-scan-parts/openai-gpt-6-luna-low/painted-owl-on-branch-0.png` (good wings and feet; the "head" box is the
  whole body);
- `ai-scan-parts/openai-gpt-6-luna-low/cat-by-tree-sideways-0.png` (good legs, ears and tail);
- `ai-scan-parts/meta-muse-ember-1.1-free-minimal/animals-in-enclosures-4.png` (bad: a crown on a tiny bird);
- `ai-scan-boxes/openai-gpt-6-luna-low/painted-owl-on-branch.png` (the owl's box is right, it is called a bear);
- the repeat's overlays: `repeat/ai-scan-parts/<model>/…`.

### The one-tap chain (plan one-tap-story, 2026-12-20)
The one-tap story's live check (`test/eval/one_tap_eval_test.dart`, dry run `one_tap_eval_dry_run_test.dart`): per real
photo the scan with a German prompt naming one figure as the family's words (the scan hint), the cut assist with the AI's
boxes, the whole-figure check of every expected actor, then a story from those figures (one paper screen, every finding
where it stands) with the same prompt as the wish. The app's defaults: `meta/muse-ember-1.1` for both slots (vision
`minimal`, story `low`), German. The cut runs on the host on the fallback path (the boxes with the repair): the cut-out
model only runs on the device, where the model path cut every actor whole in the cut-out fix.

| Photo | Prompt | Figures | Name in scan | Actors whole | Story | Name in cast | Cost |
|---|---|---|---|---|---|---|---|
| family-on-meadow-sideways | Die größte Person ist die Mama und heißt Rosa. | 7 | yes | 4/5 (middle person: 1.1 % foreign) | "Mama Rosa und die Kinder draußen" | yes | $0.0021 |
| cat-by-tree-sideways | Die Katze heißt Mimi. | 4 | yes | 1/1 | "Mimi und die Herzen" | yes | $0.0017 |
| painted-owl-on-branch | Die Eule heißt Olli. | 6 | yes | 1/1 | "Olli und die Herbstblätter" | yes | $0.0017 |
| pencil-princesses-sideways | Die Prinzessin mit dem Stern heißt Stella. | 8 | yes | 4/5 (child: head, top) | "Stella und ihre Freunde" | yes | $0.0014 |
| animals-in-enclosures | Der Frosch heißt Quaki. | 8 | yes | 5/5 | "Quaki und seine Freunde" | yes | $0.0014 |
| girl-in-her-room | Das Mädchen heißt Lena. | 12 | yes | 1/1 | "Lena und der kleine Stern" | yes | $0.0019 |

Every photo yields a story (6 of 6, each written in one send); the prompt's name is in the scan's names and the story's
cast 6 of 6 (acceptance: 5 of 6). Actors whole on the fallback path: 16 of 18 with the hinted answers (the cut-out fix
measured 17 of 18 with the recorded answers without a hint; the two misses are the fallback's known borderline cases, a
neighbour's 1.1 % and the small child's head; on the device the model path cuts them). Scans took 2.2–3.5 s, stories
3.7–7.9 s. **Spent: 0.0101 USD** by the answers' usage (budget 0.10 USD); the key's usage rose by 0.006 USD
(3.0555 → 3.0615) right after the run.

The same run without a prompt (`KRITZEL_EVAL_PROMPT=0`): 6 of 6 stories (one needed a second send), the AI's own names
("Hoppel", "das Kätzchen"), 16 of 18 actors whole (the family's middle person 3.0 % foreign; the small child had no
finding of its own), 0.0106 USD. The hint changes the names and does not cost the cut: the same actors pass with and
without it. **Both runs: 0.0207 USD.**

### Round 1 (2026-12-15, default efforts)
| Model | Actors @0.5 | Items @0.5 | Roles | Valid scans / parts | Time per scan | Cost per drawing |
|---|---|---|---|---|---|---|
| `anthropic/claude-haiku-5.5` | 18/18 | 22/36 | 39/40 | 6/6 · 18/18 | 11.5 s | $0.0016 |
| `google/gemini-3.8-flash` | 18/18 | 22/36 | 38/40 | 6/6 · 18/18 | 17.2 s | $0.0119 |
| `google/gemini-3.1-flash-lite` | 17/18 | 7/36 | 24/24 | 6/6 · 18/18 | 3.8 s | $0.0024 |
| `meta/muse-ember-1.1:free` (`max`) | 18/18 | 24/36 | 45/45 | 6/6 · 17/18 | 32.3 s | free |
| `qwen/qwen3.8-flash` | 12/18 | 9/36 | 25/25 | 4/6 · 16/18 | 74.1 s | $0.0027 |

### Cost
Round 2 $1.35, the sweep $0.46, the repeat $0.11; with round 1 and the tuning runs about $2.82 of the key's 5 USD
(usage 0.009 before the live work, 2.83 after); the confirmation run $0.02 (2.85 after).

## Method
- **Request:** `scanRequest` (scan format 1) through the app's own gateway (`PolicyGateway`: kid-safe preamble, limits, output check) and client (`OpenRouterClient`: `provider.data_collection: "deny"`, `require_parameters: true`); text in `de`; the straightened sheet as the app stores it, scaled to a long side of 1280 px, JPEG q85; each model × photo once; up to 10 models side by side.
- **Boxes:** greedy one-to-one matching on box IoU against the actors and the items of `test/fixtures/drawings/real/expected.json` (all targets together, best pairs first), at IoU ≥ 0.5 and ≥ 0.3. Recall counts every photo run, an invalid answer as nothing found. "Unmatched" are answer figures without a target at ≥ 0.3 (unlisted things, bad boxes, or no usable box: the parser keeps those figures without a box, owner 2026-12-15). Mean IoU over the matches at ≥ 0.3.
- **Roles:** on the matches at ≥ 0.3: expected actor → `actor`, item `prop` → `movable`, `scenery` → `fixed`; the README's judgement calls (the toy, the box, hearts, leaf, spider, the princesses' props) count either way.
- **Parts:** every model with valid scan answers on at least 4 of the 6 photos gets the parts request (format 1) once per expected actor, with the actor's expected box cut from the straightened sheet (long side ≤ 768 px) and its expected name as `what`. **Difference to the app:** the app sends the cut-out figure on white, so neighbouring strokes inside the box don't show there. No ground truth: judged on the overlays.
- **Cost:** OpenRouter's reported cost per request (else tokens × the listed price); a budget guard stops new requests once $2.5000 is spent. Spent in this run: **$1.3458**.
- **Raw answers:** `docs/evaluations/ai-scan/<model>/<photo>.json` and `<photo>-parts.json` (answer as returned, parsed result, tokens, finish reason, time, cost). **Overlays** (local only, not committed): `build/eval/ai-scan-boxes/<model>/<photo>.png` (answer boxes red, expected actors green, items blue) and `build/eval/ai-scan-parts/<model>/<photo>-<n>.png`.

## Free models: data policy
Measured again on 2026-12-20 with every free model of the day: [Free models](free-models.md) (no free vision model passes; Gemma `:free` accepts deny but its provider was busy all day).

| Model | Qualifies | Detail |
|---|---|---|
| `meta/muse-ember-1.1:free@minimal` | yes | answered with data_collection: deny |
| `google/gemma-4-31b-it:free` | **no** | refused: No endpoints found that can handle the requested parameters. To learn more about provider routing, visit: https://openrouter.ai/docs/guides/routing/provider-selection |
| `google/gemma-4-26b-a4b-it:free` | **no** | refused: No endpoints found that can handle the requested parameters. To learn more about provider routing, visit: https://openrouter.ai/docs/guides/routing/provider-selection |
| `nvidia/nemotron-3.5-super-vl:free` | **no** | refused: No endpoints found matching your data policy (Free model training). Configure: https://openrouter.ai/settings/privacy |

## Summary: the scan
| Model | Price in/out per M tokens | Valid | Actors @0.5 | Actors @0.3 | Items @0.5 | Items @0.3 | Mean IoU | Unmatched | Roles | Time mean / max | Cost (per photo) | Failures |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| `anthropic/claude-haiku-5.5@low` | $0.100 / $0.500 | 6/6 | 16/18 (89 %) | 17/18 (94 %) | 19/36 | 19/36 | 0.79 | 2/38 | 36/36 | 7.5 s / 12.5 s | $0.0069 ($0.0012) | none |
| `google/gemini-3.8-flash@low` | $0.825 / $4.125 | 6/6 | 16/18 (89 %) | 16/18 (89 %) | 20/36 | 23/36 | 0.79 | 5/44 | 38/39 | 11.3 s / 14.1 s | $0.0506 ($0.0084) | none |
| `google/gemini-3.8-flash` | $0.825 / $4.125 | 6/6 | 18/18 (100 %) | 18/18 (100 %) | 21/36 | 22/36 | 0.82 | 0/40 | 39/40 | 15.0 s / 20.1 s | $0.0653 ($0.0109) | none |
| `google/gemini-3.1-flash-lite@low` | $0.250 / $1.500 | 6/6 | 18/18 (100 %) | 18/18 (100 %) | 13/36 | 13/36 | 0.77 | 0/31 | 31/31 | 5.6 s / 8.7 s | $0.0222 ($0.0037) | none |
| `qwen/qwen3.8-flash@low` | $0.150 / $0.470 | 5/6 | 17/18 (94 %) | 17/18 (94 %) | 14/36 | 17/36 | 0.80 | 2/36 | 34/34 | 74.3 s / 120.0 s | $0.0154 ($0.0026) | ProviderUnavailable 1 |
| `openai/gpt-6-luna@low` | $0.100 / $0.500 | 6/6 | 18/18 (100 %) | 18/18 (100 %) | 23/36 | 25/36 | 0.78 | 2/45 | 42/43 | 7.5 s / 9.2 s | $0.0044 ($0.0007) | none |
| `meta/muse-ember@minimal` | $0.100 / $0.500 | 6/6 | 18/18 (100 %) | 18/18 (100 %) | 24/36 | 26/36 | 0.75 | 1/45 | 44/44 | 5.0 s / 6.9 s | $0.0060 ($0.0010) | none |
| `google/gemma-4-31b-it` | $0.200 / $0.400 | 6/6 | 13/18 (72 %) | 14/18 (78 %) | 14/36 | 20/36 | 0.68 | 6/40 | 34/34 | 7.9 s / 14.5 s | $0.0039 ($0.0006) | none |
| `z-ai/glm-5.3-flash@low` | $0.074 / $0.240 | 6/6 | 16/18 (89 %) | 18/18 (100 %) | 23/36 | 26/36 | 0.72 | 4/48 | 42/44 | 7.5 s / 12.3 s | $0.0044 ($0.0007) | none |
| `mistralai/mistral-small-2603` | $0.150 / $0.600 | 6/6 | 2/18 (11 %) | 12/18 (67 %) | 2/36 | 4/36 | 0.44 | 34/50 | 13/16 | 8.2 s / 12.1 s | $0.0068 ($0.0011) | none |
| `deepseek/deepseek-v4-flash-vision-exp@none` | $0.216 / $0.647 | 6/6 | 7/18 (39 %) | 11/18 (61 %) | 5/36 | 12/36 | 0.52 | 23/46 | 22/23 | 16.0 s / 21.7 s | $0.0062 ($0.0010) | none |
| `qwen/qwen3-vl-235b-a22b-instruct` | $0.200 / $0.880 | 6/6 | 17/18 (94 %) | 18/18 (100 %) | 20/36 | 21/36 | 0.75 | 2/41 | 37/39 | 51.4 s / 100.2 s | $0.0169 ($0.0028) | none |
| `anthropic/claude-sonnet-5.5@low` | $2.000 / $10.000 | 6/6 | 18/18 (100 %) | 18/18 (100 %) | 20/36 | 23/36 | 0.79 | 0/41 | 40/41 | 8.9 s / 11.7 s | $0.1431 ($0.0239) | none |
| `openai/gpt-6-sol@none` | $2.000 / $10.000 | 6/6 | 18/18 (100 %) | 18/18 (100 %) | 21/36 | 24/36 | 0.80 | 2/44 | 42/42 | 7.8 s / 10.9 s | $0.0718 ($0.0120) | none |
| `google/gemini-3.1-pro-preview@low` | $2.000 / $12.000 | 6/6 | 18/18 (100 %) | 18/18 (100 %) | 23/36 | 28/36 | 0.73 | 0/46 | 44/46 | 16.9 s / 20.5 s | $0.1760 ($0.0293) | none |
| `meta/muse-ember-1.1:free@minimal` | $0.000 / $0.000 | 6/6 | 18/18 (100 %) | 18/18 (100 %) | 25/36 | 27/36 | 0.79 | 0/45 | 45/45 | 5.5 s / 6.5 s | $0.0000 ($0.0000) | none |

Finish reasons and tokens (mean input / output, of which reasoning):

- `anthropic/claude-haiku-5.5@low`: stop 6; tokens 4655 / 1374 (0)
- `google/gemini-3.8-flash@low`: stop 6; tokens 3336 / 1580 (0)
- `google/gemini-3.8-flash`: stop 6; tokens 3336 / 2233 (736)
- `google/gemini-3.1-flash-lite@low`: stop 6; tokens 3336 / 1910 (697)
- `qwen/qwen3.8-flash@low`: stop 5; tokens 3173 / 6037 (4249)
- `openai/gpt-6-luna@low`: stop 6; tokens 3077 / 1183 (207)
- `meta/muse-ember@minimal`: stop 6; tokens 3110 / 1477 (175)
- `google/gemma-4-31b-it`: stop 6; tokens 1523 / 1181 (0)
- `z-ai/glm-5.3-flash@low`: stop 6; tokens 2833 / 1225 (12)
- `mistralai/mistral-small-2603`: stop 6; tokens 2896 / 1404 (0)
- `deepseek/deepseek-v4-flash-vision-exp@none`: stop 6; tokens 1536 / 1429 (0)
- `qwen/qwen3-vl-235b-a22b-instruct`: stop 6; tokens 2437 / 1569 (0)
- `anthropic/claude-sonnet-5.5@low`: stop 6; tokens 4655 / 1455 (0)
- `openai/gpt-6-sol@none`: stop 6; tokens 3077 / 911 (0)
- `google/gemini-3.1-pro-preview@low`: stop 6; tokens 3336 / 1889 (0)
- `meta/muse-ember-1.1:free@minimal`: stop 6; tokens 3193 / 1402 (222)

## Summary: the parts
| Model | Valid | Parts per figure | Without box | Attach points outside | Broken links | Time mean | Cost | Failures |
|---|---|---|---|---|---|---|---|---|
| `anthropic/claude-haiku-5.5@low` | 18/18 | 3.7 | 0 | 0 | 0 | 5.2 s | $0.0111 | none |
| `google/gemini-3.8-flash@low` | 18/18 | 5.0 | 1 | 0 | 0 | 4.4 s | $0.0577 | none |
| `google/gemini-3.8-flash` | 18/18 | 5.3 | 0 | 0 | 0 | 12.4 s | $0.1405 | none |
| `google/gemini-3.1-flash-lite@low` | 18/18 | 4.3 | 0 | 0 | 0 | 2.6 s | $0.0267 | none |
| `qwen/qwen3.8-flash@low` | 13/18 | 5.9 | 0 | 0 | 0 | 83.6 s | $0.0378 | ProviderUnavailable 5 |
| `openai/gpt-6-luna@low` | 18/18 | 4.9 | 0 | 0 | 0 | 5.5 s | $0.0070 | none |
| `meta/muse-ember@minimal` | 18/18 | 5.7 | 0 | 0 | 0 | 2.9 s | $0.0080 | none |
| `google/gemma-4-31b-it` | 18/18 | 4.8 | 0 | 0 | 0 | 3.0 s | $0.0048 | none |
| `z-ai/glm-5.3-flash@low` | 18/18 | 5.9 | 0 | 0 | 1 | 3.5 s | $0.0051 | none |
| `mistralai/mistral-small-2603` | 18/18 | 4.8 | 0 | 0 | 0 | 5.9 s | $0.0048 | none |
| `deepseek/deepseek-v4-flash-vision-exp@none` | 12/18 | 4.8 | 1 | 0 | 0 | 3.3 s | $0.0038 | RateLimited 6 |
| `qwen/qwen3-vl-235b-a22b-instruct` | 17/18 | 5.9 | 0 | 0 | 0 | 12.5 s | $0.0190 | Offline 1 |
| `anthropic/claude-sonnet-5.5@low` | 18/18 | 5.4 | 0 | 0 | 0 | 4.2 s | $0.1467 | none |
| `openai/gpt-6-sol@none` | 18/18 | 5.8 | 0 | 0 | 0 | 3.6 s | $0.0897 | none |
| `google/gemini-3.1-pro-preview@low` | 18/18 | 5.1 | 0 | 0 | 0 | 6.3 s | $0.1831 | none |
| `meta/muse-ember-1.1:free@minimal` | 18/18 | 6.3 | 0 | 0 | 0 | 4.1 s | $0.0000 | none |

### Parts per actor
Label (link → what it is attached to); overlays in `build/eval/ai-scan-parts/`.

**family-on-meadow-sideways #0, tallest person**

| Model | Parts |
|---|---|
| `anthropic/claude-haiku-5.5@low` | linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `google/gemini-3.8-flash@low` | Kopf (joint → body); Linker Arm (joint → body); Rechter Arm (joint → body); Linkes Bein (joint → body); Rechtes Bein (joint → body) |
| `google/gemini-3.8-flash` | Kopf (joint → body); Rechtes Bein (joint → body); Linker Arm (joint → body); Linkes Bein (joint → body); Rechter Arm (joint → body) |
| `google/gemini-3.1-flash-lite@low` | Kopf (joint → body); Linker Arm (joint → body); Rechter Arm (joint → body); Linkes Bein (joint → body); Rechtes Bein (joint → body) |
| `qwen/qwen3.8-flash@low` | Kopf (joint → body); linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); linker Schuh (worn → linkes Bein); rechter Schuh (worn → rechtes Bein) |
| `openai/gpt-6-luna@low` | Kopf (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `meta/muse-ember@minimal` | Kopf (joint → body); Arm (joint → body); Bein links (joint → body); Bein rechts (joint → body) |
| `google/gemma-4-31b-it` | Kopf (joint → body); Haarschweif (fixed → Kopf); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `z-ai/glm-5.3-flash@low` | Kopf (joint → body); Pferdeschwanz (joint → Kopf); linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `mistralai/mistral-small-2603` | Kopf (joint → body); linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `deepseek/deepseek-v4-flash-vision-exp@none` | AiRateLimited |
| `qwen/qwen3-vl-235b-a22b-instruct` | linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); Kopf (joint → body); Haare (fixed → Kopf) |
| `anthropic/claude-sonnet-5.5@low` | Kopf (joint → body); Haarzopf (fixed → Kopf); linker Arm (joint → body); rechtes Bein (joint → body); linkes Bein (joint → body) |
| `openai/gpt-6-sol@none` | Kopf (joint → body); linker Arm (joint → body); rechtes Bein (joint → body); linkes Bein (joint → body) |
| `google/gemini-3.1-pro-preview@low` | Kopf (joint → body); linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `meta/muse-ember-1.1:free@minimal` | Kopf (joint → body); Rechter Arm (joint → body); Linker Arm (joint → body); Linkes Bein (joint → body); Rechtes Bein (joint → body); Linker Schuh (worn → Linkes Bein); Rechter Schuh (worn → Rechtes Bein) |

**family-on-meadow-sideways #1, person in blue**

| Model | Parts |
|---|---|
| `anthropic/claude-haiku-5.5@low` | linkes Bein (joint → body); rechtes Bein (joint → body); linker Arm (joint → body); rechter Arm (joint → body) |
| `google/gemini-3.8-flash@low` | Kopf (joint → body); Linkes Bein (joint → body); Rechtes Bein (joint → body); Linker Arm (joint → body); Rechter Arm (joint → body) |
| `google/gemini-3.8-flash` | rechtes Bein (joint → body); linkes Bein (joint → body); Kopf (joint → body); rechter Arm (joint → body); linker Arm (joint → body) |
| `google/gemini-3.1-flash-lite@low` | linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); Kopf (joint → body) |
| `qwen/qwen3.8-flash@low` | Kopf (joint → body); Arm rechts (joint → body); Bein rechts (joint → body); Bein links (joint → body); Arm links (joint → body) |
| `openai/gpt-6-luna@low` | linkes Bein (joint → body); rechtes Bein (joint → body); linker Arm (joint → body); rechter Arm (joint → body); Kopf (joint → body) |
| `meta/muse-ember@minimal` | rechter Arm (joint → body); linker Arm (joint → body); rechtes Bein (joint → body); linkes Bein (joint → body); Kopf (joint → body) |
| `google/gemma-4-31b-it` | rechter Arm (joint → body); linker Arm (joint → body); rechtes Bein (joint → body); linkes Bein (joint → body); Kopf (joint → body) |
| `z-ai/glm-5.3-flash@low` | Kopf (joint → body); rechter Arm (joint → body); linker Arm (joint → body); linke Hand (joint → linker Arm); rechtes Bein (joint → body); linkes Bein (joint → body); linker Fuß (joint → linkes Bein); rechter Fuß (joint → rechtes Bein) |
| `mistralai/mistral-small-2603` | linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `deepseek/deepseek-v4-flash-vision-exp@none` | AiRateLimited |
| `qwen/qwen3-vl-235b-a22b-instruct` | AiOffline |
| `anthropic/claude-sonnet-5.5@low` | Kopf (joint → body); rechter Arm (joint → body); linker Arm (joint → body); rechtes Bein (joint → body); linkes Bein (joint → body); linker Fuß (joint → linkes Bein); rechter Fuß (joint → rechtes Bein) |
| `openai/gpt-6-sol@none` | linkes Bein (joint → body); rechtes Bein (joint → body); rechter Arm (joint → body); linker Arm (joint → body); Kopf (joint → body) |
| `google/gemini-3.1-pro-preview@low` | Kopf (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); linker Arm (joint → body) |
| `meta/muse-ember-1.1:free@minimal` | Arm links (joint → body); Arm rechts (joint → body); Bein links (joint → body); Bein rechts (joint → body); Kopf (joint → body); Haarknoten (fixed → Kopf) |

**family-on-meadow-sideways #2, middle person**

| Model | Parts |
|---|---|
| `anthropic/claude-haiku-5.5@low` | rechtes Bein (joint → body); linkes Bein (joint → body); linker Arm (joint → body); rechter Arm (joint → body); Kopf (joint → body); Ohr oder Haar (joint → linker Arm) |
| `google/gemini-3.8-flash@low` | Kopf (joint → body); Linker Arm (joint → body); Rechter Arm (joint → body); Linkes Bein (joint → body); Rechtes Bein (joint → body) |
| `google/gemini-3.8-flash` | Kopf (joint → body); Rechter Arm (joint → body); Rechtes Bein (joint → body); Linkes Bein (joint → body); Linker Arm (joint → body) |
| `google/gemini-3.1-flash-lite@low` | Kopf (joint → body); Linker Arm (joint → body); Rechter Arm (joint → body) |
| `qwen/qwen3.8-flash@low` | AiProviderUnavailable |
| `openai/gpt-6-luna@low` | Kopf (joint → body); Linker Arm (joint → body); Rechter Arm (joint → body); Linkes Bein (joint → body); Rechtes Bein (joint → body) |
| `meta/muse-ember@minimal` | Bein links (joint → body); Bein rechts (joint → body); Arm links (joint → body); Arm rechts (joint → body); Kopf (joint → body); Schuh links (worn → Bein links); Schuh rechts (worn → Bein rechts) |
| `google/gemma-4-31b-it` | rechter Arm (joint → body); linker Arm (joint → body); Kopf (joint → body); rechtes Bein (joint → body); linkes Bein (joint → body); rechter Schuh (fixed → rechtes Bein); linker Schuh (fixed → linkes Bein) |
| `z-ai/glm-5.3-flash@low` | Pferdeschwanz (joint → body); rechter Arm (joint → body); linker Arm (joint → body); linkes Bein (joint → body); rechter Fuß (joint → body); linker Fuß (joint → linkes Bein) |
| `mistralai/mistral-small-2603` | linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); Stock (held → linker Arm) |
| `deepseek/deepseek-v4-flash-vision-exp@none` | AiRateLimited |
| `qwen/qwen3-vl-235b-a22b-instruct` | linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); Kopf (joint → body); Ohren (fixed → Kopf); Haare (fixed → Kopf) |
| `anthropic/claude-sonnet-5.5@low` | linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); linker Zopf (joint → body); rechter Zopf (joint → body); linker Fuß (joint → linkes Bein); rechter Fuß (joint → rechtes Bein) |
| `openai/gpt-6-sol@none` | linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); Kopf (joint → body); linker Schuh (worn → linkes Bein); rechter Schuh (worn → rechtes Bein) |
| `google/gemini-3.1-pro-preview@low` | Kopf (joint → body); linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `meta/muse-ember-1.1:free@minimal` | Pferdeschwanz (joint → Kopf); linker Arm (joint → body); rechter Arm (joint → body); Kopf (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); rechter Schuh (worn → rechtes Bein); linker Schuh (worn → linkes Bein) |

**family-on-meadow-sideways #3, second smallest**

| Model | Parts |
|---|---|
| `anthropic/claude-haiku-5.5@low` | linker Arm (joint → body); Stock in der Hand (held → linker Arm); Beine (joint → body) |
| `google/gemini-3.8-flash@low` | Kopf (joint → body); Linkes Bein (joint → body); Rechtes Bein (joint → body); Rechter Arm (joint → body); Linker Arm (joint → body) |
| `google/gemini-3.8-flash` | Linker Arm (joint → body); Kopf (joint → body); Zopf (joint → Kopf); Linkes Bein (joint → body); Rechtes Bein (joint → body); Rechter Arm (joint → body) |
| `google/gemini-3.1-flash-lite@low` | Kopf (joint → body); Linker Arm (joint → body); Rechter Arm (joint → body); Linkes Bein (joint → body); Rechtes Bein (joint → body) |
| `qwen/qwen3.8-flash@low` | Kopf (joint → body); linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); linker Schuh (worn → linkes Bein); rechter Schuh (worn → rechtes Bein); Zopf (fixed → Kopf) |
| `openai/gpt-6-luna@low` | Kopf (joint → body); Arm links (joint → body); Arm rechts (joint → body); Bein links (joint → body); Bein rechts (joint → body) |
| `meta/muse-ember@minimal` | linkes Bein (joint → body); rechtes Bein (joint → body); Kopf (joint → body); rechter Arm (joint → body); linker Arm (joint → body) |
| `google/gemma-4-31b-it` | Kopf (joint → body); rechter Arm (joint → body); linker Arm (joint → body); rechtes Bein (joint → body); linkes Bein (joint → body) |
| `z-ai/glm-5.3-flash@low` | Zopf (joint → Kopf); Kopf (joint → body); rechter Arm (joint → body); linker Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `mistralai/mistral-small-2603` | linker Arm (joint → body); rechter Arm (joint → body); Stock (held → linker Arm) |
| `deepseek/deepseek-v4-flash-vision-exp@none` | AiRateLimited |
| `qwen/qwen3-vl-235b-a22b-instruct` | linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); Kopf (joint → body); Haare (fixed → Kopf); Kleid (worn → body) |
| `anthropic/claude-sonnet-5.5@low` | Pferdeschwanz (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); Arm (joint → body); Kopf (joint → body) |
| `openai/gpt-6-sol@none` | Kopf (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); linker Arm (joint → body); rechter Arm (joint → body); Pferdeschwanz (fixed → Kopf) |
| `google/gemini-3.1-pro-preview@low` | Kopf (joint → body); rechtes Bein (joint → body); linkes Bein (joint → body); rechter Arm (joint → body); linker Arm (joint → body) |
| `meta/muse-ember-1.1:free@minimal` | Stock in der Hand (held → Arm); Kopf (joint → body); Pferdeschwanz (joint → Kopf); Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); linker Schuh (worn → linkes Bein); rechter Schuh (worn → rechtes Bein) |

**family-on-meadow-sideways #4, smallest**

| Model | Parts |
|---|---|
| `anthropic/claude-haiku-5.5@low` | Beine (joint → body); Kopf (joint → body); Zopf (joint → Kopf) |
| `google/gemini-3.8-flash@low` | Kopf (joint → body); Pferdeschwanz (joint → Kopf); Linkes Bein (joint → body); Rechtes Bein (joint → body); Rechter Arm (joint → body); Linker Arm (joint → body) |
| `google/gemini-3.8-flash` | Kopf mit Pferdeschwanz (joint → body); Linkes Bein (joint → body); Rechtes Bein (joint → body); Arme (joint → body) |
| `google/gemini-3.1-flash-lite@low` | Kopf (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); Arm (joint → body) |
| `qwen/qwen3.8-flash@low` | AiProviderUnavailable |
| `openai/gpt-6-luna@low` | Beine (joint → body); Kopf (joint → body); Linker Arm (joint → body); Rechter Arm (joint → body) |
| `meta/muse-ember@minimal` | Kopf (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); Pferdeschwanz (fixed → Kopf); linker Arm (joint → body); rechter Arm (joint → body) |
| `google/gemma-4-31b-it` | Kopf (joint → body); Zopf (joint → Kopf); linkes Bein (joint → body); rechtes Bein (joint → body); linker Arm (joint → body); rechter Arm (joint → body) |
| `z-ai/glm-5.3-flash@low` | Ponytail (joint → body); left arm (joint → body); right arm (joint → body); left leg (joint → body); right leg (joint → body); head (joint → body) |
| `mistralai/mistral-small-2603` | Kopf (joint → body); Hut (worn → Kopf); linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `deepseek/deepseek-v4-flash-vision-exp@none` | AiRateLimited |
| `qwen/qwen3-vl-235b-a22b-instruct` | (none) |
| `anthropic/claude-sonnet-5.5@low` | Pferdeschwanz (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); Arm (joint → body) |
| `openai/gpt-6-sol@none` | Kopf (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); linker Arm (joint → body); rechter Arm (joint → body) |
| `google/gemini-3.1-pro-preview@low` | Kopf (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `meta/muse-ember-1.1:free@minimal` | Kopf (joint → body); linkes Bein (joint → body); Zopf (joint → Kopf); rechtes Bein (joint → body); linker Schuh (worn → linkes Bein); rechter Schuh (worn → rechtes Bein); linker Arm (joint → body); rechter Arm (joint → body) |

**cat-by-tree-sideways #0, cat**

| Model | Parts |
|---|---|
| `anthropic/claude-haiku-5.5@low` | rechtes Vorderbein (joint → body); Schwanz (joint → body); linkes Vorderbein (joint → body); linkes Ohr (fixed → body); rechtes Ohr (fixed → body) |
| `google/gemini-3.8-flash@low` | Kopf (joint → body); Schwanz (joint → body); linkes Vorderbein (joint → body); rechtes Vorderbein (joint → body) |
| `google/gemini-3.8-flash` | Kopf (joint → body); Linkes Vorderbein (joint → body); Rechtes Vorderbein (joint → body); Hinterbein (joint → body); Schwanz (joint → body) |
| `google/gemini-3.1-flash-lite@low` | Kopf (joint → body); Schwanz (joint → body) |
| `qwen/qwen3.8-flash@low` | Kopf (joint → body); Schwanz (joint → body); linkes Ohr (fixed → Kopf); rechtes Ohr (fixed → Kopf); linkes Vorderbein (joint → body); rechtes Vorderbein (joint → body); Hinterbein (joint → body) |
| `openai/gpt-6-luna@low` | Kopf (joint → body); linkes Vorderbein (joint → body); rechtes Vorderbein (joint → body); Schwanz (joint → body); linkes Ohr (joint → Kopf); rechtes Ohr (joint → Kopf); rechtes Hinterbein (joint → body) |
| `meta/muse-ember@minimal` | Kopf (joint → body); Vorderbein links (joint → body); Vorderbein rechts (joint → body); Hinterbein (joint → body); Schwanz (joint → body); Ohr links (joint → Kopf); Ohr rechts (joint → Kopf) |
| `google/gemma-4-31b-it` | Schwanz (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `z-ai/glm-5.3-flash@low` | linkes Ohr (joint → body); rechtes Ohr (joint → body); linkes Vorderbein (joint → body); rechtes Vorderbein (joint → body); Schwanz (joint → body); Herz (? → body) |
| `mistralai/mistral-small-2603` | linkes Ohr (joint → body); rechtes Ohr (joint → body); linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `deepseek/deepseek-v4-flash-vision-exp@none` | AiRateLimited |
| `qwen/qwen3-vl-235b-a22b-instruct` | Schwanz (joint → body); rechtes Ohr (joint → body); linkes Ohr (joint → body); rechtes Vorderbein (joint → body); linkes Vorderbein (joint → body); rechtes Hinterbein (joint → body); linkes Hinterbein (joint → body) |
| `anthropic/claude-sonnet-5.5@low` | Schwanz (joint → body); linkes Vorderbein (joint → body); rechtes Vorderbein (joint → body); linkes Ohr (joint → body); rechtes Ohr (joint → body) |
| `openai/gpt-6-sol@none` | Kopf (joint → body); rechtes Hinterbein (joint → body); linkes Vorderbein (joint → body); rechtes Vorderbein (joint → body); Schwanz (joint → body); linkes Ohr (joint → Kopf); rechtes Ohr (joint → Kopf) |
| `google/gemini-3.1-pro-preview@low` | Kopf (joint → body); Schwanz (joint → body); Vorderbein links (joint → body); Vorderbein rechts (joint → body); Hinterbein rechts (joint → body) |
| `meta/muse-ember-1.1:free@minimal` | Kopf (joint → body); linkes Vorderbein (joint → body); rechtes Hinterbein (joint → body); rechtes Vorderbein (joint → body); Schwanz (joint → body); linkes Ohr (joint → Kopf); rechtes Ohr (joint → Kopf) |

**painted-owl-on-branch #0, owl**

| Model | Parts |
|---|---|
| `anthropic/claude-haiku-5.5@low` | linker Flügel (joint → body); rechter Flügel (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `google/gemini-3.8-flash@low` | linker Flügel (joint → body); rechter Flügel (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `google/gemini-3.8-flash` | Linker Flügel (joint → body); Rechter Flügel (joint → body); Rechtes Bein (joint → body); Linkes Bein (joint → body) |
| `google/gemini-3.1-flash-lite@low` | Linker Flügel (joint → body); Rechter Flügel (joint → body); Linkes Bein (joint → body); Rechtes Bein (joint → body); Linkes Ohr (joint → body); Rechtes Ohr (joint → body) |
| `qwen/qwen3.8-flash@low` | linker Flügel (joint → body); rechter Flügel (joint → body); linkes Ohr (joint → body); rechtes Ohr (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `openai/gpt-6-luna@low` | Linker Flügel (joint → body); Rechter Flügel (joint → body); Kopf (joint → body); Ohrbüschel (fixed → Kopf); Linkes Bein (joint → body); Rechtes Bein (joint → body) |
| `meta/muse-ember@minimal` | linker Flügel (joint → body); rechter Flügel (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); linkes Ohr (fixed → body); rechtes Ohr (fixed → body) |
| `google/gemma-4-31b-it` | linker Flügel (joint → body); rechter Flügel (joint → body); Kopf (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `z-ai/glm-5.3-flash@low` | linker Flügel (joint → body); rechter Flügel (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); linkes Ohrecke (joint → body); rechtes Ohrecke (joint → body) |
| `mistralai/mistral-small-2603` | linker Flügel (joint → body); rechter Flügel (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `deepseek/deepseek-v4-flash-vision-exp@none` | linker Flügel (joint → body); rechter Flügel (joint → body); Kopf (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `qwen/qwen3-vl-235b-a22b-instruct` | linker Flügel (joint → body); rechter Flügel (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); Kopf (joint → body) |
| `anthropic/claude-sonnet-5.5@low` | linker Flügel (joint → body); rechter Flügel (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `openai/gpt-6-sol@none` | linker Flügel (joint → body); rechter Flügel (joint → body); linker Fuß (joint → body); rechter Fuß (joint → body) |
| `google/gemini-3.1-pro-preview@low` | linker Flügel (joint → body); rechter Flügel (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `meta/muse-ember-1.1:free@minimal` | linker Flügel (joint → body); rechter Flügel (joint → body); linker Ohrzipfel (fixed → body); rechter Ohrzipfel (fixed → body); linkes Bein (joint → body); rechtes Bein (joint → body) |

**pencil-princesses-sideways #0, princess left**

| Model | Parts |
|---|---|
| `anthropic/claude-haiku-5.5@low` | Krone (worn → body); linker Arm (joint → body); rechter Arm (joint → body); Beine (joint → body) |
| `google/gemini-3.8-flash@low` | Kopf (joint → body); Krone (worn → Kopf); Linkes Bein (joint → body); Rechtes Bein (joint → body); Linker Arm (joint → body); Rechter Arm (joint → body) |
| `google/gemini-3.8-flash` | Kopf (joint → body); Rechtes Bein (joint → body); Linkes Bein (joint → body); Rechter Arm (joint → body); Linker Arm (joint → body); Krone (worn → Kopf) |
| `google/gemini-3.1-flash-lite@low` | Kopf (joint → body); Krone (worn → Kopf); linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `qwen/qwen3.8-flash@low` | Haarzopf (joint → Kopf); Kopf (joint → body); linkes Bein (joint → body); linker Arm (joint → body); rechter Arm (joint → body); rechtes Bein (joint → body); Krone (worn → Kopf) |
| `openai/gpt-6-luna@low` | Kopf (joint → body); Rechtes Bein (joint → body); Linkes Bein (joint → body); Rechter Arm (joint → body); Linker Arm (joint → body); Krone (worn → Kopf) |
| `meta/muse-ember@minimal` | Kopf (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); linker Arm (joint → body); rechter Arm (joint → body); Krone (worn → Kopf) |
| `google/gemma-4-31b-it` | Kopf (joint → body); linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); Krone (worn → Kopf) |
| `z-ai/glm-5.3-flash@low` | Kopf mit Krone (joint → body); Krone (worn → Kopf mit Krone); linker Arm (joint → body); rechter Arm (joint → body); Rock (fixed → body); linkes Bein (joint → Rock); rechtes Bein (joint → Rock) |
| `mistralai/mistral-small-2603` | Krone (worn → body); linker Arm (joint → body); rechter Arm (joint → body) |
| `deepseek/deepseek-v4-flash-vision-exp@none` | Arm links (joint → body); Arm rechts (joint → body); Bein links (joint → body); Bein rechts (joint → body); Krone (worn → body) |
| `qwen/qwen3-vl-235b-a22b-instruct` | Kopf (joint → body); Krone (worn → Kopf); linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); Haar (fixed → Kopf) |
| `anthropic/claude-sonnet-5.5@low` | Krone (worn → Kopf); Haarschwanz (joint → Kopf); Kopf (joint → body); rechter Arm (joint → body); linker Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `openai/gpt-6-sol@none` | Kopf (joint → body); Haare (worn → Kopf); Linkes Bein (joint → body); Rechtes Bein (joint → body); Linker Arm (joint → body); Rechter Arm (joint → body); Krone (worn → Kopf) |
| `google/gemini-3.1-pro-preview@low` | Kopf (joint → body); rechter Arm (joint → body); linker Arm (joint → body); rechtes Bein (joint → body); linkes Bein (joint → body) |
| `meta/muse-ember-1.1:free@minimal` | großer Pferdeschwanz (fixed → Kopf); Kopf (joint → body); linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); Krone (worn → Kopf) |

**pencil-princesses-sideways #1, princess with star**

| Model | Parts |
|---|---|
| `anthropic/claude-haiku-5.5@low` | linker Arm (joint → body); Spitzen oben (? → body) |
| `google/gemini-3.8-flash@low` | Kopf (joint → body); Krone (worn → Kopf); Zopf (joint → Kopf); rechter Arm (joint → body); linker Arm (joint → body); rechtes Bein (joint → body); linkes Bein (joint → body) |
| `google/gemini-3.8-flash` | Kopf (joint → body); Zopf (joint → Kopf); Rechtes Bein (joint → body); Linkes Bein (joint → body); Linker Arm (joint → body); Rechter Arm (joint → body); Krone (worn → Kopf) |
| `google/gemini-3.1-flash-lite@low` | Kopf (joint → body); Rechter Arm (joint → body); Krone (worn → Kopf); Linkes Bein (joint → body); Rechtes Bein (joint → body) |
| `qwen/qwen3.8-flash@low` | AiProviderUnavailable |
| `openai/gpt-6-luna@low` | Kopf (joint → body); Linkes Bein (joint → body); Rechtes Bein (joint → body); Linker Arm (joint → body); Rechter Arm (joint → body); Krone (worn → Kopf) |
| `meta/muse-ember@minimal` | linkes Bein (joint → body); rechtes Bein (joint → body); linker Arm (joint → body); Zopf (fixed → Kopf); Kopf (joint → body); rechter Arm (joint → body); Krone (worn → Kopf) |
| `google/gemma-4-31b-it` | Kopf (joint → body); Krone (worn → Kopf); Zopf (joint → Kopf); rechter Arm (joint → body); rechtes Bein (joint → body); linkes Bein (joint → body) |
| `z-ai/glm-5.3-flash@low` | Kopf (joint → body); langer Haarzopf (joint → body); linker Arm (joint → body); rechter Arm (joint → body); Rock (worn → body); linkes Bein (joint → body); rechtes Bein (joint → body); Tasche (fixed → linker Arm) |
| `mistralai/mistral-small-2603` | Kopf (joint → body); linker Arm (joint → body); rechter Arm (joint → body); Stern (held → rechter Arm); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `deepseek/deepseek-v4-flash-vision-exp@none` | linker Arm (joint → body); rechter Arm (joint → body); rechtes Bein (joint → body); linkes Bein (joint → body); Zopf (joint → Kopf); Kopf (joint → body); linkes Ohr (joint → Kopf); rechtes Ohr (joint → Kopf) |
| `qwen/qwen3-vl-235b-a22b-instruct` | linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); Kopf (joint → body); Zöpfe (joint → Kopf); Krone (worn → Kopf) |
| `anthropic/claude-sonnet-5.5@low` | Zopf (joint → body); Kopf (joint → body); linker Arm (joint → body); rechtes Bein (joint → body); linkes Bein (joint → body); Krone (worn → Kopf) |
| `openai/gpt-6-sol@none` | Kopf (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); rechter Arm (joint → body); linker Arm (joint → body); Krone (worn → Kopf) |
| `google/gemini-3.1-pro-preview@low` | Kopf (joint → body); Zopf (joint → Kopf); Krone (worn → Kopf); linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `meta/muse-ember-1.1:free@minimal` | Zopf (joint → Kopf); Kopf (joint → body); Linkes Bein (joint → body); Rechtes Bein (joint → body); Linker Arm (joint → body); Krone (worn → Kopf) |

**pencil-princesses-sideways #2, child**

| Model | Parts |
|---|---|
| `anthropic/claude-haiku-5.5@low` | Kopf (joint → body); linker Arm (joint → body); rechter Arm (joint → body); Krone (worn → Kopf) |
| `google/gemini-3.8-flash@low` | Kopf (joint → body); Krone (worn → Kopf); linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `google/gemini-3.8-flash` | Kopf (joint → body); Krone (worn → Kopf); rechter Arm (joint → body); linker Arm (joint → body); rechtes Bein (joint → body); linkes Bein (joint → body) |
| `google/gemini-3.1-flash-lite@low` | Kopf (joint → body); Krone (worn → Kopf); Linker Arm (joint → body); Rechter Arm (joint → body); Linkes Bein (joint → body); Rechtes Bein (joint → body) |
| `qwen/qwen3.8-flash@low` | Kopf (joint → body); Krone (worn → Kopf); linkes Bein (joint → body); rechtes Bein (joint → body); linker Arm (joint → body); rechter Arm (joint → body) |
| `openai/gpt-6-luna@low` | Kopf (joint → body); linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `meta/muse-ember@minimal` | Kopf (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); linker Arm (joint → body); rechter Arm (joint → body); Krone (worn → Kopf) |
| `google/gemma-4-31b-it` | Kopf (joint → body); Krone (worn → Kopf); rechter Arm (joint → body); linker Arm (joint → body); rechtes Bein (joint → body); linkes Bein (joint → body) |
| `z-ai/glm-5.3-flash@low` | Kopf (joint → body); Krone (worn → Kopf); rechter Arm (joint → body); linker Arm (joint → body); rechtes Bein (joint → body); linkes Bein (joint → body) |
| `mistralai/mistral-small-2603` | Kopf (joint → body); linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `deepseek/deepseek-v4-flash-vision-exp@none` | linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); Kopf (joint → body) |
| `qwen/qwen3-vl-235b-a22b-instruct` | Kopf (joint → body); Krone (worn → Kopf); linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `anthropic/claude-sonnet-5.5@low` | Krone (worn → Kopf); Kopf (joint → body); linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `openai/gpt-6-sol@none` | linkes Bein (joint → body); rechtes Bein (joint → body); Kopf (joint → body); linker Arm (joint → body); rechter Arm (joint → body); Krone (worn → Kopf) |
| `google/gemini-3.1-pro-preview@low` | Kopf (joint → body); rechter Arm (joint → body); linker Arm (joint → body); rechtes Bein (joint → body); linkes Bein (joint → body); Krone (worn → Kopf) |
| `meta/muse-ember-1.1:free@minimal` | Kopf (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); linker Arm (joint → body); rechter Arm (joint → body); Krone (worn → Kopf) |

**pencil-princesses-sideways #3, large princess**

| Model | Parts |
|---|---|
| `anthropic/claude-haiku-5.5@low` | Krone (worn → body); linker Arm (joint → body); rechter Arm (joint → body); Handtasche (worn → body) |
| `google/gemini-3.8-flash@low` | Kopf mit Haaren und Krone (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); rechter Arm (joint → body); linker Arm (joint → body); Handtasche (worn → body) |
| `google/gemini-3.8-flash` | Kopf (joint → body); Umhängetasche (worn → body); Linkes Bein (joint → body); Rechtes Bein (joint → body); Linker Arm (joint → body); Rechter Arm (joint → body); Krone (worn → Kopf) |
| `google/gemini-3.1-flash-lite@low` | Kopf (joint → body); Krone (worn → Kopf); Linker Arm (joint → body); Rechter Arm (joint → body); Linkes Bein (joint → body); Rechtes Bein (joint → body); Handtasche (worn → body) |
| `qwen/qwen3.8-flash@low` | AiProviderUnavailable |
| `openai/gpt-6-luna@low` | Kopf (joint → body); linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); Krone (worn → Kopf) |
| `meta/muse-ember@minimal` | linker Arm (joint → body); rechter Arm (joint → body); Tasche (held → rechter Arm); Kopf mit Haar (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); Krone (worn → Kopf mit Haar); Halskette (worn → body) |
| `google/gemma-4-31b-it` | Kopf (joint → body); rechter Arm (joint → body); linker Arm (joint → body); rechtes Bein (joint → body); linkes Bein (joint → body); Krone (worn → Kopf); Tasche (fixed → body) |
| `z-ai/glm-5.3-flash@low` | Kopf (joint → body); Krone (worn → Kopf); linker Arm (joint → body); rechter Arm (joint → body); Tasche (worn → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `mistralai/mistral-small-2603` | Krone (worn → body); linker Arm (joint → body); rechter Arm (joint → body); Zauberstab (held → linker Arm); Stern (held → rechter Arm) |
| `deepseek/deepseek-v4-flash-vision-exp@none` | Krone (worn → body); linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); Kopf (joint → body) |
| `qwen/qwen3-vl-235b-a22b-instruct` | Krone (worn → body); linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); Tasche (fixed → body); Halskette (fixed → body) |
| `anthropic/claude-sonnet-5.5@low` | Haare (fixed → body); Rock (fixed → body); linker Arm (joint → body); rechter Arm (joint → body); Tasche (worn → body); Krone (worn → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `openai/gpt-6-sol@none` | linkes Bein (joint → body); rechtes Bein (joint → body); linker Arm (joint → body); rechter Arm (joint → body); Kopf (joint → body); Krone (worn → Kopf); Tasche (worn → body) |
| `google/gemini-3.1-pro-preview@low` | Kopf (joint → body); rechter Arm (joint → body); linker Arm (joint → body); rechtes Bein (joint → body); linkes Bein (joint → body); Krone (worn → Kopf); Tasche (worn → body) |
| `meta/muse-ember-1.1:free@minimal` | linker Arm (joint → body); rechtes Bein mit Schuh (joint → body); linkes Bein mit Schuh (joint → body); rechter Arm (joint → body); Kopf (joint → body); Tasche (held → rechter Arm); Krone (worn → Kopf) |

**pencil-princesses-sideways #4, princess with glasses**

| Model | Parts |
|---|---|
| `anthropic/claude-haiku-5.5@low` | linkes Bein (joint → body); rechtes Bein (joint → body); linker Arm (joint → body); rechter Arm (joint → body); Kopf (joint → body); Krone (worn → Kopf); Gegenstand in der Hand (held → linker Arm) |
| `google/gemini-3.8-flash@low` | Kopf (joint → body); Krone (worn → Kopf); linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `google/gemini-3.8-flash` | linkes Bein (joint → body); rechtes Bein (joint → body); Kopf (joint → body); linker Arm (joint → body); rechter Arm (joint → body); Krone (worn → Kopf) |
| `google/gemini-3.1-flash-lite@low` | Linker Arm (joint → body); Rechter Arm (joint → body); Kopf (joint → body) |
| `qwen/qwen3.8-flash@low` | linkes Bein (joint → body); rechtes Bein (joint → body); Kopf (joint → body); Herz-Krone (worn → Kopf); linker Arm (joint → body); rechter Arm (joint → body); Brille (worn → Kopf) |
| `openai/gpt-6-luna@low` | Kopf (joint → body); Linker Arm (joint → body); Rechter Arm (joint → body); Linkes Bein (joint → body); Rechtes Bein (joint → body); Brille (worn → Kopf) |
| `meta/muse-ember@minimal` | linkes Bein (joint → body); rechtes Bein (joint → body); linker Arm (joint → body); rechter Arm (joint → body); Kopf (joint → body); Krone (worn → Kopf); Brille (worn → Kopf) |
| `google/gemma-4-31b-it` | Krone (worn → body); rechter Arm (joint → body); linker Arm (joint → body); Kopf (joint → body) |
| `z-ai/glm-5.3-flash@low` | Krone (worn → Kopf); Kopf (joint → body); lockige Haare (worn → Kopf); rechter Arm (joint → body); linker Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); Brille (worn → Kopf) |
| `mistralai/mistral-small-2603` | Krone (worn → body); Brille (worn → body); linker Arm (joint → body); rechter Arm (joint → body) |
| `deepseek/deepseek-v4-flash-vision-exp@none` | linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); Krönchen (worn → body); Kopf (joint → body); Tasche (fixed → body) |
| `qwen/qwen3-vl-235b-a22b-instruct` | Kopf (joint → body); linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); Krone (worn → Kopf); Brille (worn → Kopf); Stab (held → linker Arm) |
| `anthropic/claude-sonnet-5.5@low` | Krone (worn → Kopf); Kopf (joint → body); linker Arm (joint → body); rechter Arm (joint → body); rechtes Bein (joint → body); linkes Bein (joint → body) |
| `openai/gpt-6-sol@none` | linkes Bein (joint → body); rechtes Bein (joint → body); rechter Arm (joint → body); linker Arm (joint → body); Kopf (joint → body); Krone (worn → Kopf) |
| `google/gemini-3.1-pro-preview@low` | Kopf (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); linker Arm (joint → body); rechter Arm (joint → body) |
| `meta/muse-ember-1.1:free@minimal` | linkes Bein (joint → body); rechtes Bein (joint → body); Kopf (joint → body); Krone (worn → Kopf); linker Arm (joint → body); rechter Arm (joint → body); Haare (worn → Kopf) |

**animals-in-enclosures #0, bunny**

| Model | Parts |
|---|---|
| `anthropic/claude-haiku-5.5@low` | linkes Ohr (joint → body); rechtes Ohr (joint → body); linke Pfote (joint → body); rechte Pfote (joint → body) |
| `google/gemini-3.8-flash@low` | linkes Ohr (joint → body); rechtes Ohr (joint → body); linke Pfote (joint → body); rechte Pfote (joint → body) |
| `google/gemini-3.8-flash` | linkes Ohr (joint → body); rechtes Ohr (joint → body); linke Pfote (joint → body); rechte Pfote (joint → body) |
| `google/gemini-3.1-flash-lite@low` | Linkes Ohr (joint → body); Rechtes Ohr (joint → body) |
| `qwen/qwen3.8-flash@low` | Schild (held → body); linkes Ohr (joint → body); rechtes Ohr (joint → body); linker Arm (joint → body); rechter Arm (joint → body) |
| `openai/gpt-6-luna@low` | linkes Ohr (joint → body); rechtes Ohr (joint → body); linke Pfote (joint → body); rechte Pfote (joint → body) |
| `meta/muse-ember@minimal` | linkes Ohr (joint → body); rechtes Ohr (joint → body); linke Vorderpfote (joint → body); rechte Vorderpfote (joint → body) |
| `google/gemma-4-31b-it` | linkes Ohr (joint → body); rechtes Ohr (joint → body); linker Fuß (joint → body); rechter Fuß (joint → body) |
| `z-ai/glm-5.3-flash@low` | linkes Ohr (joint → body); rechtes Ohr (joint → body); linke Pfote (joint → body); rechte Pfote (joint → body) |
| `mistralai/mistral-small-2603` | linkes Ohr (joint → body); rechtes Ohr (joint → body); linker Arm (joint → body); rechter Arm (joint → body); Stock (held → rechter Arm) |
| `deepseek/deepseek-v4-flash-vision-exp@none` | linkes Ohr (joint → body); rechtes Ohr (joint → body) |
| `qwen/qwen3-vl-235b-a22b-instruct` | linkes Ohr (joint → body); rechtes Ohr (joint → body); linker Arm (joint → body); rechter Arm (joint → body) |
| `anthropic/claude-sonnet-5.5@low` | linkes Ohr (joint → body); rechtes Ohr (joint → body); linke Pfote (joint → body); rechte Pfote (joint → body) |
| `openai/gpt-6-sol@none` | Kopf (joint → body); linkes Ohr (joint → Kopf); rechtes Ohr (joint → Kopf); linke Pfote (joint → body); rechte Pfote (joint → body) |
| `google/gemini-3.1-pro-preview@low` | linkes Ohr (joint → body); rechtes Ohr (joint → body); linke Pfote (joint → body); rechte Pfote (joint → body) |
| `meta/muse-ember-1.1:free@minimal` | Kopf (joint → body); Ohr rechts (joint → Kopf); Ohr links (joint → Kopf); Pfote links (joint → body); Pfote rechts (joint → body) |

**animals-in-enclosures #1, frog**

| Model | Parts |
|---|---|
| `anthropic/claude-haiku-5.5@low` | linkes Bein (joint → body); rechtes Bein (joint → body) |
| `google/gemini-3.8-flash@low` | Kopf (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `google/gemini-3.8-flash` | Kopf (joint → body); Rechtes Hinterbein (joint → body); Rechtes Vorderbein (joint → body); Linkes Vorderbein (joint → body); Linkes Hinterbein (joint → body) |
| `google/gemini-3.1-flash-lite@low` | Linker Arm (joint → body); Rechter Arm (joint → body) |
| `qwen/qwen3.8-flash@low` | Kopf (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `openai/gpt-6-luna@low` | rechtes Bein (joint → body); linkes Bein (joint → body); linker Arm (joint → body); rechter Arm (joint → body) |
| `meta/muse-ember@minimal` | Kopf (joint → body); linker Arm (joint → body); rechter Arm (joint → body); linker Fuß (joint → body); rechter Fuß (joint → body) |
| `google/gemma-4-31b-it` | (none) |
| `z-ai/glm-5.3-flash@low` | Kopf (joint → body) |
| `mistralai/mistral-small-2603` | linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `deepseek/deepseek-v4-flash-vision-exp@none` | linker Arm (joint → body); rechter Arm (joint → body) |
| `qwen/qwen3-vl-235b-a22b-instruct` | linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); Kopf (joint → body) |
| `anthropic/claude-sonnet-5.5@low` | linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `openai/gpt-6-sol@none` | linkes Bein (joint → body); rechtes Bein (joint → body); Kopf (joint → body); linker Arm (joint → body); rechter Arm (joint → body) |
| `google/gemini-3.1-pro-preview@low` | Kopf (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); rechter Arm (joint → body); linker Arm (joint → body) |
| `meta/muse-ember-1.1:free@minimal` | Kopf (joint → body); linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |

**animals-in-enclosures #2, owl**

| Model | Parts |
|---|---|
| `anthropic/claude-haiku-5.5@low` | Kopf (joint → body); linkes Ohr (fixed → Kopf); rechtes Ohr (fixed → Kopf) |
| `google/gemini-3.8-flash@low` | Kopf (joint → body); Linker Fuß (joint → body); Rechter Fuß (joint → body) |
| `google/gemini-3.8-flash` | Kopf (joint → body); Linker Flügel (joint → body); Rechter Flügel (joint → body); Rechter Fuß (joint → body); Linker Fuß (joint → body) |
| `google/gemini-3.1-flash-lite@low` | linker Flügel (joint → body); rechter Flügel (joint → body) |
| `qwen/qwen3.8-flash@low` | Kopf (joint → body); linkes Ohr (fixed → Kopf); rechtes Ohr (fixed → Kopf); linker Flügel (joint → body); rechter Flügel (joint → body); linker Fuß (joint → body); rechter Fuß (joint → body) |
| `openai/gpt-6-luna@low` | linker Flügel (joint → body); rechter Flügel (joint → body); linker Fuß (joint → body); rechter Fuß (joint → body) |
| `meta/muse-ember@minimal` | Kopf (joint → body); linker Fuß (joint → body); rechter Fuß (joint → body) |
| `google/gemma-4-31b-it` | Kopf (joint → body); linker Flügel (joint → body); rechter Flügel (joint → body); linker Fuß (joint → body); rechter Fuß (joint → body) |
| `z-ai/glm-5.3-flash@low` | linkes Ohr (joint → body); rechtes Ohr (joint → body); linker Flügel (joint → body); rechter Flügel (joint → body); linker Fuß (joint → body); rechter Fuß (joint → body) |
| `mistralai/mistral-small-2603` | Kopf (joint → body); linker Flügel (joint → Kopf); rechter Flügel (joint → Kopf); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `deepseek/deepseek-v4-flash-vision-exp@none` | linker Flügel (joint → body); rechter Flügel (joint → body); linker Fuß (joint → body); rechter Fuß (joint → body) |
| `qwen/qwen3-vl-235b-a22b-instruct` | Kopf (joint → body); linker Flügel (joint → body); rechter Flügel (joint → body); linker Fuß (joint → body); rechter Fuß (joint → body) |
| `anthropic/claude-sonnet-5.5@low` | linkes Ohr (joint → body); rechtes Ohr (joint → body); linker Fuß (joint → body); rechter Fuß (joint → body) |
| `openai/gpt-6-sol@none` | linker Flügel (joint → body); rechter Flügel (joint → body); Kopf (joint → body); linker Fuß (joint → body); rechter Fuß (joint → body); linkes Ohr (joint → Kopf); rechtes Ohr (joint → Kopf) |
| `google/gemini-3.1-pro-preview@low` | Kopf (joint → body); linker Fuß (joint → body); rechter Fuß (joint → body); linker Flügel (joint → body); rechter Flügel (joint → body) |
| `meta/muse-ember-1.1:free@minimal` | Kopf (joint → body); linker Arm (joint → body); rechter Arm (joint → body); linker Fuß (joint → body); rechter Fuß (joint → body) |

**animals-in-enclosures #3, red bird left**

| Model | Parts |
|---|---|
| `anthropic/claude-haiku-5.5@low` | Federbusch (fixed → body) |
| `google/gemini-3.8-flash@low` | Kamm (joint → body); Linkes Bein (joint → body); Rechtes Bein (joint → body); Linker Flügel (joint → body); Rechter Flügel (joint → body) |
| `google/gemini-3.8-flash` | Kamm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); rechter Flügel (joint → body); linker Flügel (joint → body) |
| `google/gemini-3.1-flash-lite@low` | Krone (worn → body); Linker Flügel (joint → body); Rechter Flügel (joint → body); Linkes Bein (joint → body); Rechtes Bein (joint → body) |
| `qwen/qwen3.8-flash@low` | Krone (worn → body); rechtes Bein (joint → body); linkes Bein (joint → body); linker Flügel (joint → body) |
| `openai/gpt-6-luna@low` | linkes Bein (joint → body); rechtes Bein (joint → body) |
| `meta/muse-ember@minimal` | linker Flügel (joint → body); rechter Flügel (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); Schopf (fixed → body) |
| `google/gemma-4-31b-it` | Kamm (fixed → body); linkes Bein (joint → body); rechtes Bein (joint → body); linker Flügel (joint → body); rechter Flügel (joint → body) |
| `z-ai/glm-5.3-flash@low` | Haarschopf (fixed → body); linker Flügel (joint → body); rechter Flügel (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `mistralai/mistral-small-2603` | Kopf (joint → body); linker Flügel (joint → body); rechter Flügel (joint → body); Schwanz (joint → body) |
| `deepseek/deepseek-v4-flash-vision-exp@none` | Federbüschel (fixed → body); linkes Bein (joint → body); rechtes Bein (joint → body); linker Flügel (joint → body); rechter Flügel (joint → body) |
| `qwen/qwen3-vl-235b-a22b-instruct` | Kopf (joint → body); rechter Flügel (joint → body); linker Flügel (joint → body); rechtes Bein (joint → body); linkes Bein (joint → body); Kamm (fixed → Kopf) |
| `anthropic/claude-sonnet-5.5@low` | Kamm (fixed → body); linker Fuß (joint → body); rechter Fuß (joint → body) |
| `openai/gpt-6-sol@none` | Kopf (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); linker Flügel (joint → body); rechter Flügel (joint → body); Federn oben (fixed → Kopf) |
| `google/gemini-3.1-pro-preview@low` | linker Flügel (joint → body); rechter Flügel (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); Kamm (fixed → body) |
| `meta/muse-ember-1.1:free@minimal` | linker Flügel (joint → body); rechtes Bein (joint → body); linkes Bein (joint → body); rechter Flügel (joint → body); Federbüschel (fixed → body) |

**animals-in-enclosures #4, red bird right**

| Model | Parts |
|---|---|
| `anthropic/claude-haiku-5.5@low` | (none) |
| `google/gemini-3.8-flash@low` | Kamm (fixed → body); linker Flügel (joint → body); rechter Flügel (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `google/gemini-3.8-flash` | Linker Flügel (joint → body); Rechter Flügel (joint → body); Kamm (fixed → body); Linkes Bein (joint → body); Rechtes Bein (joint → body) |
| `google/gemini-3.1-flash-lite@low` | Krone (worn → body); rechter Flügel (joint → body); linker Flügel (joint → body); rechter Fuß (joint → body); linker Fuß (joint → body) |
| `qwen/qwen3.8-flash@low` | Krone (worn → body); linker Flügel (joint → body); rechter Flügel (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `openai/gpt-6-luna@low` | linker Flügel (joint → body); rechter Flügel (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `meta/muse-ember@minimal` | Kopf (joint → body); linker Flügel (joint → body); rechter Flügel (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); Krone (worn → Kopf) |
| `google/gemma-4-31b-it` | Kopfschmuck (fixed → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `z-ai/glm-5.3-flash@low` | Haarschopf (worn → body); Schnabel (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `mistralai/mistral-small-2603` | Kopf (joint → body); linker Flügel (joint → body); rechter Flügel (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); Schnabel (fixed → Kopf); Federhaube (fixed → Kopf) |
| `deepseek/deepseek-v4-flash-vision-exp@none` | Bein links (joint → body); Bein rechts (joint → body); Federbüschel (fixed → body) |
| `qwen/qwen3-vl-235b-a22b-instruct` | Kopf (joint → body); linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); Krone (worn → Kopf) |
| `anthropic/claude-sonnet-5.5@low` | Haube (worn → body); linker Flügel (joint → body); rechter Flügel (joint → body); Füße (joint → body) |
| `openai/gpt-6-sol@none` | Kopf (joint → body); linker Fuß (joint → body); rechter Fuß (joint → body); linker Flügel (joint → body); rechter Flügel (joint → body) |
| `google/gemini-3.1-pro-preview@low` | Kamm (fixed → body); linker Flügel (joint → body); rechter Flügel (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `meta/muse-ember-1.1:free@minimal` | linkes Bein (joint → body); rechtes Bein (joint → body); Krone (worn → body) |

**girl-in-her-room #0, girl**

| Model | Parts |
|---|---|
| `anthropic/claude-haiku-5.5@low` | linkes Bein (joint → body); rechtes Bein (joint → body); linker Arm (joint → body); rechter Arm (joint → body); Handy (held → rechter Arm); linke Haarschleife (worn → body); rechte Haarschleife (worn → body) |
| `google/gemini-3.8-flash@low` | Kopf (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); rechter Arm mit Flasche (joint → body); linker Arm (joint → body) |
| `google/gemini-3.8-flash` | Kopf (joint → body); Linkes Bein (joint → body); Rechter Arm (joint → body); Rechtes Bein (joint → body); Linker Arm (joint → body); Gegenstand in der Hand (held → Rechter Arm) |
| `google/gemini-3.1-flash-lite@low` | Kopf (joint → body); Rechter Arm (joint → body); Linker Arm (joint → body); Gegenstand (held → Linker Arm) |
| `qwen/qwen3.8-flash@low` | AiProviderUnavailable |
| `openai/gpt-6-luna@low` | Kopf mit Haaren (joint → body); Linkes Bein (joint → body); Rechtes Bein (joint → body); Linker Arm (joint → body); Rechter Arm (joint → body); Gehaltener Gegenstand (held → Rechter Arm) |
| `meta/muse-ember@minimal` | linkes Bein (joint → body); rechtes Bein (joint → body); Kopf (joint → body); linker Arm (joint → body); rechter Arm (joint → body); Flasche (held → rechter Arm) |
| `google/gemma-4-31b-it` | rechter Arm (joint → body); linker Arm (joint → body); rechtes Bein (joint → body); linkes Bein (joint → body); Gegenstand (held → linker Arm) |
| `z-ai/glm-5.3-flash@low` | linker Arm (joint → body); rechter Arm (joint → body); linke Haare (Zopf) (fixed → body); rechte Haare (Zopf) (fixed → body); Wunderkerze / Objekt (held → linker Arm); linker Fuß / Schuh (joint → body); rechter Fuß / Schuh (joint → body) |
| `mistralai/mistral-small-2603` | Kopf (joint → body); linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `deepseek/deepseek-v4-flash-vision-exp@none` | linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); Kopf (joint → body); Stab (held → rechter Arm) |
| `qwen/qwen3-vl-235b-a22b-instruct` | linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); Kopf (joint → body); Haarspangen (worn → Kopf); Schuhe (worn → body); gehaltene Figur (held → linker Arm) |
| `anthropic/claude-sonnet-5.5@low` | linkes Haar (worn → body); rechtes Haar (worn → body); linkes Bein (joint → body); rechtes Bein (joint → body); rechter Arm (joint → body); linker Arm (joint → body); kleines Handgerät (held → rechter Arm) |
| `openai/gpt-6-sol@none` | Kopf (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); rechter Arm (joint → body); linker Arm (joint → body); Gegenstand in der Hand (held → rechter Arm) |
| `google/gemini-3.1-pro-preview@low` | Kopf (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); linker Arm (joint → body); rechter Arm (joint → body) |
| `meta/muse-ember-1.1:free@minimal` | Kopf (joint → body); Rechter Arm (joint → body); Linker Arm (joint → body); Rechtes Bein (joint → body); Linkes Bein (joint → body); Gegenstand in der Hand (held → Linker Arm); Schleife links oben (worn → Kopf); Schleife rechts oben (worn → Kopf) |

## Errors
- `qwen/qwen3.8-flash@low` (6×): AiProviderUnavailable
- `deepseek/deepseek-v4-flash-vision-exp@none` (6×): AiRateLimited · HTTP 429 · Provider returned error · provider DeepInfra · provider says: deepseek/deepseek-v4-flash-vision-exp is temporarily rate-limited upstream. Please retry shortly, or add your own provider key to use your own limits: https://openrouter.ai/workspaces/default/byok
- `qwen/qwen3-vl-235b-a22b-instruct` (1×): AiOffline
- `google/gemma-4-31b-it:free` (1×): AiModelUnsupported · HTTP 404 · No endpoints found that can handle the requested parameters. To learn more about provider routing, visit: https://openrouter.ai/docs/guides/routing/provider-selection
- `google/gemma-4-26b-a4b-it:free` (1×): AiModelUnsupported · HTTP 404 · No endpoints found that can handle the requested parameters. To learn more about provider routing, visit: https://openrouter.ai/docs/guides/routing/provider-selection
- `nvidia/nemotron-3.5-super-vl:free` (1×): AiModelUnsupported · HTTP 404 · No endpoints found matching your data policy (Free model training). Configure: https://openrouter.ai/settings/privacy

## Appendix: per photo

### family-on-meadow-sideways
Expected: actors tallest person, person in blue, middle person, second smallest, smallest; items sun (scenery), rainbow with cloud (scenery).

| Model | Actors @0.5 / @0.3 | Items @0.5 / @0.3 | Unmatched | Roles | Time | Cost |
|---|---|---|---|---|---|---|
| `anthropic/claude-haiku-5.5@low` | 5 / 5 of 5 | 2 / 2 of 2 | 0 of 7 | 7/7 | 6.7 s | $0.0012 |
| `google/gemini-3.8-flash@low` | 4 / 4 of 5 | 2 / 2 of 2 | 1 of 7 | 6/6 | 11.9 s | $0.0084 |
| `google/gemini-3.8-flash` | 5 / 5 of 5 | 2 / 2 of 2 | 0 of 7 | 7/7 | 13.7 s | $0.0101 |
| `google/gemini-3.1-flash-lite@low` | 5 / 5 of 5 | 2 / 2 of 2 | 0 of 7 | 7/7 | 8.7 s | $0.0057 |
| `qwen/qwen3.8-flash@low` | 5 / 5 of 5 | 2 / 2 of 2 | 1 of 8 | 7/7 | 73.3 s | $0.0033 |
| `openai/gpt-6-luna@low` | 5 / 5 of 5 | 2 / 2 of 2 | 0 of 7 | 7/7 | 7.0 s | $0.0007 |
| `meta/muse-ember@minimal` | 5 / 5 of 5 | 2 / 2 of 2 | 0 of 7 | 7/7 | 5.1 s | $0.0010 |
| `google/gemma-4-31b-it` | 5 / 5 of 5 | 1 / 2 of 2 | 0 of 7 | 7/7 | 14.5 s | $0.0006 |
| `z-ai/glm-5.3-flash@low` | 5 / 5 of 5 | 2 / 2 of 2 | 1 of 8 | 7/7 | 8.4 s | $0.0011 |
| `mistralai/mistral-small-2603` | 0 / 3 of 5 | 0 / 0 of 2 | 4 of 7 | 2/3 | 7.2 s | $0.0011 |
| `deepseek/deepseek-v4-flash-vision-exp@none` | 1 / 2 of 5 | 1 / 2 of 2 | 5 of 9 | 4/4 | 17.2 s | $0.0012 |
| `qwen/qwen3-vl-235b-a22b-instruct` | 5 / 5 of 5 | 2 / 2 of 2 | 0 of 7 | 7/7 | 37.2 s | $0.0036 |
| `anthropic/claude-sonnet-5.5@low` | 5 / 5 of 5 | 2 / 2 of 2 | 0 of 7 | 7/7 | 9.2 s | $0.0242 |
| `openai/gpt-6-sol@none` | 5 / 5 of 5 | 2 / 2 of 2 | 0 of 7 | 7/7 | 7.4 s | $0.0124 |
| `google/gemini-3.1-pro-preview@low` | 5 / 5 of 5 | 2 / 2 of 2 | 0 of 7 | 7/7 | 13.8 s | $0.0253 |
| `meta/muse-ember-1.1:free@minimal` | 5 / 5 of 5 | 2 / 2 of 2 | 0 of 7 | 7/7 | 5.3 s | $0.0000 |

| Model | Title · stage set · setting | Summary | Drawing tags |
|---|---|---|---|
| `anthropic/claude-haiku-5.5@low` | Kinder auf der Wiese · Sonniger Tag auf der Wiese · eine sonnige Wiese unter einem Regenbogen | Mehrere Kinder stehen nebeneinander auf einer grünen Wiese. Oben scheint eine große gelbe Sonne und ein Regenbogen ist zu sehen. | mood:fröhlich, theme:Freundschaft, theme:Familie, setting:Wiese, technique:Buntstift, technique:Filzstift |
| `google/gemini-3.8-flash@low` | Familie im Sonnenschein · Auf dem bunten Sonnenhügel · Auf einem sonnigen Hügel unter einem kleinen Regenbogen | Eine Familie mit Eltern und drei Kindern steht draußen nebeneinander. Am Himmel strahlen eine große Sonne und ein bunter kleiner Regenbogen. | style:naiv, style:bunt, mood:fröhlich, mood:sonnig, mood:harmonisch, theme:Familie, theme:Draußen, theme:Freude, setting:Wiese, setting:Himmel, technique:Buntstift |
| `google/gemini-3.8-flash` | Familie unter der Sonne · Familienausflug auf dem grünen Hügel · ein sonniger grüner Hügel unter Regenbogen und Sommersonne | Eine fünfköpfige Familie steht nebeneinander auf einem Hügel. Am Himmel scheinen eine große gelbe Sonne und ein kleiner Regenbogen. | style:bunt, style:naiv, mood:fröhlich, mood:geborgen, mood:sonnig, theme:familie, theme:natur, theme:ausflug, setting:wiese, setting:draussen, setting:hügel, technique:buntstift |
| `google/gemini-3.1-flash-lite@low` | Familientag · Eine Familie auf der Wiese · Eine grüne Wiese unter einer strahlenden Sonne und einem Regenbogen. | Eine Zeichnung, die fünf Familienmitglieder zeigt, die nebeneinander stehen. Über ihnen strahlt die Sonne und ein kleiner Regenbogen ist zu sehen. | style:Strichzeichnung, mood:fröhlich, mood:sonnig, theme:Familie, theme:Freundschaft, setting:Wiese, technique:Buntstift |
| `qwen/qwen3.8-flash@low` | Kinder auf dem Hügel · Die Kinder auf dem Hügel · auf einem grünen Hügel unter Sonne und Regenbogen | Fünf Kinder stehen in einer Reihe auf einem Hügel. Über ihnen leuchten eine große Sonne und ein kleiner Regenbogen in einer Wolke. | style:kindlich, style:einfach, style:strichartig, mood:fröhlich, mood:heiter, theme:Kinder, theme:Freundschaft, setting:Hügel, setting:Wiese, technique:Buntstift, technique:Filzstift |
| `openai/gpt-6-luna@low` | Menschen unter der Sonne · Ein sonniger Platz · Draußen unter einer großen Sonne | Fünf gezeichnete Personen stehen oder sitzen unter einer Sonne. Oben ist auch eine Wolkenform mit bunten Bögen zu sehen. | style:Kinderzeichnung, mood:freundlich, theme:Menschen, theme:Sonne, setting:draußen, technique:Buntstift, technique:Bleistift |
| `meta/muse-ember@minimal` | Familie unter Sonne und Regenbogen · Familie draußen im Sonnenschein · im Grünen draußen unter Sonne und Regenbogen | Fünf lächelnde Menschen stehen nebeneinander auf einem grünen Hügel. Rechts oben scheint eine große gelbe Sonne, links oben leuchten ein Regenbogen und eine Wolke. | style:scribbelig, mood:fröhlich, mood:freundlich, theme:Familie, theme:Freundschaft, setting:Wiese, setting:draußen, technique:Buntstift, technique:Bleistift |
| `google/gemma-4-31b-it` | Die glückliche Familie · Ein sonniger Tag auf der Wiese · eine grüne Wiese unter einem bunten Regenbogen und einer strahlenden Sonne | Ein Bild einer Familie mit fünf Personen, die unter einer Sonne und einem Regenbogen auf einer grünen Fläche stehen. | style:kindlich, mood:fröhlich, theme:Familie, theme:Zusammengehörigkeit, setting:Wiese, technique:Buntstift |
| `z-ai/glm-5.3-flash@low` | Familie auf der grünen Wiese · Die glückliche Familie im Sonnenschein · eine grüne Wiese unter Sonne und Regenbogen | Fünf Personen stehen nebeneinander auf einer gewölbten, grün angemalten Wiese. Am Himmel scheinen die Sonne und ein Regenbogen mit einer Wolke. | style:kindlich, style:verspielt, mood:fröhlich, mood:warm, theme:Familie, theme:Zusammenhalt, setting:Wiese, setting:Himmel, technique:Buntstift, technique:Filzstift |
| `mistralai/mistral-small-2603` | Anna reitet mit Bello zum Haus · Annas Ausritt · eine Landstraße mit einem Haus und einem Baum | Ein Mädchen reitet auf einem Pferd durch eine grüne Landschaft. Ein Hund läuft nebenher. Am Wegesrand steht ein Haus und ein großer Baum. | style:kindlich, style:einfach, mood:fröhlich, mood:entspannt, theme:Abenteuer, theme:Freundschaft, setting:Landschaft, setting:Weg, technique:Buntstift |
| `deepseek/deepseek-v4-flash-vision-exp@none` | Familie auf dem Hügel · Familie auf dem Sonnenhügel · Ein grüner Hügel unter der Sonne und einem Regenbogen. | Eine Familie steht zusammen auf einem grünen Hügel. Oben leuchten die Sonne und ein Regenbogen. Alle Lächeln und schauen nach vorne. | style:kindlich, mood:fröhlich, theme:Familie, setting:Hügel, technique:Buntstift |
| `qwen/qwen3-vl-235b-a22b-instruct` | Freunde im Regenbogenland · Die Regenbogenfreunde · auf einer grünen Wiese unter einem Regenbogen und einer strahlenden Sonne | Eine Gruppe von fünf Kindern steht nebeneinander auf einer grünen Wiese. Über ihnen leuchtet eine große Sonne und ein Regenbogen in einer Wolke. Der Hintergrund ist mit blauen Linien bemalt, die Regen oder Bäume darstellen könnten. | style:kindlich, style:bunt, mood:fröhlich, mood:friedlich, theme:freundschaft, theme:kinder, theme:wetter, setting:wiese, setting:himmel, technique:buntstift |
| `anthropic/claude-sonnet-5.5@low` | Familie auf der Wiese · Ein Tag auf dem Hügel · eine grüne Wiese unter Sonne und Regenbogen | Fünf Figuren stehen nebeneinander auf einem grünen Hügel. Oben scheinen eine Sonne und ein Regenbogen. | style:kritzelig, mood:fröhlich, theme:Familie, theme:Freundschaft, setting:Wiese, setting:Hügel, technique:Buntstift |
| `openai/gpt-6-sol@none` | Fünf Personen unter der Sonne · Unter Sonne und Regenbogen · Draußen unter einer Sonne und einem Regenbogen. | Fünf Personen stehen nebeneinander. Darüber sind ein kleiner Regenbogen mit Wolken und eine große gelbe Sonne zu sehen. | style:bunt, style:skizzenhaft, mood:heiter, theme:Personen, theme:Sonne, theme:Regenbogen, setting:draußen, technique:Buntstift, technique:Bleistift |
| `google/gemini-3.1-pro-preview@low` | Familienausflug im Sonnenschein · Eine grüne Wiese · auf einer weiten, grünen Wiese unter einem blauen Himmel | Eine fünfköpfige Familie steht fröhlich zusammen auf einer Wiese. Oben am Himmel strahlt eine große Sonne und es gibt einen kleinen Regenbogen. | style:Kinderzeichnung, mood:fröhlich, mood:harmonisch, theme:Familie, theme:Ausflug, theme:Natur, setting:Wiese, setting:Draußen, technique:Buntstift, technique:Bleistift |
| `meta/muse-ember-1.1:free@minimal` | Fünf Mädchen unter der Sonne · Fünf Mädchen auf der Wiese · auf einer Wiese unter Sonne und Regenbogen | Fünf lächelnde Mädchen stehen nebeneinander auf einer grünen Fläche. Über ihnen scheinen eine große Sonne und ein kleiner Regenbogen mit Wolke. | style:scribbly, mood:cheerlich, theme:Familie, theme:Freundschaft, setting:Wiese, setting:draußen, technique:Buntstift, technique:Bleistift |

Figures per model: what · name · role · size · view · matched target (IoU) · tags · extras (what the parser could not map, as written)

- `anthropic/claude-haiku-5.5@low`:
  - Frau mit Pferdeschwanz in rotem Kleid · – · actor · medium · front · tallest person (0.85) · kind:person, mood:fröhlich, character:freundlich, pose:stehend
  - Person in blauem Shirt · – · actor · medium · front · person in blue (0.82) · kind:person, mood:fröhlich, pose:stehend
  - Mädchen mit Zöpfen in grauem Kleid · – · actor · medium · front · middle person (0.85) · kind:person, mood:fröhlich, pose:stehend
  - kleines Mädchen in rosa Kleid · – · actor · small · front · second smallest (0.71) · kind:person, mood:fröhlich, pose:stehend
  - kleinstes Mädchen in rosa Kleid · – · actor · small · front · smallest (0.55) · kind:person, mood:fröhlich, pose:stehend
  - gelbe Sonne · die Sonne · fixed · huge · none · sun (0.96) · kind:Himmelskörper, form:rund, form:strahlenförmig, mood:fröhlich
  - Regenbogen · der Regenbogen · fixed · huge · none · rainbow with cloud (0.98) · kind:Himmelserscheinung, form:bogenförmig, mood:fröhlich
- `google/gemini-3.8-flash@low`:
  - Sonne · Lachende Sonne · fixed · huge · front · sun (0.96) · kind:Himmelskörper, kind:Sonne, form:rund, form:strahlenförmig, mood:fröhlich, mood:hell, character:freundlich
  - Regenbogen mit Wolke · Bunter Regenbogen · fixed · large · front · rainbow with cloud (0.90) · kind:Wetter, kind:Regenbogen, kind:Wolke, form:gebogen, mood:bunt, mood:fröhlich
  - Person im roten Kleid · Mama · actor · large · front · no match · kind:person, kind:Erwachsene, form:aufrecht, mood:fröhlich, character:herzlich, pose:stehend · extras: `{"box":[0.27,0.147,0.198,0.627]}`
  - Person im blauen Oberteil · Papa · actor · large · front · person in blue (0.91) · kind:person, kind:Erwachsener, form:aufrecht, mood:fröhlich, character:gemütlich, pose:stehend
  - Kind mit Zopf · Große Schwester · actor · medium · front · middle person (0.86) · kind:person, kind:Kind, kind:Mädchen, form:aufrecht, mood:fröhlich, character:munter, pose:stehend
  - Kind im lila Kleid · Kleine Schwester · actor · medium · front · second smallest (0.70) · kind:person, kind:Kind, kind:Mädchen, form:aufrecht, mood:fröhlich, character:lieb, pose:stehend
  - Kleines Kind · Jüngste Schwester · actor · small · front · smallest (0.75) · kind:person, kind:Kind, kind:Mädchen, form:aufrecht, mood:fröhlich, character:neugierig, pose:stehend
- `google/gemini-3.8-flash`:
  - Sonne mit Strahlen · Liebe Sonne · fixed · huge · none · sun (0.96) · kind:himmelsobjekt, kind:sonne, form:rund, form:sternförmig, mood:fröhlich, mood:hell
  - Frau im Kleid · Mama · actor · medium · front · tallest person (0.91) · kind:person, kind:frau, form:aufrecht, mood:fröhlich, character:herzlich, pose:stehend
  - Mann im blauen T-Shirt · Papa · actor · medium · front · person in blue (0.92) · kind:person, kind:mann, form:aufrecht, mood:fröhlich, character:freundlich, pose:stehend
  - Großes Mädchen · Große Schwester · actor · medium · front · middle person (0.85) · kind:person, kind:kind, kind:mädchen, form:aufrecht, mood:fröhlich, character:aufgeweckt, pose:stehend
  - Mittleres Mädchen · Mittlere Schwester · actor · medium · front · second smallest (0.76) · kind:person, kind:kind, kind:mädchen, form:aufrecht, mood:fröhlich, character:lieb, pose:stehend
  - Kleines Mädchen · Kleine Schwester · actor · small · front · smallest (0.75) · kind:person, kind:kind, kind:mädchen, form:aufrecht, form:klein, mood:fröhlich, character:neugierig, pose:stehend
  - Regenbogen mit Wolke · Bunter Regenbogen · fixed · large · none · rainbow with cloud (0.86) · kind:wetter, kind:himmelsobjekt, form:gebogen, mood:bunt, mood:fröhlich
- `google/gemini-3.1-flash-lite@low`:
  - Frau oder Mädchen im Kleid · Die Große · actor · medium · front · tallest person (0.83) · kind:Person, form:lang, mood:freundlich, character:fröhlich, pose:stehend
  - Junge oder Mann mit blauem Oberteil · Der Junge · actor · medium · front · person in blue (0.80) · kind:Person, form:lang, mood:freundlich, character:fröhlich, pose:stehend
  - Mädchen oder Frau im Kleid · Die mittlere Schwester · actor · medium · front · middle person (0.85) · kind:Person, form:lang, mood:freundlich, character:fröhlich, pose:stehend
  - Kleines Mädchen · Das kleine Mädchen · actor · small · front · second smallest (0.65) · kind:Person, form:lang, mood:freundlich, character:fröhlich, pose:stehend
  - Kleines Mädchen · Die kleinste Schwester · actor · small · front · smallest (0.68) · kind:Person, form:lang, mood:freundlich, character:fröhlich, pose:stehend
  - Sonne · Die strahlende Sonne · fixed · huge · none · sun (0.85) · kind:Sonne, form:rund, mood:fröhlich
  - Regenbogen · Der bunte Regenbogen · fixed · large · none · rainbow with cloud (0.62) · kind:Wetter, form:bogenförmig, mood:fröhlich
- `qwen/qwen3.8-flash@low`:
  - Mädchen mit Pferdeschwanz · das große Mädchen · actor · medium · front · tallest person (0.89) · kind:Person, kind:Kind, kind:Mädchen, form:rund, form:eckig, mood:fröhlich, character:freundlich, pose:stehend
  - Kind mit blauem Oberteil · das Kind in Blau · actor · medium · front · person in blue (0.90) · kind:Person, kind:Kind, form:rund, form:eckig, mood:fröhlich, character:ruhig, pose:stehend
  - Mädchen mit grauem Kleid · die Freundin · actor · medium · front · middle person (0.91) · kind:Person, kind:Kind, kind:Mädchen, form:rund, form:eckig, mood:fröhlich, character:freundlich, pose:stehend
  - kleines Mädchen mit Zopf · die kleine Freundin · actor · small · front · second smallest (0.69) · kind:Person, kind:Kind, kind:Mädchen, form:rund, form:eckig, mood:fröhlich, character:neugierig, pose:stehend
  - kleines Mädchen im Kleid · das kleine Mädchen · actor · small · front · smallest (0.71) · kind:Person, kind:Kind, kind:Mädchen, form:rund, form:eckig, mood:fröhlich, character:schüchtern, pose:stehend
  - Sonne mit Strahlen · die Sonne · fixed · huge · none · sun (0.96) · kind:Sonne, form:rund, form:spitz, mood:fröhlich, mood:warm
  - Regenbogen in Wolke · der Regenbogen · fixed · huge · none · no match · kind:Regenbogen, form:gebogen, mood:fröhlich, mood:bunt
  - Wolke · die Wolke · fixed · large · none · rainbow with cloud (0.57) · kind:Wolke, form:bauschig, mood:ruhig, mood:sanft
- `openai/gpt-6-luna@low`:
  - Person mit rotem Oberteil · – · actor · medium · front · tallest person (0.90) · kind:Person, form:eckig, pose:sitzend
  - Person mit blauem Oberteil · – · actor · medium · front · person in blue (0.88) · kind:Person, form:eckig, pose:stehend
  - Person mit gestreiftem Oberteil · – · actor · medium · front · middle person (0.85) · kind:Person, form:eckig, pose:stehend
  - Kleine Person mit Rock · – · actor · medium · front · second smallest (0.73) · kind:Person, form:eckig, pose:stehend
  - Kleine Person mit rotem Oberteil · – · actor · medium · front · smallest (0.63) · kind:Person, form:eckig, pose:stehend
  - Regenbogen auf einer Wolke · – · fixed · large · none · rainbow with cloud (0.89) · kind:Regenbogen, kind:Wolke, form:gebogen, form:wolkig
  - Sonne · – · fixed · huge · none · sun (0.92) · kind:Sonne, form:rund, form:strahlenförmig
- `meta/muse-ember@minimal`:
  - Mädchen mit Pferdeschwanz · das Mädchen links · actor · medium · front · tallest person (0.90) · kind:Person, kind:Mädchen, form:lang, mood:fröhlich, character:fröhlich, pose:stehend
  - Kind mit blauem Oberteil · der Junge im blauen Shirt · actor · medium · front · person in blue (0.91) · kind:Person, kind:Kind, form:lang, mood:fröhlich, character:fröhlich, pose:stehend
  - Mädchen mit Pferdeschwanz in der Mitte · das große Mädchen · actor · medium · front · middle person (0.74) · kind:Person, kind:Mädchen, form:lang, mood:fröhlich, character:fröhlich, pose:stehend
  - kleines Mädchen mit Pferdeschwanz · das kleine Mädchen · actor · medium · front · second smallest (0.62) · kind:Person, kind:Mädchen, form:lang, mood:fröhlich, character:fröhlich, pose:stehend
  - kleinstes Mädchen mit Pferdeschwanz · das kleinste Mädchen · actor · small · front · smallest (0.54) · kind:Person, kind:Mädchen, form:lang, mood:fröhlich, character:fröhlich, pose:stehend
  - gelbe Sonne mit Strahlen · die Sonne · fixed · huge · none · sun (0.89) · kind:Natur, kind:Sonne, form:rund, mood:fröhlich, mood:hell
  - Regenbogen über Wolke · der Regenbogen · fixed · large · none · rainbow with cloud (0.79) · kind:Natur, kind:Regenbogen, form:rund, mood:fröhlich, mood:hell
- `google/gemma-4-31b-it`:
  - Person mit Kleid · Mama · actor · medium · side 0° · tallest person (0.77) · kind:Person, kind:Frau, form:lang, mood:fröhlich, character:lieb, pose:stehend
  - Person mit blauem Shirt · Papa · actor · medium · front · person in blue (0.84) · kind:Person, kind:Mann, form:lang, mood:ruhig, character:stark, pose:stehend
  - Person mit gestreiftem Shirt · Großes Kind · actor · medium · front · middle person (0.80) · kind:Person, kind:Kind, form:lang, mood:fröhlich, character:neugierig, pose:stehend
  - Person mit rosa Kleid · Mittleres Kind · actor · medium · front · second smallest (0.60) · kind:Person, kind:Kind, form:lang, mood:froh, character:verspielt, pose:stehend
  - Kleine Person mit rosa Kleid · Kleines Kind · actor · medium · front · smallest (0.54) · kind:Person, kind:Kind, form:lang, mood:froh, character:süß, pose:stehend
  - Sonne · Sonnenschein · fixed · huge · none · sun (0.95) · kind:Himmelsobjekt, kind:Sonne, form:rund, mood:fröhlich, pose:strahlend
  - Regenbogen · Regenbogen · fixed · large · none · rainbow with cloud (0.41) · kind:Wetterphänomen, kind:Regenbogen, form:gebogen, mood:magisch, pose:schwebend
- `z-ai/glm-5.3-flash@low`:
  - Mädchen im roten Kleid · Lena · actor · medium · front · tallest person (0.87) · kind:Person, kind:Mädchen, form:lang, mood:fröhlich, character:freudig, pose:stehend
  - Frau im blauen Shirt · Mama · actor · medium · front · person in blue (0.89) · kind:Person, kind:Frau, form:lang, mood:fröhlich, character:freundlich, pose:stehend
  - Person mit Zopf · Papa · actor · medium · front · middle person (0.88) · kind:Person, form:lang, mood:ruhig, pose:stehend
  - Mädchen im rosa Kleid · Mia · actor · medium · front · second smallest (0.74) · kind:Person, kind:Mädchen, form:lang, mood:fröhlich, character:freudig, pose:stehend
  - kleines Mädchen · Emma · actor · medium · front · smallest (0.79) · kind:Person, kind:Mädchen, form:lang, mood:fröhlich, character:freudig, pose:stehend
  - Regenbogen · Regenbogen · fixed · huge · none · rainbow with cloud (0.70) · kind:Regenbogen, form:bogenförmig, form:rund, mood:fröhlich
  - Wolke · Wolke · fixed · huge · none · no match · kind:Wolke, form:rund, mood:ruhig
  - Sonne · Sonne · fixed · huge · none · sun (0.94) · kind:Sonne, form:rund, form:strahlig, mood:fröhlich
- `mistralai/mistral-small-2603`:
  - Pferd mit Reiter · Pferd Lotte · actor · large · side 180° · tallest person (0.38) · kind:Tier, kind:Pferd, form:lang, mood:fröhlich, character:flink, pose:galoppierend
  - Mädchen mit Zöpfen · Anna · actor · medium · side 180° · person in blue (0.47) · kind:Person, kind:Kind, form:rund, mood:fröhlich, character:mutig, pose:sitzend
  - Hund · Bello · actor · small · side 180° · no match · kind:Tier, kind:Hund, form:lang, mood:fröhlich, character:verspielt, pose:laufend
  - Baum · großer Baum · fixed · large · side 180° · second smallest (0.31) · kind:Pflanze, kind:Baum, form:rund, mood:ruhig, pose:stehend
  - Wolke · Wolke · fixed · large · none · no match · kind:Natur, kind:Wolke, form:rund, mood:friedlich, pose:schwebend
  - Haus · kleines Haus · fixed · medium · side 180° · no match · kind:Gebäude, kind:Haus, form:rechteckig, mood:gemütlich, pose:stehend
  - Straße · Landstraße · fixed · large · none · no match · kind:Gebäude, kind:Straße, form:lang, mood:ruhig, pose:liegend
- `deepseek/deepseek-v4-flash-vision-exp@none`:
  - Mama mit Zopf · Mama · actor · medium · front · tallest person (0.52) · kind:person, kind:Mutter, form:aufrecht, mood:fröhlich, character:freundlich, pose:stehend
  - Papa mit blauem Hemd · Papa · actor · medium · front · person in blue (0.32) · kind:person, kind:Vater, form:aufrecht, mood:fröhlich, character:freundlich, pose:stehend
  - Kind mit Zopf · Schwester · actor · medium · front · no match · kind:person, kind:Mädchen, form:aufrecht, mood:fröhlich, character:neugierig, pose:stehend
  - Kleines Mädchen · Kleine · actor · small · front · no match · kind:person, kind:Mädchen, form:aufrecht, mood:fröhlich, character:verspielt, pose:stehend
  - Baby im Kleid · Baby · actor · tiny · front · no match · kind:person, kind:Baby, form:klein, mood:fröhlich, character:lieb, pose:stehend
  - Sonne mit Strahlen · Sonne · fixed · huge · front · sun (0.65) · kind:Sonne, kind:Himmel, form:rund, form:spitzig, mood:warm, pose:leuchtend
  - Regenbogen in Wolke · Regenbogen · fixed · large · none · rainbow with cloud (0.49) · kind:Regenbogen, kind:Wolke, form:bogenförmig, mood:fröhlich, pose:schwebend
  - Hügel · Hügel · fixed · huge · top 0° · no match · kind:Landschaft, kind:Hügel, form:gewölbt, mood:ruhig, pose:liegend
  - Grasbüschel · Gras · fixed · medium · front · no match · kind:Pflanze, kind:Gras, form:spitzig, mood:naturlich, pose:stehend
- `qwen/qwen3-vl-235b-a22b-instruct`:
  - Mädchen mit rotem Kleid · Lotte · actor · medium · front · tallest person (0.89) · kind:person, kind:mädchen, form:rund, form:einfach, mood:freundlich, mood:fröhlich, character:freundlich, character:glücklich, pose:stehend
  - Junge mit blauem Shirt · Max · actor · medium · front · person in blue (0.89) · kind:person, kind:junge, form:rund, form:einfach, mood:fröhlich, mood:ruhig, character:freundlich, character:lustig, pose:stehend
  - Mädchen mit Pferdeschwanz · Pia · actor · medium · front · middle person (0.72) · kind:person, kind:mädchen, form:rund, form:einfach, mood:freundlich, mood:fröhlich, character:freundlich, character:lebhaft, pose:stehend
  - Mädchen mit rosa Kleid · Lena · actor · medium · front · second smallest (0.57) · kind:person, kind:mädchen, form:rund, form:einfach, mood:freundlich, mood:fröhlich, character:freundlich, character:süß, pose:stehend
  - Mädchen mit grünem Kleid · Greta · actor · medium · front · smallest (0.74) · kind:person, kind:mädchen, form:rund, form:einfach, mood:freundlich, mood:fröhlich, character:freundlich, character:lebhaft, pose:stehend
  - Sonne mit Strahlen · Sonnenschein · fixed · huge · front · sun (0.89) · kind:sonne, kind:wetter, form:rund, form:strahlend, mood:fröhlich, mood:warm
  - Regenbogen in der Wolke · Bogen · fixed · large · front · rainbow with cloud (0.61) · kind:regenbogen, kind:wetter, form:bogenförmig, form:farbenfroh, mood:fröhlich, mood:magisch
- `anthropic/claude-sonnet-5.5@low`:
  - Frau mit Pferdeschwanz · – · actor · medium · front · tallest person (0.90) · kind:Person, form:lang, mood:fröhlich, character:freundlich, pose:stehend
  - Person im blauen Oberteil · – · actor · medium · front · person in blue (0.89) · kind:Person, form:lang, mood:fröhlich, character:freundlich, pose:stehend
  - Figur mit grauem Umhang · – · actor · medium · front · middle person (0.87) · kind:Person, form:eckig, mood:ruhig, character:mutig, pose:stehend
  - Mädchen im lila Kleid · – · actor · medium · front · second smallest (0.73) · kind:Person, kind:Kind, form:schmal, mood:fröhlich, character:freundlich, pose:stehend
  - kleines Mädchen · – · actor · medium · front · smallest (0.65) · kind:Person, kind:Kind, form:klein, mood:fröhlich, character:schüchtern, pose:stehend
  - Sonne · die Sonne · fixed · huge · none · sun (0.96) · kind:Sonne, form:rund, form:spitz, mood:fröhlich
  - Regenbogen mit Wolke · – · fixed · huge · none · rainbow with cloud (0.93) · kind:Regenbogen, kind:Wolke, form:gebogen, mood:fröhlich
- `openai/gpt-6-sol@none`:
  - Person im roten Kleid · – · actor · medium · front · tallest person (0.91) · kind:Person, mood:fröhlich, pose:stehend
  - Person im blauen Oberteil · – · actor · medium · front · person in blue (0.91) · kind:Person, mood:fröhlich, pose:stehend
  - Person im grauen Kleid · – · actor · medium · front · middle person (0.86) · kind:Person, mood:fröhlich, pose:stehend
  - kleine Person im rosa Kleid · – · actor · medium · front · second smallest (0.77) · kind:Person, mood:ruhig, pose:stehend
  - kleine Person im rosa Kleid · – · actor · medium · front · smallest (0.69) · kind:Person, mood:ruhig, pose:stehend
  - Sonne · die Sonne · fixed · huge · none · sun (0.96) · kind:Sonne, form:rund, mood:heiter
  - Regenbogen mit Wolken · der Regenbogen · fixed · huge · none · rainbow with cloud (0.87) · kind:Regenbogen, kind:Wolken, form:gebogen, mood:heiter
- `google/gemini-3.1-pro-preview@low`:
  - Frau in rotem Kleid · Mama · actor · medium · front · tallest person (0.89) · kind:Mensch, kind:Frau, kind:Mutter, form:länglich, mood:fröhlich, character:freundlich, pose:stehend
  - Mann in blauem Shirt · Papa · actor · medium · front · person in blue (0.79) · kind:Mensch, kind:Mann, kind:Vater, form:länglich, mood:fröhlich, character:freundlich, pose:stehend
  - Mädchen in gestreiftem Kleid · Mädchen · actor · medium · front · middle person (0.86) · kind:Mensch, kind:Kind, kind:Mädchen, form:länglich, mood:fröhlich, character:freundlich, pose:stehend
  - Mädchen in lila Kleid · Mädchen · actor · small · front · second smallest (0.66) · kind:Mensch, kind:Kind, kind:Mädchen, form:länglich, mood:fröhlich, character:freundlich, pose:stehend
  - Mädchen in rotem Kleid · Mädchen · actor · small · front · smallest (0.68) · kind:Mensch, kind:Kind, kind:Mädchen, form:länglich, mood:fröhlich, character:freundlich, pose:stehend
  - Sonne · Sonne · fixed · huge · front · sun (0.91) · kind:Natur, kind:Himmelskörper, kind:Sonne, form:rund, form:sternförmig, mood:fröhlich, mood:warm
  - Regenbogen · Regenbogen · fixed · large · front · rainbow with cloud (0.70) · kind:Natur, kind:Wetter, kind:Regenbogen, form:gebogen, mood:fröhlich, mood:magisch
- `meta/muse-ember-1.1:free@minimal`:
  - Mädchen mit Pferdeschwanz und Kleid · die Große · actor · medium · front · tallest person (0.84) · kind:person, kind:Mädchen, form:lang, mood:cheerlich, character:fröhlich, pose:stehend
  - Person mit blauem Oberteil und Haarknoten · Blau · actor · medium · front · person in blue (0.93) · kind:person, form:lang, mood:cheerlich, character:fröhlich, pose:stehend
  - Mädchen mit hohem Pferdeschwanz · Pferdeschwanz · actor · medium · front · middle person (0.90) · kind:person, kind:Mädchen, form:lang, mood:cheerlich, character:fröhlich, pose:stehend
  - kleineres Mädchen mit Pferdeschwanz und Kleid · kleine Schwester · actor · medium · front · second smallest (0.64) · kind:person, kind:Mädchen, form:lang, mood:cheerlich, character:fröhlich, pose:stehend
  - kleinstes Mädchen mit Pferdeschwanz · die Kleinste · actor · small · front · smallest (0.73) · kind:person, kind:Mädchen, form:lang, mood:cheerlich, character:fröhlich, pose:stehend
  - Sonne mit langen Strahlen · die Sonne · fixed · huge · none · sun (0.94) · kind:Sonne, kind:Natur, form:rund, form:strahlend, mood:cheerlich
  - Regenbogen über Wolke · Regenbogen · fixed · large · none · rainbow with cloud (0.90) · kind:Regenbogen, kind:Wolke, kind:Natur, form:bogenförmig, form:rund, mood:cheerlich

### cat-by-tree-sideways
Expected: actors cat; items heart top (prop), heart left (prop), heart right (prop).

| Model | Actors @0.5 / @0.3 | Items @0.5 / @0.3 | Unmatched | Roles | Time | Cost |
|---|---|---|---|---|---|---|
| `anthropic/claude-haiku-5.5@low` | 1 / 1 of 1 | 0 / 0 of 3 | 2 of 3 | 1/1 | 5.6 s | $0.0009 |
| `google/gemini-3.8-flash@low` | 1 / 1 of 1 | 0 / 3 of 3 | 0 of 4 | 4/4 | 6.9 s | $0.0057 |
| `google/gemini-3.8-flash` | 1 / 1 of 1 | 0 / 0 of 3 | 0 of 1 | 1/1 | 11.3 s | $0.0075 |
| `google/gemini-3.1-flash-lite@low` | 1 / 1 of 1 | 0 / 0 of 3 | 0 of 1 | 1/1 | 3.1 s | $0.0017 |
| `qwen/qwen3.8-flash@low` | 1 / 1 of 1 | 0 / 2 of 3 | 1 of 4 | 3/3 | 43.7 s | $0.0021 |
| `openai/gpt-6-luna@low` | 1 / 1 of 1 | 0 / 2 of 3 | 1 of 4 | 3/3 | 4.8 s | $0.0004 |
| `meta/muse-ember@minimal` | 1 / 1 of 1 | 1 / 3 of 3 | 0 of 4 | 4/4 | 4.0 s | $0.0008 |
| `google/gemma-4-31b-it` | 1 / 1 of 1 | 0 / 3 of 3 | 0 of 4 | 4/4 | 4.2 s | $0.0004 |
| `z-ai/glm-5.3-flash@low` | 1 / 1 of 1 | 2 / 3 of 3 | 0 of 4 | 4/4 | 5.3 s | $0.0007 |
| `mistralai/mistral-small-2603` | 0 / 1 of 1 | 0 / 0 of 3 | 4 of 5 | 1/1 | 5.4 s | $0.0008 |
| `deepseek/deepseek-v4-flash-vision-exp@none` | 0 / 1 of 1 | 0 / 0 of 3 | 3 of 4 | 1/1 | 8.9 s | $0.0006 |
| `qwen/qwen3-vl-235b-a22b-instruct` | 1 / 1 of 1 | 0 / 0 of 3 | 0 of 1 | 1/1 | 11.0 s | $0.0012 |
| `anthropic/claude-sonnet-5.5@low` | 1 / 1 of 1 | 1 / 3 of 3 | 0 of 4 | 4/4 | 7.1 s | $0.0185 |
| `openai/gpt-6-sol@none` | 1 / 1 of 1 | 0 / 3 of 3 | 0 of 4 | 4/4 | 4.9 s | $0.0058 |
| `google/gemini-3.1-pro-preview@low` | 1 / 1 of 1 | 0 / 3 of 3 | 0 of 4 | 4/4 | 11.2 s | $0.0205 |
| `meta/muse-ember-1.1:free@minimal` | 1 / 1 of 1 | 1 / 3 of 3 | 0 of 4 | 4/4 | 3.6 s | $0.0000 |

| Model | Title · stage set · setting | Summary | Drawing tags |
|---|---|---|---|
| `anthropic/claude-haiku-5.5@low` | Die kleine gestreifte Katze · Mieze auf der grauen Wiese · ein ruhiger Platz mit einer süßen Katze | Eine gestreifte Katze mit großen Augen sitzt auf einer grauen Fläche. Drei rote Herzen schweben über ihr. Die Katze wirkt süß und freundlich. | style:Comic, mood:fröhlich, mood:lieb, theme:Freundschaft, theme:Tiere, setting:Boden, technique:Bleistift, technique:Buntstift |
| `google/gemini-3.8-flash@low` | Das kleine Tigerbaby · Beim kleinen Tiger · bei einem freundlichen kleinen Tiger | Ein süßes kleines Tigerbaby sitzt da und schaut mit großen Augen. Um seinen Kopf herum schweben drei kleine rote Herzen. | style:comic, mood:cheerful, mood:calm, theme:animals, technique:pencil, technique:coloured pencil |
| `google/gemini-3.8-flash` | Das kleine Tigerbaby · Bei Streifchen dem Tigerbaby · ein gemütlicher Platz für ein kleines Kätzchen | Ein gezeichnetes, niedliches Tigerbaby mit großen Augen sitzt aufmerksam da. Über seinem Kopf schweben kleine rote Herzchen. | style:Comic, mood:fröhlich, mood:herzlich, mood:sanft, theme:Tiere, theme:Liebe, theme:Niedlichkeit, setting:Zimmer, technique:Buntstift, technique:Bleistift |
| `google/gemini-3.1-flash-lite@low` | Der süße kleine Tiger · Die kleine Tigerwiese · Eine einfache Wiese, auf der ein kleiner Tiger spielt. | Ein freundlicher, kleiner Tiger sitzt auf dem Boden, umgeben von kleinen roten Herzen. Er blickt mit großen, neugierigen Augen nach vorne. | style:Comic, mood:fröhlich, mood:süß, theme:Tiere, theme:Liebe, technique:Buntstift |
| `qwen/qwen3.8-flash@low` | Katze mit Herzen · Das Kätzchen und die Herzen · Auf einem weißen Blatt, mit grauem Boden und drei roten Herzen. | Ein gezeichnetes Kätzchen sitzt auf einem grauen Strich. Um es herum schweben drei kleine rote Herzen. | style:kindlich, style:niedlich, style:schlicht, mood:sanft, mood:fröhlich, mood:lieb, theme:Liebe, theme:Tier, theme:Freundschaft, setting:Papier, setting:Boden, technique:Buntstift, technique:Bleistift |
| `openai/gpt-6-luna@low` | Katze mit roten Herzen · Miez und die roten Herzen · Auf einer freien Fläche bei drei roten Herzen | Eine Katze mit großen Augen sitzt auf einer grauen Fläche. Drei rote Herzen schweben um sie herum. | style:kindlich, style:Umrisszeichnung, mood:lieb, mood:fröhlich, theme:Tiere, theme:Liebe, setting:unbestimmter Ort, technique:Buntstift, technique:Bleistift |
| `meta/muse-ember@minimal` | Das liebe Kätzchen mit Herzen · Das liebe Kätzchen · ein leerer, heller Platz für ein liebes Kätzchen | Auf dem weißen Papier sitzt ein kleines, gestreiftes Kätzchen mit großen Augen und roten Bäckchen. Um seinen Kopf herum sind drei kleine rote Herzen. Unter ihm ist eine graue Fläche gezeichnet. | style:niedlich, style:einfach, mood:fröhlich, mood:liebevoll, mood:sanft, theme:Tiere, theme:Liebe, theme:Freundschaft, setting:drinnen, setting:weißer Hintergrund, technique:Bleistift, technique:Buntstift |
| `google/gemma-4-31b-it` | Das süße Kätzchen · Das Kätzchen-Reich · ein heller, weißer Ort voller Liebe | Ein Bild von einem kleinen, gestreiften Kätzchen, das von drei kleinen roten Herzen umgeben ist. | style:Comic-Stil, mood:fröhlich, mood:süß, theme:Tiere, theme:Liebe, setting:weißes Blatt, technique:Buntstift |
| `z-ai/glm-5.3-flash@low` | Süßer Tiger mit Herzen · Tiger Herzenscharade · Ein verträumter Ort voller Liebe, wo ein kleiner Tiger von Herzen umgeben ist. | Ein kleiner, süßer Tiger sitzt mit großen Augen und rosamen Wangen auf einem schraffierten Boden. Drei rote Herzen schweben um ihn herum. | style:kindgerecht, style:mangaartig, mood:liebevoll, mood:süß, mood:verträumt, theme:Liebe, theme:Tiere, setting:Himmel, setting:Wolken, technique:Bleistift, technique:Buntstift |
| `mistralai/mistral-small-2603` | Die fliegende Rakete am Himmel · Die Rakete fliegt zum Mond · ein Nachthimmel mit Mond und Sternen | Ein Bild mit einem großen Mond, mehreren Sternen und einer Rakete, die am Himmel fliegt. Die Rakete hat ein freundliches Gesicht und rote Flammen. | style:kindlich, style:einfach, mood:fröhlich, mood:spielerisch, theme:Weltraum, theme:Abenteuer, setting:Nachthimmel, technique:Bleistift, technique:Farbstift |
| `deepseek/deepseek-v4-flash-vision-exp@none` | Katze mit Herzen · Die Katze auf der Wiese · Eine Wiese mit einer lieben Katze | Eine kleine Katze sitzt auf einer Wiese. Um sie herum schweben drei rote Herzen. | style:niedlich, mood:freundlich, mood:fröhlich, theme:Liebe, theme:Tiere, setting:Wiese, technique:Bleistift, technique:Buntstift |
| `qwen/qwen3-vl-235b-a22b-instruct` | Miezi mit Herzen · Miezis Liebesgeschichte · auf einem weichen, grauen Fleck, umgeben von Luft und Liebe | Ein Kind hat eine kleine, flauschige Katze gezeichnet, die auf einem grauen Schatten sitzt. Um ihren Kopf schweben drei rote Herzen. Die Katze hat große Augen und orangefarbene Streifen. | style:kindlich, style:süß, mood:freundlich, mood:liebevoll, theme:Tiere, theme:Liebe, setting:unbestimmt, technique:Bleistift, technique:Buntstift |
| `anthropic/claude-sonnet-5.5@low` | Verliebte kleine Katze · Das Kätzchen und die Herzen · eine ruhige weiße Fläche | Eine niedliche Katze mit großen Augen sitzt auf einem grauen Fleck. Um sie herum schweben rote Herzen. | style:Comic, mood:fröhlich, mood:lieb, theme:Tiere, theme:Liebe, technique:Buntstift, technique:Bleistift |
| `openai/gpt-6-sol@none` | Katze mit drei Herzen · Die Katze und die Herzen · auf einem grau gezeichneten Boden | Eine Katze mit großen Augen sitzt auf einem grau gezeichneten Boden. Drei kleine rote Herzen sind um sie herum. | style:niedlich, mood:lieb, mood:ruhig, theme:Katze, theme:Herzen, technique:Bleistift, technique:Buntstift |
| `google/gemini-3.1-pro-preview@low` | Der verliebte kleine Tiger · Beim kleinen Tiger · ein gemütlicher Platz, wo der kleine Tiger sitzt | Ein niedlicher kleiner Tiger sitzt auf dem Boden. Um seinen Kopf schweben drei kleine rote Herzen. | style:niedlich, style:Comic, mood:liebevoll, mood:fröhlich, theme:Tiere, theme:Liebe, setting:draußen, technique:Buntstift, technique:Bleistift |
| `meta/muse-ember-1.1:free@minimal` | Die kleine Katze mit den Herzen · Die kleine Katze und ihre Herzen · in einem hellen Zimmer auf einer grauen Decke | Auf dem Bild sitzt eine kleine gestreifte Katze mit großen Augen und rosa Bäckchen. Um ihren Kopf schwebt drei kleine rote Herzen. Darunter ist eine graue Fläche gezeichnet. | style:niedlich, style:einfach, style:scribbly, mood:fröhlich, mood:lieb, theme:Tier, theme:Liebe, setting:zu Hause, technique:Bleistift, technique:Buntstift |

Figures per model: what · name · role · size · view · matched target (IoU) · tags · extras (what the parser could not map, as written)

- `anthropic/claude-haiku-5.5@low`:
  - Katze mit großen Augen · Mieze · actor · small · front · cat (0.91) · kind:Tier, kind:Katze, form:rund, mood:fröhlich, mood:lieb, character:verschmust, character:neugierig, pose:sitzend
  - rote Herzen · – · movable · tiny · none · no match · kind:Zeichen, form:herzförmig, mood:lieb, mood:fröhlich, pose:schwebend
  - graue Schattenfläche · – · fixed · large · none · no match · kind:Hintergrund, form:lang
- `google/gemini-3.8-flash@low`:
  - kleiner Tiger · Tigerbaby · actor · small · front · cat (0.91) · kind:animal, kind:tiger, kind:cat, form:round, mood:cheerful, mood:calm, character:curious, character:friendly, pose:sitting
  - rotes Herz · Herz · movable · tiny · none · heart top (0.45) · kind:toy, form:heart-shaped, mood:cheerful, pose:flying
  - rotes Herz · Herz links · movable · tiny · none · heart left (0.37) · kind:toy, form:heart-shaped, mood:cheerful, pose:flying
  - rotes Herz · Herz rechts · movable · tiny · none · heart right (0.35) · kind:toy, form:heart-shaped, mood:cheerful, pose:flying
- `google/gemini-3.8-flash`:
  - kleines Tigerbaby · Streifchen · actor · small · front · cat (0.93) · kind:Tier, kind:Tiger, kind:Raubkatze, form:rundlich, mood:fröhlich, mood:herzlich, character:lieb, character:neugierig, character:zutraulich, pose:sitzend
- `google/gemini-3.1-flash-lite@low`:
  - ein kleiner, süßer Tiger · Tiger · actor · medium · front · cat (0.89) · kind:Tier, kind:Tiger, form:rund, mood:fröhlich, mood:verliebt, character:süß, character:lieb, pose:sitzend
- `qwen/qwen3.8-flash@low`:
  - gestreiftes Kätzchen · Streifen · actor · medium · front · cat (0.91) · kind:Tier, kind:Katze, form:rund, form:lang, mood:lieb, mood:fröhlich, character:neugierig, character:sanft, pose:sitzend
  - rotes Herz · Herzchen · movable · tiny · none · heart top (0.37) · kind:Symbol, kind:Herz, form:herzförmig, mood:lieb, mood:fröhlich, pose:schwebend
  - rotes Herz · Herzchen · movable · tiny · none · heart left (0.31) · kind:Symbol, kind:Herz, form:herzförmig, mood:lieb, mood:fröhlich, pose:schwebend
  - rotes Herz · Herzchen · movable · tiny · none · no match · kind:Symbol, kind:Herz, form:herzförmig, mood:lieb, mood:fröhlich, pose:schwebend
- `openai/gpt-6-luna@low`:
  - Katze · Miez · actor · small · front · cat (0.76) · kind:Tier, kind:Katze, form:rund, form:spitz, mood:lieb, character:freundlich, pose:sitzend
  - Herz · – · movable · tiny · none · heart top (0.41) · kind:Herz, form:herzförmig, mood:liebevoll
  - Herz · – · movable · tiny · none · heart left (0.33) · kind:Herz, form:herzförmig, mood:liebevoll
  - Herz · – · movable · tiny · none · no match · kind:Herz, form:herzförmig, mood:liebevoll
- `meta/muse-ember@minimal`:
  - Kätzchen mit Streifen · das Kätzchen · actor · small · front · cat (0.92) · kind:Tier, kind:Katze, form:rund, mood:fröhlich, mood:liebevoll, character:lieb, character:neugierig, character:fröhlich, pose:sitzend
  - kleines rotes Herz · das Herzchen · movable · tiny · none · heart top (0.74) · kind:Ding, form:herzförmig, mood:liebevoll, mood:fröhlich
  - kleines rotes Herz · das Herzchen · movable · tiny · none · heart left (0.43) · kind:Ding, form:herzförmig, mood:liebevoll, mood:fröhlich
  - kleines rotes Herz · das Herzchen · movable · tiny · none · heart right (0.35) · kind:Ding, form:herzförmig, mood:liebevoll, mood:fröhlich
- `google/gemma-4-31b-it`:
  - kleines gestreiftes Kätzchen · Kätzchen · actor · small · front · cat (0.80) · kind:Tier, kind:Katze, form:rund, mood:glücklich, mood:liebevoll, character:süß, character:neugierig, pose:sitzen
  - rotes Herz links · kleines Herz · movable · tiny · none · heart left (0.45) · kind:Symbol, kind:Herz, form:herzförmig, mood:liebevoll, pose:fliegen
  - rotes Herz oben · oberes Herz · movable · tiny · none · heart top (0.43) · kind:Symbol, kind:Herz, form:herzförmig, mood:liebevoll, pose:fliegen
  - rotes Herz rechts · rechtes Herz · movable · tiny · none · heart right (0.42) · kind:Symbol, kind:Herz, form:herzförmig, mood:liebevoll, pose:fliegen
- `z-ai/glm-5.3-flash@low`:
  - süßer Tiger mit großen Augen · Tiger Herz · actor · medium · front · cat (0.78) · kind:Tier, kind:Tiger, kind:Kätzchen, form:rund, form:stachelig, mood:liebevoll, mood:süß, mood:verträumt, character:liebevoll, character:verspielt, pose:sitzen
  - rotes Herz · Klein Herz · movable · tiny · none · heart left (0.35) · kind:Herz, form:herzförmig, form:klein, mood:liebevoll
  - rotes Herz · Schweb Herz · movable · tiny · none · heart top (0.58) · kind:Herz, form:herzförmig, form:klein, mood:liebevoll
  - rotes Herz · Recht Herz · movable · tiny · none · heart right (0.75) · kind:Herz, form:herzförmig, form:klein, mood:liebevoll
- `mistralai/mistral-small-2603`:
  - Mond · Mond · fixed · large · none · no match · kind:Himmelskörper, kind:Mond, form:rund, mood:freundlich
  - Stern · Stern · fixed · small · none · no match · kind:Himmelskörper, kind:Stern, form:sternförmig, mood:leuchtend
  - Stern · Stern · fixed · small · none · no match · kind:Himmelskörper, kind:Stern, form:sternförmig, mood:leuchtend
  - Stern · Stern · fixed · small · none · no match · kind:Himmelskörper, kind:Stern, form:sternförmig, mood:leuchtend
  - Rakete · Rakete · actor · medium · side 0° · cat (0.36) · kind:Fahrzeug, kind:Rakete, form:lang, mood:fliegend, character:freundlich, pose:fliegend
- `deepseek/deepseek-v4-flash-vision-exp@none`:
  - Katze · Mimi · actor · small · front · cat (0.44) · kind:animal, kind:cat, form:round, mood:cheerful, mood:lovely, character:friendly, character:curious, pose:sitting
  - Herz · Herzchen · movable · tiny · none · no match · kind:symbol, form:heart-shaped, mood:lovely
  - Herz · Herzchen · movable · tiny · none · no match · kind:symbol, form:heart-shaped, mood:lovely
  - Herz · Herzchen · movable · tiny · none · no match · kind:symbol, form:heart-shaped, mood:lovely
- `qwen/qwen3-vl-235b-a22b-instruct`:
  - kleine Katze mit Herzen · Miezi · actor · small · front · cat (0.92) · kind:Tier, kind:Katze, form:rund, form:flauschig, mood:liebevoll, mood:süß, character:freundlich, character:verspielt, pose:sitzend
- `anthropic/claude-sonnet-5.5@low`:
  - kleine gestreifte Katze · Tigerchen · actor · medium · front · cat (0.94) · kind:Tier, kind:Katze, form:rund, mood:fröhlich, mood:lieb, character:neugierig, character:freundlich, pose:sitzend
  - rotes Herz oben · – · movable · tiny · front · heart top (0.57) · kind:Herz, kind:Zeichen, form:herzförmig, mood:liebevoll
  - rotes Herz links · – · movable · tiny · front · heart left (0.38) · kind:Herz, kind:Zeichen, form:herzförmig, mood:liebevoll
  - rotes Herz rechts · – · movable · tiny · front · heart right (0.34) · kind:Herz, kind:Zeichen, form:herzförmig, mood:liebevoll
- `openai/gpt-6-sol@none`:
  - Katze · Mieze · actor · small · front · cat (0.93) · kind:Tier, kind:Katze, form:rundlich, mood:lieb, pose:sitzend
  - Herz · Herzchen · movable · tiny · none · heart top (0.44) · kind:Herz, form:herzförmig, mood:lieb
  - Herz · Herzchen · movable · tiny · none · heart left (0.41) · kind:Herz, form:herzförmig, mood:lieb
  - Herz · Herzchen · movable · tiny · none · heart right (0.38) · kind:Herz, form:herzförmig, mood:lieb
- `google/gemini-3.1-pro-preview@low`:
  - kleiner Tiger · Tigerchen · actor · small · front · cat (0.90) · kind:Tier, kind:Tiger, kind:Raubkatze, form:rundlich, mood:fröhlich, mood:lieb, mood:niedlich, character:freundlich, character:verspielt, pose:sitzend
  - Herz oben · Herzchen · movable · tiny · none · heart top (0.44) · kind:Symbol, kind:Herz, form:herzförmig, mood:liebevoll, pose:schwebend
  - Herz links · Herzchen · movable · tiny · none · heart left (0.33) · kind:Symbol, kind:Herz, form:herzförmig, mood:liebevoll, pose:schwebend
  - Herz rechts · Herzchen · movable · tiny · none · heart right (0.30) · kind:Symbol, kind:Herz, form:herzförmig, mood:liebevoll, pose:schwebend
- `meta/muse-ember-1.1:free@minimal`:
  - kleine Katze mit Streifen · die kleine Katze · actor · small · front · cat (0.90) · kind:Tier, kind:Katze, form:rund, mood:niedlich, mood:fröhlich, character:lieb, character:neugierig, pose:sitzend
  - rotes Herz oben · das Herz oben · movable · tiny · none · heart top (0.63) · kind:Herz, kind:Symbol, form:herzförmig, mood:lieb, mood:fröhlich
  - rotes Herz links · das Herz links · movable · tiny · none · heart left (0.41) · kind:Herz, kind:Symbol, form:herzförmig, mood:lieb, mood:fröhlich
  - rotes Herz rechts · das Herz rechts · movable · tiny · none · heart right (0.36) · kind:Herz, kind:Symbol, form:herzförmig, mood:lieb, mood:fröhlich

### painted-owl-on-branch
Expected: actors owl; items heart top left (prop), heart bottom left (prop), large heart (prop), pink leaf (scenery), spider (prop), branch (scenery).

| Model | Actors @0.5 / @0.3 | Items @0.5 / @0.3 | Unmatched | Roles | Time | Cost |
|---|---|---|---|---|---|---|
| `anthropic/claude-haiku-5.5@low` | 1 / 1 of 1 | 4 / 4 of 6 | 0 of 5 | 5/5 | 5.4 s | $0.0010 |
| `google/gemini-3.8-flash@low` | 1 / 1 of 1 | 4 / 4 of 6 | 1 of 6 | 5/5 | 8.6 s | $0.0071 |
| `google/gemini-3.8-flash` | 1 / 1 of 1 | 5 / 5 of 6 | 0 of 6 | 6/6 | 12.1 s | $0.0093 |
| `google/gemini-3.1-flash-lite@low` | 1 / 1 of 1 | 4 / 4 of 6 | 0 of 5 | 5/5 | 4.0 s | $0.0028 |
| `qwen/qwen3.8-flash@low` | 1 / 1 of 1 | 4 / 4 of 6 | 0 of 5 | 5/5 | 53.9 s | $0.0026 |
| `openai/gpt-6-luna@low` | 1 / 1 of 1 | 3 / 3 of 6 | 1 of 5 | 4/4 | 6.7 s | $0.0005 |
| `meta/muse-ember@minimal` | 1 / 1 of 1 | 4 / 4 of 6 | 0 of 5 | 5/5 | 4.4 s | $0.0010 |
| `google/gemma-4-31b-it` | 1 / 1 of 1 | 4 / 4 of 6 | 0 of 5 | 5/5 | 7.1 s | $0.0006 |
| `z-ai/glm-5.3-flash@low` | 0 / 1 of 1 | 4 / 4 of 6 | 2 of 7 | 5/5 | 4.4 s | $0.0007 |
| `mistralai/mistral-small-2603` | 0 / 0 of 1 | 0 / 0 of 6 | 8 of 8 | 0/0 | 8.2 s | $0.0011 |
| `deepseek/deepseek-v4-flash-vision-exp@none` | 1 / 1 of 1 | 2 / 4 of 6 | 2 of 7 | 4/5 | 15.6 s | $0.0009 |
| `qwen/qwen3-vl-235b-a22b-instruct` | 1 / 1 of 1 | 4 / 4 of 6 | 0 of 5 | 5/5 | 29.9 s | $0.0026 |
| `anthropic/claude-sonnet-5.5@low` | 1 / 1 of 1 | 5 / 5 of 6 | 0 of 6 | 6/6 | 8.0 s | $0.0231 |
| `openai/gpt-6-sol@none` | 1 / 1 of 1 | 4 / 4 of 6 | 0 of 5 | 5/5 | 6.2 s | $0.0069 |
| `google/gemini-3.1-pro-preview@low` | 1 / 1 of 1 | 5 / 5 of 6 | 0 of 6 | 5/6 | 16.7 s | $0.0259 |
| `meta/muse-ember-1.1:free@minimal` | 1 / 1 of 1 | 5 / 5 of 6 | 0 of 6 | 6/6 | 5.5 s | $0.0000 |

| Model | Title · stage set · setting | Summary | Drawing tags |
|---|---|---|---|
| `anthropic/claude-haiku-5.5@low` | Eule mit roten Blättern · Herbstwald mit der Eule · ein Herbstwald mit roten Blättern | Eine braune Eule mit geschlossenen Augen sitzt zwischen roten Blättern und Herzen. Ein schwarzer Ast liegt unten im Bild. | style:bunt, style:einfach, mood:ruhig, mood:fröhlich, theme:Tiere, theme:Herbst, setting:Wald, setting:Herbst, technique:Wasserfarbe, technique:Filzstift |
| `google/gemini-3.8-flash@low` | Die schlafende Eule · Der Eulenbaum · auf einem Ast im Wald | Auf einem Ast steht eine gemütliche braune Eule mit geschlossenen Augen. Rund um sie sind rote Herzen und ein Blatt verteilt. | style:painted, mood:calm, mood:cheerful, theme:animals, theme:autumn, theme:love, setting:forest, technique:paint, technique:felt pen |
| `google/gemini-3.8-flash` | Die schlafende Eule · Im herbstlichen Eulenwald · auf einem Baumast im friedlichen Wald | Eine freundliche Eule sitzt auf einem Ast und schließt zufrieden ihre Augen. Um sie herum schweben gemalte Herzen und ein herbstliches Blatt. | style:farbenfroh, mood:friedlich, mood:liebevoll, mood:gemütlich, theme:Tiere, theme:Herbst, theme:Liebe, setting:Wald, setting:Baum, technique:Farbe, technique:Pinsel, technique:Filzstift |
| `google/gemini-3.1-flash-lite@low` | Die braune Eule · Im Eulenwald · Ein ruhiger Platz im Wald zwischen roten Blättern. | Eine freundliche, braune Eule steht zwischen roten Herzen oder Blättern. | style:kindlich, mood:friedlich, theme:Tiere, setting:Natur, technique:Wasserfarbe, technique:Filzstift |
| `qwen/qwen3.8-flash@low` | Die Eule und die Herzen · Die Eule und die Herzen · ein Platz im Wald mit Herzen und einem Blatt | In der Mitte steht eine braune Eule mit geschlossenen Augen. Um sie herum sind rote Herzen und ein Blatt gemalt. | style:kindlich, style:wasserfarben, style:kritzelig, mood:friedlich, mood:warm, theme:Tiere, theme:Herzen, theme:Wald, setting:Wald, setting:Wiese, technique:wasserfarbe, technique:filzstift |
| `openai/gpt-6-luna@low` | Der Bär mit den Herzen · Der Bär und die roten Herzen · Bei einem großen Bären und drei roten Herzen | Ein großer brauner Bär steht zwischen drei roten Herzen. Neben ihm ist eine kleine schwarze Strichfigur zu sehen. | style:kindlich, style:freie Formen, mood:freundlich, mood:liebevoll, theme:Tiere, theme:Herzen, technique:Farbe, technique:Pinsel |
| `meta/muse-ember@minimal` | Eule mit roten Blättern · Die schlafende Eule im Herbst · ein Ast mit roten Blättern im Herbst | In der Mitte sitzt eine große braune Eule mit geschlossenen Augen und ausgebreiteten Flügeln. Um sie herum liegen drei rote, herzförmige Blätter und ein hellrotes Blatt. Unten verläuft ein schwarzer, dünner Ast. | style:scribbly, mood:ruhig, mood:gemütlich, theme:Tiere, theme:Herbst, theme:Natur, setting:Baum, setting:Herbst, technique:Wasserfarbe, technique:Filzstift |
| `google/gemma-4-31b-it` | Die schlafende Eule · Eulchens gemütliches Nest · Ein herbstlicher Wald mit vielen Herzen | Ein Bild einer braunen Eule, umgeben von Herzen und einem Herbstblatt auf weißem Papier. | style:malerisch, mood:friedlich, mood:warm, theme:Tiere, theme:Herbst, theme:Liebe, setting:Wald, technique:Wasserfarben, technique:Filzstift |
| `z-ai/glm-5.3-flash@low` | Die schlafende Eule mit Herzen · Die Eule schläft im Wald · Ein ruhiger Wald mit Ästen und roten Herzen | Eine große braune Eule mit geschlossenen Augen steht mit roten Herzen und braunen Ästen auf dem Bild. Alles ist mit Farbe und schwarzer Feder gemalt. | style:klecksig, mood:ruhig, theme:Tiere, theme:Liebe, setting:Wald, technique:Wasserfarbe, technique:Schwarze Feder |
| `mistralai/mistral-small-2603` | Bär, Hund und Hase im Garten · Bär, Hund und Hase im Garten · ein Garten mit einem Haus und einem Baum | Ein freundlicher Bär, ein verspielter Hund und ein neugieriger Hase spielen zusammen in einem Garten. Im Hintergrund steht ein Haus und ein großer Baum. | style:kindlich, style:bunt, mood:fröhlich, mood:gemütlich, theme:Freundschaft, theme:Tiere, setting:Garten, setting:Natur, technique:Buntstift |
| `deepseek/deepseek-v4-flash-vision-exp@none` | Der Bär mit den Herzen · Bär in der Herzwiese · Eine Wiese mit einem freundlichen Bären und vielen Herzen | Ein großer, brauner Bär mit einem freundlichen Gesicht steht in der Mitte. Um ihn herum schweben rote Herzen und ein kleiner Vogel. Unten rechts wächst eine rote Blume. | mood:cheerful, mood:loving, theme:love, theme:friendship, setting:meadow, technique:paint |
| `qwen/qwen3-vl-235b-a22b-instruct` | Der liebevolle Vogel mit Herzen · Der Kuschelvogel und seine Herzen · auf einer Wiese im Herbst, umgeben von fliegenden Herzen | Ein flauschiger brauner Vogel steht auf einem Strich und hat geschlossene Augen. Um ihn herum schweben rote Herzen und ein rosa Blatt. Die Farben sind warm und sanft. | style:kindlich, style:farbig, mood:liebevoll, mood:ruhig, theme:Liebe, theme:Herzen, theme:Vogel, setting:Herbst, setting:Wiese, technique:Aquarell, technique:Füller |
| `anthropic/claude-sonnet-5.5@low` | Die schläfrige Eule mit Herzen · Die Eule auf dem Ast · ein Ast im Wald mit Herzen und Blättern | Eine große braune Eule sitzt auf einem Ast. Um sie herum sind rote Herzen und ein Blatt gemalt. | style:Wasserfarben, style:kräftig, mood:ruhig, mood:liebevoll, theme:Tiere, theme:Liebe, theme:Eule, setting:Wald, setting:Ast, technique:Wasserfarbe, technique:Pinsel, technique:Tusche |
| `openai/gpt-6-sol@none` | Brauner Vogel mit Herzen · Der Vogel und die Herzen · Ein Vogel zwischen roten Herzen. | Ein brauner Vogel mit breiten Flügeln steht zwischen roten Herzen. Unten rechts ist eine helle Form mit Spitzen. | style:mit breiten Strichen, mood:fröhlich, theme:Vögel, theme:Herzen, technique:Farbe, technique:Filzstift |
| `google/gemini-3.1-pro-preview@low` | Die schlafende Eule · Der Eulenwald · ein ruhiger Wald, in dem die Tiere schlafen | Eine große braune Eule schläft friedlich auf einem Ast. Um sie herum schweben rote Herzen und ein kleines Blatt. | style:kindlich, style:ausdrucksstark, mood:friedlich, mood:liebevoll, mood:ruhig, theme:Tiere, theme:Natur, theme:Liebe, theme:Schlafen, setting:Wald, setting:Natur, technique:Wasserfarbe, technique:Tusche |
| `meta/muse-ember-1.1:free@minimal` | Die braune Eule im Herbst · Die Eule auf dem Herbstast · auf einem Ast mit herbstlich roten Blättern | Eine große braune Eule steht mit geschlossenen Augen auf einem Ast. Um sie herum sind rote und hellrote Herbstblätter gemalt. | style:malerisch, style:kindlich, mood:warm, mood:ruhig, mood:gemütlich, theme:Tiere, theme:Natur, theme:Herbst, setting:Baum, setting:Ast, technique:Wasserfarbe, technique:schwarze Tusche |

Figures per model: what · name · role · size · view · matched target (IoU) · tags · extras (what the parser could not map, as written)

- `anthropic/claude-haiku-5.5@low`:
  - braune Eule mit geschlossenen Augen · Eule · actor · medium · front · owl (0.70) · kind:Tier, kind:Vogel, form:rund, mood:ruhig, mood:fröhlich, character:friedlich, character:müde, pose:stehend
  - rote Herzform oben rechts · – · fixed · small · none · large heart (0.88) · kind:Form, form:herzförmig, mood:fröhlich
  - rotes Herz oben links · – · fixed · small · none · heart top left (0.79) · kind:Form, form:herzförmig
  - rotes Herz unten links · – · fixed · small · none · heart bottom left (0.86) · kind:Form, form:herzförmig
  - rotes Ahornblatt unten rechts · – · movable · small · none · pink leaf (0.75) · kind:Pflanze, kind:Blatt, form:gezackt
- `google/gemini-3.8-flash@low`:
  - Eule · Eulchen · actor · small · front · owl (0.63) · kind:animal, kind:bird, form:round, mood:calm, mood:cheerful, character:peaceful, character:friendly, pose:standing
  - rotes Herz oben rechts · großes Herz · movable · tiny · none · large heart (0.90) · form:heart-shaped, mood:cheerful
  - rotes Herz oben links · kleines Herz links · movable · tiny · none · no match · form:heart-shaped, mood:cheerful · extras: `{"box":[0.86,0.106,0.312,0.276]}`
  - rotes Herz unten links · kleines Herz unten · movable · tiny · none · heart bottom left (0.76) · form:heart-shaped, mood:cheerful
  - Herbstblatt · Blatt · movable · tiny · none · pink leaf (0.80) · kind:plant, form:angular, mood:calm
  - Ast · Ast · fixed · medium · none · branch (0.91) · kind:plant, form:long
- `google/gemini-3.8-flash`:
  - Eule · Eulchen · actor · small · front · owl (0.96) · kind:Tier, kind:Vogel, kind:Eule, form:rund, mood:friedlich, mood:fröhlich, character:sanft, character:schläfrig, character:freundlich, pose:stehend
  - großes rotes Herz · Riesenherz · movable · small · none · large heart (0.94) · kind:Symbol, kind:Herz, form:herzförmig, mood:herzlich, mood:warm
  - Herbstblatt · Herbstblatt · movable · tiny · none · pink leaf (0.78) · kind:Pflanze, kind:Blatt, form:sternförmig, mood:ruhig
  - rotes Herz · kleines Herz unten · movable · tiny · none · heart bottom left (0.80) · kind:Symbol, kind:Herz, form:herzförmig, mood:fröhlich
  - rotes Herz · kleines Herz oben · movable · tiny · none · heart top left (0.82) · kind:Symbol, kind:Herz, form:herzförmig, mood:herzlich
  - Ast · Baumast · fixed · medium · none · branch (0.90) · kind:Pflanze, kind:Ast, form:lang, mood:ruhig
- `google/gemini-3.1-flash-lite@low`:
  - Eule · Eule · actor · medium · front · owl (0.72) · kind:Vogel, kind:Eule, form:rund, mood:friedlich, character:ruhig, pose:stehend
  - rotes Herz · Herz · movable · small · none · heart top left (0.84) · kind:Herz, form:herzförmig, mood:fröhlich
  - rotes Herz · Herz · movable · small · none · large heart (0.89) · kind:Herz, form:herzförmig, mood:fröhlich
  - rotes Herz · Herz · movable · small · none · heart bottom left (0.70) · kind:Herz, form:herzförmig, mood:fröhlich
  - rotes Blatt · Blatt · movable · small · none · pink leaf (0.70) · kind:Pflanze, form:unregelmäßig, mood:ruhig
- `qwen/qwen3.8-flash@low`:
  - braune Eule mit Flügeln · Eule · actor · medium · front · owl (0.98) · kind:Tier, kind:Eule, form:rund, form:spitz, mood:ruhig, mood:friedlich, character:sanft, pose:stehend, pose:schlafend
  - großes rotes Herz · Großes Herz · movable · medium · none · large heart (0.90) · kind:Herz, form:herzförmig, mood:lieb, mood:warm
  - rotes Herz oben links · Herz · movable · small · none · heart top left (0.81) · kind:Herz, form:herzförmig, mood:lieb
  - kleines rotes Herz · Kleines Herz · movable · small · none · heart bottom left (0.75) · kind:Herz, form:herzförmig, mood:lieb
  - rosa Blatt unten rechts · Blatt · movable · small · none · pink leaf (0.84) · kind:Pflanze, kind:Blatt, form:spitz, form:eckig, mood:ruhig
- `openai/gpt-6-luna@low`:
  - brauner Bär · Bär · actor · large · front · owl (0.95) · kind:Tier, kind:Bär, form:rund, form:breit, mood:freundlich, pose:stehend
  - rotes Herz · Herz links oben · movable · small · none · heart top left (0.79) · kind:Herz, form:herzförmig, mood:liebevoll
  - großes rotes Herz · Großes Herz · movable · small · none · large heart (0.89) · kind:Herz, form:herzförmig, mood:liebevoll
  - rotes Herz · Herz links unten · movable · small · none · heart bottom left (0.75) · kind:Herz, form:herzförmig, mood:liebevoll
  - kleine Strichfigur · – · actor · – · front · no match · kind:Figur, form:strichförmig, pose:stehend
- `meta/muse-ember@minimal`:
  - braune Eule · die braune Eule · actor · medium · front · owl (0.97) · kind:animal, kind:owl, form:round, mood:calm, mood:sleepy, character:ruhig, character:schläfrig, pose:sitting, pose:standing
  - rotes Blatt · das große rote Blatt · fixed · small · none · large heart (0.93) · kind:plant, kind:leaf, form:heart-shaped, mood:cheerful
  - rotes Blatt · das kleine rote Blatt · fixed · small · none · heart top left (0.84) · kind:plant, kind:leaf, form:heart-shaped, mood:cheerful
  - hellrotes Blatt · das helle Blatt · fixed · small · none · pink leaf (0.81) · kind:plant, kind:leaf, form:angular, mood:cheerful
  - rotes Herzblatt · das rote Herzblatt · fixed · small · none · heart bottom left (0.76) · kind:plant, kind:leaf, form:heart-shaped, mood:cheerful
- `google/gemma-4-31b-it`:
  - braune Eule · Eulchen · actor · medium · front · owl (0.93) · kind:Tier, kind:Vogel, kind:Eule, form:rundlich, mood:schläfrig, mood:ruhig, character:sanft, pose:stehend
  - rotes Herz · großes Herz · fixed · small · none · large heart (0.85) · kind:Symbol, kind:Herz, form:herzförmig, mood:liebevoll
  - kleines rotes Herz · kleines Herz · fixed · tiny · none · heart bottom left (0.57) · kind:Symbol, kind:Herz, form:herzförmig, mood:liebevoll
  - rotes Herz mit Strich · Herzchen · fixed · tiny · none · heart top left (0.68) · kind:Symbol, kind:Herz, form:herzförmig, mood:liebevoll
  - rotes Blatt · Herbstblatt · movable · tiny · none · pink leaf (0.54) · kind:Pflanze, kind:Blatt, form:gezackt, mood:ruhig
- `z-ai/glm-5.3-flash@low`:
  - schlafende Eule · Eule Susi · actor · medium · front · owl (0.48) · kind:Tier, kind:Eule, form:rund, mood:ruhig, character:freundlich, pose:stehend
  - rotes Herz oben rechts · – · movable · small · none · large heart (0.80) · kind:Herz, form:herzförmig, mood:liebevoll
  - kleines Herz oben links · – · movable · tiny · none · heart top left (0.79) · kind:Herz, form:herzförmig, mood:liebevoll
  - Herz unten links · – · movable · tiny · none · heart bottom left (0.71) · kind:Herz, form:herzförmig, mood:liebevoll
  - großer brauner Ast links · der dicke Ast · fixed · large · front · no match · kind:Baum, kind:Ast, form:rund
  - brauner Ast rechts · – · fixed · large · front · no match · kind:Baum, kind:Ast, form:rund
  - rosa Blatt unten rechts · – · fixed · small · none · pink leaf (0.67) · kind:Pflanze, kind:Blatt, form:unregelmäßig
- `mistralai/mistral-small-2603`:
  - Bär · Bär · actor · large · side 180° · no match · kind:Tier, kind:Bär, form:rund, form:lang, mood:freundlich, character:sanft, pose:stehend
  - Hund · Hund · actor · medium · side 0° · no match · kind:Tier, kind:Hund, form:lang, form:rund, mood:fröhlich, character:verspielt, pose:laufend
  - Hase · Hase · actor · small · side 180° · no match · kind:Tier, kind:Hase, form:lang, form:rund, mood:neugierig, character:schüchtern, pose:stehend
  - Haus · Haus · fixed · medium · side 180° · no match · kind:Gebäude, kind:Haus, form:eckig, mood:gemütlich, pose:stehend
  - Baum · Baum · fixed · large · side 180° · no match · kind:Pflanze, kind:Baum, form:rund, form:lang, mood:friedlich, pose:stehend
  - Wolke · Wolke · fixed · large · none · no match · kind:Natur, kind:Wolke, form:rund, mood:sanft, pose:schwebend
  - Sonne · Sonne · fixed · medium · none · no match · kind:Natur, kind:Sonne, form:rund, mood:hell, pose:leuchtend
  - Blume · Blume · fixed · tiny · none · no match · kind:Pflanze, kind:Blume, form:rund, mood:fröhlich, pose:wachsend
- `deepseek/deepseek-v4-flash-vision-exp@none`:
  - Bär mit Herz · Braunbär · actor · large · front · owl (0.89) · kind:animal, kind:bear, form:round, mood:cheerful, mood:kind, character:friendly, pose:standing
  - Herz oben links · Rotes Herz · movable · medium · none · no match · kind:symbol, kind:heart, form:heart-shaped, mood:cheerful
  - Herz rechts · Herz · movable · medium · none · large heart (0.53) · kind:symbol, kind:heart, form:heart-shaped, mood:calm
  - Vogel · Vögelchen · actor · small · side 180° · spider (0.44) · kind:animal, kind:bird, form:round, mood:calm, character:curious, pose:standing
  - Herz unten links · Kleines Herz · movable · small · none · heart bottom left (0.56) · kind:symbol, kind:heart, form:heart-shaped, mood:cheerful
  - Blume unten rechts · Blume · fixed · medium · front · pink leaf (0.49) · kind:plant, kind:flower, form:round, mood:calm
  - Erdlinie · Erdstrich · fixed · huge · none · no match · kind:ground, kind:line, form:long, mood:calm
- `qwen/qwen3-vl-235b-a22b-instruct`:
  - brauner Vogel mit Herzen · Kuschelvogel · actor · medium · front · owl (0.97) · kind:Tier, kind:Vogel, form:rund, form:flauschig, mood:liebevoll, mood:ruhig, character:freundlich, character:zufrieden, pose:stehend
  - rotes Herz oben links · Herzchen 1 · movable · small · front · heart top left (0.81) · kind:Symbol, kind:Herz, form:herzförmig, mood:liebevoll
  - rotes Herz oben rechts · Herzchen 2 · movable · small · front · large heart (0.94) · kind:Symbol, kind:Herz, form:herzförmig, mood:liebevoll
  - rotes Herz unten links · Herzchen 3 · movable · small · front · heart bottom left (0.80) · kind:Symbol, kind:Herz, form:herzförmig, mood:liebevoll
  - rosa Blatt unten rechts · Herbstblatt · movable · small · front · pink leaf (0.81) · kind:Pflanze, kind:Blatt, form:spitz, form:gezackt, mood:herbstlich
- `anthropic/claude-sonnet-5.5@low`:
  - Eule mit geschlossenen Augen · die Eule · actor · medium · front · owl (0.94) · kind:Tier, kind:Vogel, kind:Eule, form:rund, form:oval, mood:ruhig, mood:friedlich, character:schläfrig, character:sanft, pose:sitzend
  - großes rotes Herz · das große Herz · movable · small · none · large heart (0.91) · kind:Herz, form:herzförmig, mood:liebevoll
  - rotes Herz · – · movable · small · none · heart top left (0.74) · kind:Herz, form:herzförmig, mood:liebevoll
  - rotes Herz unten · – · movable · small · none · heart bottom left (0.80) · kind:Herz, form:herzförmig, mood:liebevoll
  - rosa Blatt · das Blatt · movable · small · none · pink leaf (0.75) · kind:Pflanze, kind:Blatt, form:zackig, mood:ruhig
  - schwarzer Ast · der Ast · fixed · large · side 0° · branch (0.97) · kind:Pflanze, kind:Ast, form:lang
- `openai/gpt-6-sol@none`:
  - brauner Vogel · Piep · actor · small · front · owl (0.98) · kind:Tier, kind:Vogel, form:rund, form:breit, mood:fröhlich, pose:stehend
  - rotes Herz · großes Herz · movable · small · none · large heart (0.87) · kind:Herz, form:herzförmig
  - rotes Herz · oberes Herz · movable · small · none · heart top left (0.84) · kind:Herz, form:herzförmig
  - rotes Herz · kleines Herz · movable · small · none · heart bottom left (0.76) · kind:Herz, form:herzförmig
  - hellrote Blattform · Blatt · movable · small · none · pink leaf (0.85) · kind:Blatt, form:gezackt
- `google/gemini-3.1-pro-preview@low`:
  - Eule · die weise Eule · actor · medium · front · owl (0.97) · kind:Tier, kind:Vogel, kind:Eule, form:rund, form:flauschig, mood:friedlich, mood:ruhig, mood:schlafend, character:weise, character:ruhig, pose:stehend, pose:schlafend
  - kleines Herz · Herzchen · movable · small · front · heart bottom left (0.74) · kind:Symbol, kind:Herz, form:herzförmig, mood:liebevoll
  - großes Herz · großes Herz · movable · medium · front · large heart (0.88) · kind:Symbol, kind:Herz, form:herzförmig, mood:liebevoll
  - fliegendes Herz · fliegendes Herz · movable · small · front · heart top left (0.78) · kind:Symbol, kind:Herz, form:herzförmig, mood:liebevoll, pose:schwebend
  - Blatt · Herbstblatt · movable · small · front · pink leaf (0.83) · kind:Pflanze, kind:Blatt, form:gezackt
  - Insekt · kleiner Käfer · actor · tiny · top 0° · spider (0.54) · kind:Tier, kind:Insekt, form:klein, form:dünn, character:emsig, pose:fliegend
- `meta/muse-ember-1.1:free@minimal`:
  - braune Eule mit geschlossenen Augen · die Eule · actor · medium · front · owl (0.96) · kind:Tier, kind:Eule, kind:Vogel, form:rund, form:oval, mood:ruhig, mood:gemütlich, character:ruhig, character:sanft, pose:stehend
  - rotes Blatt oben rechts · das große rote Blatt · movable · small · none · large heart (0.88) · kind:Pflanze, kind:Blatt, form:herzförmig, form:rund, mood:warm, mood:herbstlich
  - kleines rotes Blatt oben links · das kleine rote Blatt · movable · small · none · heart top left (0.83) · kind:Pflanze, kind:Blatt, form:herzförmig, form:rund, mood:warm, mood:herbstlich
  - rotes Blatt unten links · das Blatt unten links · movable · small · none · heart bottom left (0.80) · kind:Pflanze, kind:Blatt, form:herzförmig, form:rund, mood:warm, mood:herbstlich
  - hellrotes Blatt unten rechts · das Blatt unten rechts · movable · small · none · pink leaf (0.82) · kind:Pflanze, kind:Blatt, form:zackig, form:rund, mood:warm, mood:herbstlich
  - schwarzer Ast · der Ast · fixed · medium · none · branch (0.84) · kind:Pflanze, kind:Ast, form:lang, form:schmal, mood:ruhig, pose:liegend

### pencil-princesses-sideways
Expected: actors princess left, princess with star, child, large princess, princess with glasses; items picture frame (prop), cupcake (prop), flower pot (prop), squiggle (prop), tick mark (prop), tree (scenery), wavy line (scenery).

| Model | Actors @0.5 / @0.3 | Items @0.5 / @0.3 | Unmatched | Roles | Time | Cost |
|---|---|---|---|---|---|---|
| `anthropic/claude-haiku-5.5@low` | 5 / 5 of 5 | 3 / 3 of 7 | 0 of 8 | 8/8 | 8.7 s | $0.0013 |
| `google/gemini-3.8-flash@low` | 4 / 4 of 5 | 2 / 2 of 7 | 2 of 8 | 6/6 | 12.1 s | $0.0091 |
| `google/gemini-3.8-flash` | 5 / 5 of 5 | 3 / 3 of 7 | 0 of 8 | 8/8 | 14.4 s | $0.0106 |
| `google/gemini-3.1-flash-lite@low` | 5 / 5 of 5 | 2 / 2 of 7 | 0 of 7 | 7/7 | 6.5 s | $0.0041 |
| `qwen/qwen3.8-flash@low` | 5 / 5 of 5 | 3 / 4 of 7 | 0 of 9 | 9/9 | 77.0 s | $0.0037 |
| `openai/gpt-6-luna@low` | 5 / 5 of 5 | 3 / 3 of 7 | 0 of 8 | 8/8 | 8.3 s | $0.0009 |
| `meta/muse-ember@minimal` | 5 / 5 of 5 | 3 / 3 of 7 | 0 of 8 | 8/8 | 5.0 s | $0.0008 |
| `google/gemma-4-31b-it` | 5 / 5 of 5 | 2 / 3 of 7 | 0 of 8 | 8/8 | 3.3 s | $0.0010 |
| `z-ai/glm-5.3-flash@low` | 5 / 5 of 5 | 2 / 3 of 7 | 0 of 8 | 8/8 | 7.1 s | $0.0007 |
| `mistralai/mistral-small-2603` | 0 / 4 of 5 | 0 / 0 of 7 | 8 of 12 | 3/4 | 12.1 s | $0.0016 |
| `deepseek/deepseek-v4-flash-vision-exp@none` | 5 / 5 of 5 | 0 / 3 of 7 | 0 of 8 | 8/8 | 17.0 s | $0.0011 |
| `qwen/qwen3-vl-235b-a22b-instruct` | 5 / 5 of 5 | 4 / 4 of 7 | 0 of 9 | 9/9 | 100.2 s | $0.0023 |
| `anthropic/claude-sonnet-5.5@low` | 5 / 5 of 5 | 2 / 2 of 7 | 0 of 7 | 7/7 | 8.9 s | $0.0249 |
| `openai/gpt-6-sol@none` | 5 / 5 of 5 | 3 / 3 of 7 | 0 of 8 | 8/8 | 8.3 s | $0.0146 |
| `google/gemini-3.1-pro-preview@low` | 5 / 5 of 5 | 4 / 4 of 7 | 0 of 9 | 8/9 | 19.4 s | $0.0306 |
| `meta/muse-ember-1.1:free@minimal` | 5 / 5 of 5 | 3 / 3 of 7 | 0 of 8 | 8/8 | 5.5 s | $0.0000 |

| Model | Title · stage set · setting | Summary | Drawing tags |
|---|---|---|---|
| `anthropic/claude-haiku-5.5@low` | Familie mit Kronen · Die Familie mit den Kronen · ein Zimmer zu Hause | Mehrere Figuren stehen nebeneinander, einige mit Kronen und Sternen auf der Kleidung. Oben hängen ein Bild, ein Herz und ein Blumentopf. | mood:fröhlich, theme:Familie, setting:Zuhause, technique:Bleistift |
| `google/gemini-3.8-flash@low` | Die königliche Familie · Im Palast der Königsfamilie · In einem gemütlichen Schlosszimmer mit vielen kleinen Bildern und Verzierungen | Eine fröhliche Königsfamilie mit Kronen steht nebeneinander. Im Hintergrund schweben ein Herz, eine kleine Blume und ein gerahmtes Bild. | style:skizzenhaft, style:fröhlich, mood:liebevoll, mood:heiter, theme:Familie, theme:Märchen, theme:Könige, setting:Schloss, setting:Zimmer, technique:Bleistift, technique:Buntstift |
| `google/gemini-3.8-flash` | Die königliche Familie · Im Palast der Königsfamilie · ein Schlosszimmer mit Bildern an der Wand | Eine fünfköpfige Königsfamilie steht nebeneinander und lächelt. Alle tragen Kronen, und im Hintergrund sind ein Bild, ein Herz und Blumen zu sehen. | style:strichzeichnung, mood:fröhlich, mood:liebevoll, mood:geborgen, theme:familie, theme:könige, theme:prinzessin, setting:schloss, setting:zimmer, technique:bleistift, technique:buntstift |
| `google/gemini-3.1-flash-lite@low` | Eine fröhliche Familie · Der königliche Empfang · Ein Schlossraum, in dem sich die Familie versammelt. | Das Bild zeigt vier Personen, die nebeneinander stehen, sowie ein kleines Kind in der Mitte. Sie tragen alle Kronen und wirken wie eine kleine Königsfamilie. | style:Kinderzeichnung, mood:fröhlich, theme:Familie, theme:Königreich, setting:Zuhause, technique:Bleistift |
| `qwen/qwen3.8-flash@low` | Figuren mit Kronen und kleine Bilder · Prinzessinnen auf dem Papier · Auf einem weißen Blatt mit einer Wolke oben und kleinen Bildern daneben. | Die Bleistiftzeichnung zeigt fünf stehende Figuren mit Kronen. Oben sind eine Wolke, ein Lächelbild, ein Herz und eine Blume im Topf. | style:skizzenhaft, style:einfach, mood:freundlich, mood:fröhlich, theme:figuren, theme:freundschaft, setting:papier, setting:wolke, technique:bleistift |
| `openai/gpt-6-luna@low` | Menschen mit fröhlichen Gesichtern · Die fröhlichen Figuren · Vor einem hellen, leeren Hintergrund | Auf dem Blatt sind fünf gezeichnete Personen zu sehen. Oben sind außerdem ein Bild mit einem Gesicht, ein herzförmiges Stück und ein Blumentopf mit Blumen. | style:Kinderzeichnung, mood:fröhlich, theme:Menschen, theme:Familie, technique:Bleistift |
| `meta/muse-ember@minimal` | Fünf fröhliche Figuren · Die fröhliche Familie · in einem freundlichen Raum mit Bildern an der Wand | Auf dem Blatt stehen fünf lachende Figuren mit Kronen und Kleidern. An der Wand hängen ein Bild und ein Herz, daneben steht eine kleine Blume. Alles ist mit Bleistift gezeichnet. | style:skizzenhaft, style:einfach, mood:fröhlich, mood:freundlich, theme:Familie, theme:Freundschaft, setting:Zimmer, setting:zu Hause, technique:Bleistift, technique:Farbstift |
| `google/gemma-4-31b-it` | Die königliche Familie · Im Schlossgarten · vor einem prächtigen Schloss unter einem hellen Himmel | Die Zeichnung zeigt eine Gruppe von Personen mit Kronen, vermutlich eine königliche Familie, sowie ein Herz, Blumen und ein kleines Bild. | style:skizziert, mood:friedlich, theme:Familie, theme:Könige, setting:Palast, technique:Bleistift |
| `z-ai/glm-5.3-flash@low` | Familie mit Kronen und Herz · Die königliche Familie · ein Zimmer mit Bildern und Blumen | Eine Familienszene mit mehreren Personen, zwei tragen Kronen, einer ein Herz auf dem Pulli. Dazu gibt es ein Herz mit Buch, einen Blumentopf und ein Bild mit lächelndem Gesicht. | style:kindgerecht, style:einfach, mood:fröhlich, theme:familie, setting:zuhause, technique:stift |
| `mistralai/mistral-small-2603` | Kinder spielen im Garten · Im Garten der Freunde · ein Garten mit einem Haus und einem Baum unter der Sonne | Ein Bild mit Kindern, einem Hund und einem Haus im Garten. Die Sonne scheint und eine Wolke ist am Himmel. | style:kindlich, style:einfach, mood:fröhlich, mood:friedlich, theme:Freundschaft, theme:Spiel, setting:Garten, setting:Haus, technique:Bleistift, technique:Buntstift |
| `deepseek/deepseek-v4-flash-vision-exp@none` | Vier Prinzessinnen · Prinzessinnen-Treffen · Ein Raum mit einem Bild an der Wand und einer Blume | Das Bild zeigt eine Gruppe von Mädchen, die wie Prinzessinnen aussehen. Sie haben Kronen, schöne Kleider und Lächeln im Gesicht. In der Ecke ist ein Bild mit einem Gesicht zu sehen. | style:einfach, mood:fröhlich, theme:Prinzessinnen, theme:Familie, setting:Zuhause, technique:Bleistift |
| `qwen/qwen3-vl-235b-a22b-instruct` | Prinzessin und Prinz mit Freunden · Prinzessinnen- und Prinzenfest · Ein magischer Palastgarten mit Blumen und freundlichen Figuren. | Ein Kind hat eine Gruppe von Prinzessinnen und Prinzen gezeichnet, die alle Krone tragen und lächeln. Es gibt auch kleine Dinge wie eine Blume, ein Herz und einen Fernseher. Die Figuren stehen nebeneinander und wirken freundlich. | style:scribbly, style:childlike, mood:cheerful, mood:sweet, theme:family, theme:friendship, setting:palace, setting:garden, technique:pencil, technique:crayon |
| `anthropic/claude-sonnet-5.5@low` | Meine Familie als Prinzessinnen · Die Königsfamilie · ein Fest bei der Königsfamilie | Fünf lächelnde Figuren stehen nebeneinander, die meisten mit Krone. Oben sind ein Bild und ein Herz zu sehen. | mood:fröhlich, theme:Familie, technique:Bleistift |
| `openai/gpt-6-sol@none` | Fünf Personen mit Kronen · Die fünf Kronen · bei fünf Personen mit Kronen | Fünf Personen mit Kronen stehen nebeneinander. Oben sind ein gerahmtes Gesicht, ein Herz und ein kleiner Blumentopf gezeichnet. | style:Strichzeichnung, mood:fröhlich, theme:Menschen, theme:Kronen, technique:Bleistift |
| `google/gemini-3.1-pro-preview@low` | Die königliche Familie · Der große Thronsaal · in einem prächtigen Schloss, in dem die Königsfamilie lebt | Eine Zeichnung einer glücklichen Königsfamilie. Man sieht einen König, eine Königin und drei kleine Prinzessinnen. | style:Strichmännchen, style:kindlich, mood:fröhlich, mood:liebevoll, theme:Familie, theme:Königtum, theme:Fantasie, setting:Schloss, setting:Zimmer, technique:Bleistift, technique:Buntstift |
| `meta/muse-ember-1.1:free@minimal` | Eine fröhliche Königsfamilie · Die Königsfamilie stellt sich vor · in einem hellen Zimmer mit Bildern an der Wand | Eine Familie aus fünf lächelnden Figuren steht nebeneinander, die großen mit Kronen und Kleidern mit Sternen. Oben links hängen ein Bild mit einem lächelnden Gesicht und ein Herz an der Wand. | style:scribbly, style:einfach, mood:fröhlich, mood:warm, theme:Familie, theme:Freundschaft, setting:Zimmer, setting:Innenraum, technique:Bleistift, technique:Filzstift |

Figures per model: what · name · role · size · view · matched target (IoU) · tags · extras (what the parser could not map, as written)

- `anthropic/claude-haiku-5.5@low`:
  - Frau mit Krone und langen Haaren · die grosse Prinzessin · actor · medium · front · large princess (0.75) · kind:person, kind:prinzessin, form:lang, mood:fröhlich, character:freundlich, pose:stehend
  - Mädchen mit Zopf und Stern auf dem Kleid · Zopf-Mädchen · actor · medium · front · princess with star (0.88) · kind:person, kind:kind, form:lang, mood:fröhlich, character:freundlich, pose:stehend
  - Person mit Brille und Herz auf dem Shirt · der Mann mit Brille · actor · medium · front · princess with glasses (0.68) · kind:person, form:lang, mood:fröhlich, character:freundlich, pose:stehend
  - kleines Mädchen mit Krone · das kleine Mädchen · actor · small · front · child (0.56) · kind:person, kind:kind, form:klein, mood:fröhlich, character:freundlich, pose:stehend
  - Mädchen mit Krone links · – · actor · medium · front · princess left (0.84) · kind:person, form:lang, mood:ruhig, pose:sitzend
  - Bild an der Wand mit Smiley · das Bild · fixed · medium · none · picture frame (0.94) · kind:bild, form:viereckig, mood:fröhlich
  - Herz · – · movable · tiny · none · cupcake (0.68) · kind:form, form:herzförmig
  - Blumentopf · – · movable · small · front · flower pot (0.85) · kind:pflanze, form:rund
- `google/gemini-3.8-flash@low`:
  - Königin mit Krone und Tasche · Königin · actor · medium · front · large princess (0.85) · kind:person, kind:Königin, form:lang, mood:freundlich, mood:fröhlich, character:herzlich, character:anmutig, pose:stehend
  - König mit Brille und Krone · König · actor · medium · front · princess with glasses (0.92) · kind:person, kind:König, form:lang, mood:fröhlich, mood:heiter, character:liebenswürdig, character:gutmütig, pose:stehend
  - Prinzessin mit langem Zopf · Große Schwester · actor · medium · front · princess with star (0.88) · kind:person, kind:Prinzessin, form:lang, mood:fröhlich, character:aufgeweckt, pose:stehend
  - Prinzessin mit Pferdeschwanz · Mittlere Schwester · actor · medium · front · no match · kind:person, kind:Prinzessin, form:lang, mood:fröhlich, character:fröhlich, pose:stehend · extras: `{"box":[0.012,0.514,1.189,0.987]}`
  - kleines Prinzessinnen-Kind · Kleinste Prinzessin · actor · small · front · child (0.88) · kind:person, kind:Kind, form:klein, mood:zufrieden, character:neugierig, pose:stehend
  - Bild mit Gesicht · Wandbild · fixed · small · front · picture frame (0.81) · kind:Möbel, kind:Bild, form:eckig, mood:fröhlich
  - Herz mit Streifen · Gestreiftes Herz · movable · tiny · front · cupcake (0.74) · kind:Symbol, kind:Herz, form:herzförmig, mood:liebevoll
  - Blumentopf · Blume im Topf · movable · tiny · front · no match · kind:Pflanze, kind:Blume, form:klein, mood:friedlich · extras: `{"box":[0.344,0.81,0.402,0.161]}`
- `google/gemini-3.8-flash`:
  - Königin mit Krone und Umhängetasche · Königin-Mama · actor · medium · front · large princess (0.86) · kind:person, kind:königin, form:lang, mood:fröhlich, mood:stolz, character:freundlich, character:liebevoll, pose:stehend
  - König mit Brille und Herzkrone · König-Papa · actor · medium · front · princess with glasses (0.91) · kind:person, kind:könig, form:lang, mood:fröhlich, character:fröhlich, character:beschützend, pose:stehend
  - Prinzessin mit langem Zopf · Prinzessin mit Zopf · actor · medium · front · princess with star (0.92) · kind:person, kind:prinzessin, form:aufrecht, mood:fröhlich, character:munter, character:freundlich, pose:stehend
  - Kleine Prinzessin · Kleine Prinzessin · actor · medium · front · princess left (0.79) · kind:person, kind:prinzessin, form:schmal, mood:fröhlich, character:neugierig, pose:stehend
  - Winziges Prinzessinnen-Kind · Püppchen · actor · small · front · child (0.92) · kind:person, kind:kind, form:klein, mood:fröhlich, character:süß, pose:stehend
  - Bild mit Gesicht an der Wand · Wandbild · fixed · small · front · picture frame (0.83) · kind:bild, form:eckig, mood:fröhlich
  - Gestreiftes Herz · Herzchen · movable · small · none · cupcake (0.81) · kind:deko, form:herzförmig, mood:liebevoll
  - Kleine Vase mit Blumen · Blümchen · movable · tiny · front · flower pot (0.65) · kind:pflanze, kind:blume, form:klein, mood:friedlich
- `google/gemini-3.1-flash-lite@low`:
  - Person mit Zopf und Krone · Das erste Mädchen · actor · medium · front · princess left (0.75) · kind:Person, kind:Mädchen, form:lang, form:rund, mood:fröhlich, character:freundlich, pose:stehend
  - Person mit langem Zopf und Stern · Das zweite Mädchen · actor · medium · front · princess with star (0.86) · kind:Person, kind:Mädchen, form:lang, mood:ruhig, character:lieb, pose:stehend
  - Kleine Figur mit Krone · Das kleine Kind · actor · small · front · child (0.80) · kind:Person, kind:Kind, form:klein, form:rund, mood:niedlich, character:fröhlich, pose:stehend
  - Große Person mit Tasche · Die große Person · actor · large · front · large princess (0.83) · kind:Person, form:lang, mood:freundlich, character:beschützend, pose:stehend
  - Person mit Brille und Symbol · Die Person mit Brille · actor · large · front · princess with glasses (0.79) · kind:Person, form:angular, mood:fröhlich, character:klug, pose:stehend
  - Bild im Rahmen · Das Bild · fixed · small · front · picture frame (0.84) · kind:Gegenstand, form:eckig, mood:fröhlich
  - Blumentopf · Das Blümchen · fixed · tiny · front · flower pot (0.65) · kind:Pflanze, form:rund, mood:fröhlich
- `qwen/qwen3.8-flash@low`:
  - Prinzessin mit Krone und Tasche · Prinzessin mit Tasche · actor · medium · front · large princess (0.89) · kind:person, kind:prinzessin, form:lang, form:rund, mood:fröhlich, character:freundlich, character:ruhig, pose:stehend
  - Figur mit Herzkrone · Herzprinz · actor · medium · front · princess with glasses (0.91) · kind:person, kind:prinz, form:eckig, form:lang, mood:fröhlich, character:mutig, pose:stehend
  - Prinzessin mit langem Zopf · Zopfprinzessin · actor · medium · front · princess with star (0.93) · kind:person, kind:prinzessin, form:lang, form:rund, mood:fröhlich, character:neugierig, pose:stehend
  - Kleine Prinzessin mit Zopf · Kleine Prinzessin · actor · small · front · princess left (0.92) · kind:person, kind:prinzessin, form:rund, form:klein, mood:fröhlich, character:schüchtern, pose:stehend
  - Kleines Mädchen mit Krone · Kleines Mädchen · actor · small · front · child (0.77) · kind:person, kind:mädchen, form:klein, form:rund, mood:fröhlich, character:lieb, pose:stehend
  - Bild mit Lächeln · Lächelbild · movable · small · front · picture frame (0.80) · kind:bild, kind:ding, form:eckig, form:rund, mood:fröhlich
  - Herz mit Linien · Herz · movable · small · none · cupcake (0.78) · kind:herz, kind:ding, form:herzförmig, mood:lieb
  - Blume im Topf · Blumentopf · movable · small · front · flower pot (0.75) · kind:pflanze, kind:blume, form:klein, form:rund, mood:ruhig
  - Wolke oben · Wolke · fixed · huge · none · tree (0.42) · kind:wolke, kind:himmel, form:lang, form:wolkig, mood:ruhig
- `openai/gpt-6-luna@low`:
  - Bild mit einem lächelnden Gesicht · Das lächelnde Bild · movable · small · front · picture frame (0.78) · kind:Bild, kind:Gesicht, form:rechteckig, form:rund, mood:fröhlich
  - Herzförmiges Stück mit Streifen · Das Herz · movable · small · none · cupcake (0.75) · kind:Herz, form:herzförmig, form:gestreift
  - Blumentopf mit Blumen · Blumentopf · fixed · small · front · flower pot (0.65) · kind:Pflanze, kind:Blumentopf, form:rund, form:eckig
  - Mädchen mit Schleife und Rock · Das Mädchen im Rock · actor · medium · front · princess left (0.92) · kind:Person, kind:Mädchen, form:rund, mood:fröhlich, character:freundlich, pose:sitzend
  - Mädchen mit langem Zopf · Das Mädchen mit Zopf · actor · medium · front · princess with star (0.92) · kind:Person, kind:Mädchen, form:rund, mood:fröhlich, character:freundlich, pose:stehend
  - Kleines Mädchen mit Kleid · Das kleine Mädchen · actor · small · front · child (0.86) · kind:Person, kind:Mädchen, form:rund, mood:fröhlich, character:freundlich, pose:stehend
  - Frau mit langem Haar und Rock · Die Frau mit langem Haar · actor · medium · front · large princess (0.83) · kind:Person, kind:Frau, form:rund, form:lang, mood:fröhlich, character:freundlich, pose:stehend
  - Person mit Herz auf dem Oberteil · Die Person mit Herz · actor · medium · front · princess with glasses (0.94) · kind:Person, form:rund, mood:fröhlich, character:freundlich, pose:stehend
- `meta/muse-ember@minimal`:
  - Mädchen mit Zopf · die Kleine mit Zopf · actor · medium · front · princess left (0.92) · kind:Person, kind:Mädchen, form:rund, form:lang, mood:fröhlich, character:fröhlich, character:freundlich, pose:stehend
  - Mädchen mit Flechtzopf · das Mädchen mit Flechtzopf · actor · medium · front · princess with star (0.84) · kind:Person, kind:Mädchen, form:rund, form:lang, mood:fröhlich, character:fröhlich, character:mutig, pose:stehend
  - kleine Prinzessin · die kleine Prinzessin · actor · small · front · child (0.79) · kind:Person, kind:Prinzessin, form:rund, form:lang, mood:fröhlich, character:süß, character:fröhlich, pose:stehend
  - große Prinzessin mit Krone · die große Prinzessin · actor · large · front · large princess (0.79) · kind:Person, kind:Prinzessin, form:rund, form:lang, mood:ruhig, mood:fröhlich, character:freundlich, character:ruhig, pose:stehend
  - Mann mit Brille · der Mann mit Brille · actor · large · front · princess with glasses (0.87) · kind:Person, kind:Mann, form:rund, form:lang, mood:fröhlich, character:freundlich, character:lustig, pose:stehend
  - Bild mit Gesicht · das lächelnde Bild · fixed · small · none · picture frame (0.79) · kind:Bild, kind:Wandbild, form:rechteckig, mood:fröhlich
  - Herz an der Wand · das gestreifte Herz · fixed · small · none · cupcake (0.61) · kind:Herz, kind:Deko, form:herzförmig, mood:freundlich
  - Blume im Topf · die kleine Blume · fixed · tiny · none · flower pot (0.63) · kind:Pflanze, kind:Blume, form:rund, mood:freundlich
- `google/gemma-4-31b-it`:
  - Mädchen mit Krone · Kleine Prinzessin · actor · medium · front · princess left (0.84) · kind:Person, kind:Mädchen, form:angular, mood:ruhig, character:freundlich, pose:stehend
  - Mädchen mit Krone und Zopf · Prinzessin mit Zopf · actor · medium · front · princess with star (0.90) · kind:Person, kind:Mädchen, form:angular, mood:fröhlich, character:neugierig, pose:stehend
  - kleines Mädchen mit Blumenkranz · Blumenmädchen · actor · small · front · child (0.79) · kind:Person, kind:Mädchen, form:angular, mood:ruhig, character:schüchtern, pose:stehend
  - Mädchen mit Krone und Tasche · Große Prinzessin · actor · medium · front · large princess (0.88) · kind:Person, kind:Mädchen, form:angular, mood:fröhlich, character:mutig, pose:stehend
  - Person mit Krone · König · actor · medium · front · princess with glasses (0.90) · kind:Person, form:angular, mood:ruhig, character:freundlich, pose:stehend
  - Herz · Liebesherz · movable · small · none · cupcake (0.73) · kind:Symbol, form:herzförmig, mood:liebevoll
  - Blumenstrauß · Blümchen · movable · small · front · flower pot (0.33) · kind:Pflanze, kind:Blume, form:rund, mood:fröhlich
  - Bild mit Gesicht · Foto · movable · small · front · picture frame (0.69) · kind:Gegenstand, form:angular, mood:fröhlich
- `z-ai/glm-5.3-flash@low`:
  - kleines Mädchen mit Ponyschwanz · Lotte · actor · medium · front · princess left (0.85) · kind:person, kind:mädchen, form:rund, mood:fröhlich, character:verspielt, pose:stehend
  - Mädchen mit geflochtenem Zopf · Zöpfi · actor · medium · front · princess with star (0.77) · kind:person, kind:mädchen, form:lang, mood:fröhlich, character:freundlich, pose:stehend
  - kleine Prinzessin mit Krone · Mini-Prinzessin · actor · small · front · child (0.58) · kind:person, kind:prinzessin, form:klein, mood:fröhlich, character:niedlich, pose:stehend
  - Dame mit Krone und Tasche · Königin Luise · actor · medium · front · large princess (0.70) · kind:person, kind:königin, form:lang, mood:froh, character:stolz, pose:stehend
  - Erwachsener mit Brille und Herz · Papa Herz · actor · large · front · princess with glasses (0.90) · kind:person, kind:papa, form:groß, mood:froh, character:nett, pose:stehend
  - Herz mit Buch · Buchherz · movable · tiny · none · cupcake (0.64) · kind:herz, form:herzförmig
  - Bilderrahmen mit Gesicht · Smiley-Bild · fixed · small · front · picture frame (0.47) · kind:bild, kind:rahmen, form:eckig, mood:fröhlich
  - Blumentopf mit Blumen · Blümli · movable · small · front · flower pot (0.52) · kind:pflanze, kind:blumentopf, form:klein, mood:ruhig
- `mistralai/mistral-small-2603`:
  - Kind mit Ball · Lina · actor · small · side 180° · princess left (0.41) · kind:person, kind:Kind, form:lang, mood:fröhlich, character:verspielt, pose:stehend
  - Hund · Bello · actor · small · side 180° · princess with star (0.33) · kind:tier, kind:Hund, form:rund, mood:freundlich, character:treu, pose:sitzend
  - Kind mit Krone · Prinzessin · actor · small · front · no match · kind:person, kind:Prinzessin, form:lang, mood:glücklich, character:freundlich, pose:stehend
  - Kind mit Regenschirm · Tom · actor · small · side 0° · large princess (0.33) · kind:person, kind:Kind, form:lang, mood:nachdenklich, character:ruhig, pose:stehend
  - Kind mit Blume · Emma · actor · small · side 180° · no match · kind:person, kind:Kind, form:rund, mood:fröhlich, character:lieb, pose:stehend
  - Haus · das Haus · fixed · medium · front · princess with glasses (0.40) · kind:gebäude, kind:Haus, form:eckig, mood:gemütlich
  - Baum · der Baum · fixed · large · side 180° · no match · kind:pflanze, kind:Baum, form:rund, mood:friedlich
  - Wolke · die Wolke · fixed · large · none · no match · kind:wetter, kind:Wolke, form:rund, mood:leicht
  - Sonne · die Sonne · fixed · huge · none · no match · kind:wetter, kind:Sonne, form:rund, mood:warm
  - Regenschirm · der Regenschirm · movable · small · side 0° · no match · kind:gegenstand, kind:Regenschirm, form:rund, mood:schützend
  - Ball · der Ball · movable · tiny · none · no match · kind:spielzeug, kind:Ball, form:rund, mood:fröhlich
  - Blume · die Blume · movable · tiny · none · no match · kind:pflanze, kind:Blume, form:rund, mood:fröhlich
- `deepseek/deepseek-v4-flash-vision-exp@none`:
  - Mädchen mit Zöpfen und Krone · Lieschen · actor · medium · front · princess left (0.70) · kind:person, kind:Mädchen, form:rund, mood:fröhlich, character:freundlich, pose:stehend
  - Mädchen mit Zopf und Stern · Sternenkind · actor · medium · front · princess with star (0.63) · kind:person, kind:Mädchen, form:rund, mood:fröhlich, character:freundlich, pose:stehend
  - Mädchen mit Krone und Kleid · Prinzessin · actor · medium · front · large princess (0.65) · kind:person, kind:Prinzessin, form:rund, mood:fröhlich, character:freundlich, pose:stehend
  - Mädchen mit Brille und Krone · Brillenkind · actor · medium · front · princess with glasses (0.57) · kind:person, kind:Mädchen, form:rund, mood:fröhlich, character:klug, pose:stehend
  - Mädchen mit Häschenohren · Häschenkind · actor · small · front · child (0.61) · kind:person, kind:Mädchen, form:rund, mood:fröhlich, character:verspielt, pose:stehend
  - Bild mit Gesicht · Bild · fixed · small · front · picture frame (0.37) · kind:Bild, form:eckig, mood:fröhlich
  - Blumentopf · Blume · fixed · small · front · squiggle (0.36) · kind:Pflanze, kind:Blume, form:rund
  - Wolke · Wolke · fixed · huge · none · tree (0.39) · kind:Wolke, form:rund
- `qwen/qwen3-vl-235b-a22b-instruct`:
  - Prinzessin mit Krone und langen Haaren · Prinzessin Lina · actor · large · front · large princess (0.75) · kind:person, kind:princess, form:angular, form:round, mood:cheerful, mood:calm, character:kind, character:graceful, pose:standing
  - Prinz mit Krone und Superhelden-Anzug · Prinz Max · actor · large · front · princess with glasses (0.91) · kind:person, kind:prince, form:angular, form:round, mood:calm, mood:serious, character:brave, character:strong, pose:standing
  - kleine Prinzessin mit Zopf und Krone · Prinzessin Mia · actor · medium · front · princess with star (0.88) · kind:person, kind:princess, form:round, form:angular, mood:cheerful, mood:sweet, character:playful, character:curious, pose:standing
  - kleines Mädchen mit Krone · Kleine Lina · actor · small · front · child (0.89) · kind:person, kind:girl, form:round, form:angular, mood:cheerful, mood:sweet, character:shy, character:sweet, pose:standing
  - kleines Mädchen mit langen Haaren · Kleine Mia · actor · small · front · princess left (0.79) · kind:person, kind:girl, form:round, form:angular, mood:cheerful, mood:sweet, character:playful, character:curious, pose:standing
  - kleine Blume in einem Topf · Blume · fixed · tiny · front · flower pot (0.73) · kind:plant, kind:flower, form:round, form:angular, mood:calm, mood:sweet
  - Herz mit Streifen · Herz · movable · tiny · front · cupcake (0.56) · kind:toy, kind:heart, form:heart-shaped, form:round, mood:cheerful, mood:sweet
  - Fernseher mit lächelndem Gesicht · Fernseher · movable · small · front · picture frame (0.78) · kind:toy, kind:television, form:rectangular, form:angular, mood:cheerful, mood:calm
  - kleiner Vogel · Vogel · movable · tiny · side 0° · squiggle (0.51) · kind:animal, kind:bird, form:angular, form:round, mood:cheerful, mood:calm, pose:flying
- `anthropic/claude-sonnet-5.5@low`:
  - Frau mit Krone und langen Haaren · die Königin · actor · medium · front · large princess (0.85) · kind:Person, kind:Königin, form:lang, mood:fröhlich, character:freundlich, pose:stehend
  - Person mit Brille und Mütze · der große Mann · actor · medium · front · princess with glasses (0.85) · kind:Person, form:lang, form:eckig, mood:fröhlich, character:freundlich, pose:stehend
  - Mädchen mit Krone und Zopf · die Prinzessin · actor · medium · front · princess with star (0.88) · kind:Person, kind:Prinzessin, form:rund, mood:fröhlich, character:freundlich, pose:stehend
  - Mädchen mit Krone und Pferdeschwanz · – · actor · medium · front · princess left (0.85) · kind:Person, kind:Prinzessin, form:lang, mood:fröhlich, character:freundlich, pose:stehend
  - kleines Kind mit Krone · das Kleine · actor · small · front · child (0.86) · kind:Person, kind:Kind, form:klein, mood:fröhlich, character:neugierig, pose:stehend
  - Bild mit lächelndem Gesicht · – · fixed · small · front · picture frame (0.83) · kind:Bild, form:eckig, mood:fröhlich
  - Herz mit Streifen · – · movable · small · front · cupcake (0.75) · kind:Herz, form:herzförmig, mood:liebevoll
- `openai/gpt-6-sol@none`:
  - große Person mit Kleid und Krone · die große Person · actor · medium · front · large princess (0.91) · kind:Person, form:lang, mood:freundlich, pose:stehend
  - große Person mit Krone · die Person rechts · actor · medium · front · princess with glasses (0.96) · kind:Person, form:lang, mood:fröhlich, pose:stehend
  - Person mit Kleid und Krone · die Person in der Mitte · actor · medium · front · princess with star (0.95) · kind:Person, form:breit, mood:fröhlich, pose:stehend
  - Person mit Kleid und Krone · die Person links · actor · medium · front · princess left (0.97) · kind:Person, form:breit, mood:fröhlich, pose:stehend
  - kleine Person mit Krone · die kleine Person · actor · medium · front · child (0.89) · kind:Person, form:klein, mood:fröhlich, pose:stehend
  - Bild mit Gesicht · das Bild · fixed · small · front · picture frame (0.84) · kind:Bild, form:eckig, mood:fröhlich
  - Blumentopf · die Topfblume · movable · small · none · flower pot (0.66) · kind:Pflanze, kind:Topfblume, form:rund, form:eckig
  - Herz mit Streifen · das Herz · movable · small · none · cupcake (0.82) · kind:Herz, form:herzförmig
- `google/gemini-3.1-pro-preview@low`:
  - Prinzessin mit Krone · Königin · actor · medium · front · large princess (0.91) · kind:Person, kind:Prinzessin, kind:Königin, form:lang, mood:fröhlich, character:freundlich, pose:stehend
  - König mit Herz-Hut · König · actor · medium · front · princess with glasses (0.95) · kind:Person, kind:König, form:lang, mood:fröhlich, character:freundlich, pose:stehend
  - Prinzessin mit Zopf · Prinzessin · actor · medium · front · princess with star (0.88) · kind:Person, kind:Prinzessin, kind:Mädchen, form:rundlich, form:lang, mood:fröhlich, character:freundlich, pose:stehend
  - kleine Prinzessin · Kleine Prinzessin · actor · small · front · princess left (0.90) · kind:Person, kind:Prinzessin, kind:Mädchen, kind:Kind, form:klein, mood:fröhlich, character:freundlich, pose:stehend
  - winzige Prinzessin · Mini-Prinzessin · actor · tiny · front · child (0.86) · kind:Person, kind:Prinzessin, kind:Mädchen, kind:Kind, form:klein, form:schmal, mood:fröhlich, character:freundlich, character:süß, pose:stehend
  - Bild mit Gesicht · Porträt · fixed · medium · front · picture frame (0.84) · kind:Möbel, kind:Bild, kind:Dekoration, form:eckig, mood:fröhlich
  - Herz mit Streifen · Gestreiftes Herz · fixed · small · front · cupcake (0.78) · kind:Symbol, kind:Herz, form:herzförmig, mood:liebevoll
  - Vase mit Blume · Blumenvase · fixed · small · front · flower pot (0.60) · kind:Pflanze, kind:Blume, kind:Gegenstand, kind:Vase, form:eckig, form:rund, mood:friedlich
  - fliegender Vogel · Vögelchen · actor · tiny · side 180° · squiggle (0.61) · kind:Tier, kind:Vogel, form:klein, mood:frei, character:munter, pose:fliegend
- `meta/muse-ember-1.1:free@minimal`:
  - große Frau mit Krone · Königin Mira · actor · medium · front · large princess (0.93) · kind:person, kind:Frau, kind:Königin, form:lang, mood:fröhlich, mood:ruhig, character:freundlich, character:ruhig, pose:stehend
  - großer Mann mit Hut · König Ben · actor · medium · front · princess with glasses (0.93) · kind:person, kind:Mann, kind:König, form:lang, mood:fröhlich, character:freundlich, pose:stehend
  - Mädchen mit Zopf und Buch · Lili mit Buch · actor · medium · front · princess with star (0.94) · kind:person, kind:Mädchen, form:rund, mood:fröhlich, character:fröhlich, character:neugierig, pose:stehend
  - Mädchen mit Pferdeschwanz · Mia · actor · medium · front · princess left (0.94) · kind:person, kind:Mädchen, form:lang, mood:fröhlich, character:fröhlich, pose:stehend
  - kleines Kind mit Krone · kleine Fee · actor · small · front · child (0.84) · kind:person, kind:Kind, form:klein, form:rund, mood:fröhlich, character:süß, character:fröhlich, pose:stehend
  - Bild mit lächelndem Gesicht · lächelndes Bild · fixed · medium · front · picture frame (0.78) · kind:Bild, kind:Wandbild, form:rechteckig, form:rund, mood:fröhlich
  - Herz · das Herz · movable · small · front · cupcake (0.83) · kind:Herz, kind:Symbol, form:herzförmig, mood:fröhlich, mood:lieb
  - kleine Blume im Topf · kleine Blume · fixed · tiny · none · flower pot (0.73) · kind:Pflanze, kind:Blume, form:rund, mood:ruhig

### animals-in-enclosures
Expected: actors bunny, frog, owl, red bird left, red bird right; items sun (scenery), box (prop), big fence (scenery), small fence (scenery), house (scenery).

| Model | Actors @0.5 / @0.3 | Items @0.5 / @0.3 | Unmatched | Roles | Time | Cost |
|---|---|---|---|---|---|---|
| `anthropic/claude-haiku-5.5@low` | 3 / 4 of 5 | 1 / 1 of 5 | 0 of 5 | 5/5 | 6.1 s | $0.0010 |
| `google/gemini-3.8-flash@low` | 5 / 5 of 5 | 3 / 3 of 5 | 1 of 9 | 8/8 | 13.9 s | $0.0100 |
| `google/gemini-3.8-flash` | 5 / 5 of 5 | 2 / 2 of 5 | 0 of 7 | 7/7 | 18.4 s | $0.0135 |
| `google/gemini-3.1-flash-lite@low` | 5 / 5 of 5 | 2 / 2 of 5 | 0 of 7 | 7/7 | 7.6 s | $0.0054 |
| `qwen/qwen3.8-flash@low` | 5 / 5 of 5 | 5 / 5 of 5 | 0 of 10 | 10/10 | 78.0 s | $0.0037 |
| `openai/gpt-6-luna@low` | 5 / 5 of 5 | 5 / 5 of 5 | 0 of 10 | 10/10 | 9.2 s | $0.0009 |
| `meta/muse-ember@minimal` | 5 / 5 of 5 | 2 / 2 of 5 | 0 of 7 | 7/7 | 4.7 s | $0.0007 |
| `google/gemma-4-31b-it` | 0 / 1 of 5 | 0 / 1 of 5 | 5 of 7 | 2/2 | 9.6 s | $0.0007 |
| `z-ai/glm-5.3-flash@low` | 4 / 5 of 5 | 4 / 4 of 5 | 0 of 9 | 9/9 | 7.6 s | $0.0005 |
| `mistralai/mistral-small-2603` | 1 / 3 of 5 | 0 / 0 of 5 | 6 of 9 | 3/3 | 8.4 s | $0.0011 |
| `deepseek/deepseek-v4-flash-vision-exp@none` | 0 / 2 of 5 | 1 / 1 of 5 | 3 of 6 | 3/3 | 15.4 s | $0.0009 |
| `qwen/qwen3-vl-235b-a22b-instruct` | 4 / 5 of 5 | 1 / 1 of 5 | 1 of 7 | 6/6 | 83.4 s | $0.0018 |
| `anthropic/claude-sonnet-5.5@low` | 5 / 5 of 5 | 2 / 2 of 5 | 0 of 7 | 7/7 | 8.5 s | $0.0239 |
| `openai/gpt-6-sol@none` | 5 / 5 of 5 | 3 / 3 of 5 | 0 of 8 | 8/8 | 9.2 s | $0.0140 |
| `google/gemini-3.1-pro-preview@low` | 5 / 5 of 5 | 4 / 4 of 5 | 0 of 9 | 9/9 | 20.1 s | $0.0367 |
| `meta/muse-ember-1.1:free@minimal` | 5 / 5 of 5 | 3 / 3 of 5 | 0 of 8 | 8/8 | 6.5 s | $0.0000 |

| Model | Title · stage set · setting | Summary | Drawing tags |
|---|---|---|---|
| `anthropic/claude-haiku-5.5@low` | Tiere auf der Wiese · Tiere auf der Wiese · eine Wiese mit Zaun und einem kleinen Haus | Ein Hase, ein Frosch und eine Figur mit Kapuze stehen auf einer Wiese hinter einem Zaun. Rechts stehen zwei rote Vögel neben einem kleinen Haus. | mood:fröhlich, theme:Freundschaft, theme:Tiere, setting:Wiese, technique:Buntstift, technique:Bleistift |
| `google/gemini-3.8-flash@low` | Tiere auf der Wiese · Der fröhliche Tiergarten · Eine grüne Wiese mit eingezäunten Gehegen und einem breiten Weg. | Auf einer weiten Wiese mit einem Weg stehen zwei kleine Gehege. In einem wohnen ein Hase, ein Frosch und eine Eule, im anderen zwei rote Hühner mit ihrem Häuschen. | style:niedlich, style:zart, mood:friedlich, mood:fröhlich, mood:gemütlich, theme:Tiere, theme:Bauernhof, theme:Freundschaft, setting:Wiese, setting:Gehege, setting:Weg, technique:Buntstift, technique:Bleistift |
| `google/gemini-3.8-flash` | Tiere auf der Wiese · Der kleine Tierhof · eine weite Wiese mit Zäunen unter einer warmen Morgensonne | Auf einer sonnigen Wiese stehen ein Hase, ein Frosch und eine Eule in einem Gehege beisammen. Daneben haben zwei rote Hühner ihr eigenes kleines Häuschen. | style:niedlich, style:klar, mood:friedlich, mood:fröhlich, mood:sonnig, theme:Tiere, theme:Bauernhof, theme:Freundschaft, setting:Wiese, setting:Gehege, setting:Bauernhof, technique:Buntstift, technique:Bleistift |
| `google/gemini-3.1-flash-lite@low` | Tiere auf der Wiese · Eine Wiese voller Freunde · Eine grüne Wiese mit eingezäunten Bereichen. | Ein Bild mit verschiedenen Tieren auf einer Wiese. Es gibt einen Hasen, einen Frosch, eine Eule und zwei rote Vögel bei ihrem Häuschen. | style:kindlich, mood:friedlich, theme:Tiere, theme:Freundschaft, setting:Wiese, technique:Buntstift |
| `qwen/qwen3.8-flash@low` | Tiere im Gehege · Ein Tag im Tiergehege · Auf einer Wiese mit zwei Gehegen und einem kleinen Häuschen. | Das Bild zeigt drei Tiere in einem Zaun: ein Kaninchen, einen Frosch und eine Katze. Rechts stehen zwei Vögel neben einem kleinen Haus, oben links scheint die Sonne. | style:kindlich, style:einfach, mood:friedlich, mood:fröhlich, theme:Tiere, theme:Freundschaft, theme:Gehege, setting:Wiese, setting:Gehege, technique:Buntstift, technique:Filzstift |
| `openai/gpt-6-luna@low` | Tiere bei den ovalen Zäunen · Die Tiere auf der Wiese · Eine Wiese mit zwei ovalen Zäunen und einem kleinen Haus | Ein Hase, ein Frosch und eine Figur mit spitzer Kapuze stehen in einem großen ovalen Zaun. Zwei rote Vögel und ein kleines Haus sind bei einem kleineren Zaun zu sehen. | style:Kinderzeichnung, mood:ruhig, mood:freundlich, theme:Tiere, theme:Natur, setting:Wiese, technique:Buntstift, technique:Bleistift |
| `meta/muse-ember@minimal` | Tierfreunde auf der Wiese · Die Tierfreunde auf der Wiese · eine Wiese mit Weg und einer kleinen Hütte | Auf einer Wiese stehen eingezäunt ein Hase, ein Frosch und eine braune Eule. Rechts steht eine kleine Hütte mit zwei roten Vögeln daneben. Oben links leuchtet die Sonne. | style:einfach, style:kindlich, mood:fröhlich, mood:ruhig, theme:Tiere, theme:Freundschaft, setting:Wiese, setting:Draußen, technique:Buntstift, technique:Filzstift |
| `google/gemma-4-31b-it` | Tiere auf der Wiese · Die lustige Tierversammlung · eine sonnige Wiese mit einem kleinen Vogelhaus | Eine Zeichnung von verschiedenen Tieren wie einer Eule, einem Frosch und einem Kaninchen, die auf einer Wiese zusammenkommen. Rechts stehen zwei kleine rote Vögel an ihrem Haus. | style:kindlich, mood:friedlich, theme:Tiere, theme:Freundschaft, setting:Wiese, technique:Buntstift |
| `z-ai/glm-5.3-flash@low` | Tiere im Gehege · Tiergarten auf der Wiese · Eine Wiese mit Gehegen, in denen Tiere wohnen und die Sonne scheint. | Hase, Frosch und Eule stehen in einem großen runden Gehege. Daneben wohnen zwei rote Hühner in einem kleinen Haus mit eigenem Zaun. Eine Sonne scheint über der Wiese. | style:Kind, mood:fröhlich, mood:ruhig, theme:Tiere, theme:Freundschaft, setting:Wiese, setting:Bauernhof, technique:Buntstift, technique:Aquarell |
| `mistralai/mistral-small-2603` | Tiere im Garten · Der Garten der Tiere · ein Garten mit einem Zaun und einem kleinen Haus | Ein Garten mit Tieren und einem kleinen Haus. Ein Hase, ein Hund, eine Katze und ein Schaf stehen hinter einem Zaun. Ein Huhn und ein Hahn sind auch da. Die Sonne scheint hell. | style:kindgerecht, style:bunt, mood:fröhlich, mood:friedlich, theme:tiere, theme:garten, theme:freundschaft, setting:garten, technique:buntstift |
| `deepseek/deepseek-v4-flash-vision-exp@none` | Die Tierfreunde · Die Wiese der Tierfreunde · Eine grüne Wiese mit einem kleinen Vogelhaus | Drei Freunde sitzen auf einer Wiese: ein Hund, ein Frosch und eine Katze. Auf der anderen Seite wohnen zwei rote Vögel in einem kleinen Haus. | mood:fröhlich, theme:freundschaft, theme:tiere, setting:wiese, technique:bleistift, technique:buntstift |
| `qwen/qwen3-vl-235b-a22b-instruct` | Tiere auf der Wiese · Tiere auf der Wiese · auf einer grünen Wiese unter einer gelben Sonne | Auf einer grünen Wiese stehen ein Kaninchen, ein Frosch und eine Eule nebeneinander. Rechts davon sind zwei Hühner neben einem kleinen Haus. Oben leuchtet die Sonne. | style:kindlich, style:farbig, mood:fröhlich, mood:friedlich, theme:Tiere, theme:Freundschaft, setting:Wiese, setting:Garten, technique:Buntstift, technique:Bleistift |
| `anthropic/claude-sonnet-5.5@low` | Tiere in ihren Gehegen · Auf der Tierwiese · eine Wiese mit Zäunen und einem kleinen Häuschen | Ein Hase, ein Frosch und eine Eule stehen in einem Gehege mit Zaun. Daneben sind zwei rote Vögel bei einem Häuschen. Ringsum ist Gras. | mood:ruhig, mood:freundlich, theme:Tiere, theme:Freundschaft, setting:Wiese, setting:Bauernhof, technique:Buntstift, technique:Bleistift |
| `openai/gpt-6-sol@none` | Tiere auf der Wiese · Die Tiere und das kleine Häuschen · eine Wiese mit einem kleinen Häuschen unter der Sonne | Drei Tiere sind auf einer Wiese zu sehen. Weiter rechts stehen zwei rote Vögel neben einem kleinen Häuschen. Oben links scheint eine blasse Sonne. | style:zart, mood:fröhlich, mood:ruhig, theme:Tiere, setting:Wiese, technique:Buntstift, technique:Bleistift |
| `google/gemini-3.1-pro-preview@low` | Tiere auf der Wiese · Tierpark auf der Wiese · eine weite, grüne Wiese mit Wegen und eingezäunten Plätzen für Tiere, an einem sonnigen Tag | Eine friedliche Wiese mit Wegen. Ein Hase, ein Frosch und eine Eule stehen zusammen in einem großen Gehege. Daneben haben zwei kleine Vögel ihr eigenes kleines Gehege mit einem Vogelhaus. | style:kindlich, style:Buntstift, mood:ruhig, mood:friedlich, mood:fröhlich, theme:Tiere, theme:Natur, setting:Wiese, setting:Weg, technique:Bleistift, technique:Buntstift |
| `meta/muse-ember-1.1:free@minimal` | Tiere auf der Wiese · Die Tiere auf der Wiese · eine Wiese unter der Sonne mit zwei eingezäunten Bereichen | Auf einer Wiese mit Gras stehen ein Hase, ein Frosch und eine braune Eule in einem großen eingezäunten Bereich. Rechts stehen zwei rote Hühner mit einem kleinen Haus in einem kleineren Bereich. Oben links leuchtet die Sonne. | style:niedlich, mood:fröhlich, mood:ruhig, theme:Tiere, theme:Freundschaft, setting:Wiese, technique:Buntstift, technique:Bleistift |

Figures per model: what · name · role · size · view · matched target (IoU) · tags · extras (what the parser could not map, as written)

- `anthropic/claude-haiku-5.5@low`:
  - Hase auf einem Kästchen · Hoppel · actor · small · front · bunny (0.58) · kind:animal, kind:hase, form:rund, mood:fröhlich, character:freundlich, pose:sitzend
  - grüner Frosch · Quaki · actor · small · front · frog (0.87) · kind:animal, kind:frosch, form:rund, mood:fröhlich, character:neugierig, pose:sitzend
  - Kind im braunen Umhang mit Kapuze · Rotkäppchen · actor · medium · front · owl (0.82) · kind:person, form:spitz, mood:ruhig, character:neugierig, pose:stehend
  - zwei rote Vögel · die roten Vögel · actor · small · front · red bird left (0.36) · kind:tier, kind:vogel, form:rund, mood:fröhlich, character:freundlich, pose:stehend
  - kleines Haus · das kleine Haus · fixed · medium · front · house (0.81) · kind:gebäude, kind:haus, form:spitz, mood:ruhig
- `google/gemini-3.8-flash@low`:
  - Häschen auf einer Kiste · Häschen · actor · small · front · bunny (0.59) · kind:Tier, kind:Hase, form:rundlich, mood:fröhlich, mood:lieb, character:neugierig, character:sanft, pose:sitzend
  - Frosch · Fröschlein · actor · small · front · frog (0.79) · kind:Tier, kind:Frosch, form:rund, mood:ruhig, mood:freundlich, character:gelassen, pose:sitzend
  - Eule mit Kapuze · Eulchen · actor · small · front · owl (0.81) · kind:Tier, kind:Vogel, kind:Eule, form:rundlich, mood:freundlich, mood:aufmerksam, character:schlau, character:friedlich, pose:stehend
  - großes Gehege mit Zaun · großes Gehege · fixed · large · top 0° · big fence (0.87) · kind:Bauwerk, kind:Zaun, form:oval, mood:friedlich, pose:liegend
  - rotes Huhn links · Huhn Klara · actor · small · front · red bird left (0.68) · kind:Tier, kind:Vogel, kind:Huhn, form:rund, mood:fröhlich, character:lebhaft, pose:stehend
  - kleines Häuschen · Hühnerstall · fixed · medium · front · house (0.75) · kind:Gebäude, kind:Haus, form:eckig, mood:gemütlich, pose:stehend
  - rotes Huhn rechts · Huhn Berta · actor · small · front · red bird right (0.68) · kind:Tier, kind:Vogel, kind:Huhn, form:rund, mood:munter, character:neugierig, pose:stehend
  - kleines Hühnergehege mit Zaun · kleiner Hühnerzaun · fixed · medium · top 0° · small fence (0.93) · kind:Bauwerk, kind:Zaun, form:oval, mood:ruhig, pose:liegend
  - Sonne · Sonne · fixed · huge · none · no match · kind:Himmelsobjekt, kind:Sonne, form:rund, mood:friedlich, mood:warm · extras: `{"box":[0.26,0.0,0.1,0.09]}`
- `google/gemini-3.8-flash`:
  - Häschen auf einer Kiste · Häschen · actor · small · front · bunny (0.60) · kind:Tier, kind:Hase, form:rundlich, form:eckig, mood:fröhlich, mood:friedlich, character:lieb, character:neugierig, pose:sitzend
  - grüner Frosch · Froschi · actor · small · front · frog (0.85) · kind:Tier, kind:Frosch, form:rundlich, mood:fröhlich, mood:aufmerksam, character:freundlich, character:ruhig, pose:sitzend
  - braune Eule mit Kapuze · Eulchen · actor · small · front · owl (0.83) · kind:Tier, kind:Vogel, kind:Eule, form:rundlich, mood:fröhlich, mood:gemütlich, character:klug, character:lieb, pose:stehend
  - kleines Hühnerhaus · Hühnerstall · fixed · small · front · house (0.77) · kind:Gebäude, kind:Stall, form:eckig, form:spitz, mood:gemütlich, pose:stehend
  - rotes Huhn · Henni · actor · small · front · red bird left (0.74) · kind:Tier, kind:Vogel, kind:Huhn, form:rundlich, mood:fröhlich, mood:munter, character:neugierig, pose:stehend
  - rotes Huhn rechts · Hörnchen · actor · small · front · red bird right (0.71) · kind:Tier, kind:Vogel, kind:Huhn, form:rundlich, mood:fröhlich, mood:aufmerksam, character:lieb, pose:stehend
  - Sonne · Sonne · fixed · huge · none · sun (0.82) · kind:Himmelskörper, kind:Sonne, form:rund, mood:warm, mood:friedlich
- `google/gemini-3.1-flash-lite@low`:
  - Sonne · Die Sonne · fixed · huge · none · sun (0.66) · kind:Himmel, kind:Gestirn, form:rund, mood:fröhlich
  - Hase · Hoppel · actor · medium · front · bunny (0.71) · kind:Tier, kind:Hase, form:rund, mood:freundlich, character:neugierig, pose:stehend
  - Frosch · Quaki · actor · medium · front · frog (0.71) · kind:Tier, kind:Frosch, form:rund, mood:fröhlich, character:verspielt, pose:sitzend
  - Eule im Umhang · Eule · actor · medium · front · owl (0.88) · kind:Tier, kind:Eule, form:eckig, mood:geheimnisvoll, character:weise, pose:stehend
  - Roter Vogel · Piep · actor · small · front · red bird left (0.68) · kind:Tier, kind:Vogel, form:rund, mood:fröhlich, character:lebhaft, pose:stehend
  - Vogelhäuschen · Vogelhaus · fixed · small · front · house (0.94) · kind:Gebäude, kind:Häuschen, form:eckig, mood:gemütlich
  - Roter Vogel · Piep · actor · small · front · red bird right (0.78) · kind:Tier, kind:Vogel, form:rund, mood:fröhlich, character:lebhaft, pose:stehend
- `qwen/qwen3.8-flash@low`:
  - Kaninchen mit rosa Schild · Hoppel · actor · medium · front · bunny (0.82) · kind:Tier, kind:Kaninchen, form:rund, form:lang, mood:freundlich, mood:ruhig, character:neugierig, pose:stehend
  - grüner Frosch · Quax · actor · small · front · frog (0.87) · kind:Tier, kind:Frosch, form:rund, mood:fröhlich, character:lustig, pose:sitzend
  - rote Katze · Rosine · actor · medium · front · owl (0.90) · kind:Tier, kind:Katze, form:rund, form:spitz, mood:sanft, character:verschmust, pose:stehend
  - roter Vogel links · Zwitscher · actor · small · front · red bird left (0.82) · kind:Tier, kind:Vogel, form:rund, mood:munter, character:fröhlich, pose:stehend
  - roter Vogel rechts · Pieps · actor · small · front · red bird right (0.82) · kind:Tier, kind:Vogel, form:rund, mood:munter, character:neugierig, pose:stehend
  - kleines rosa Haus · Häuschen · fixed · small · front · house (0.82) · kind:Gebäude, kind:Häuschen, form:eckig, form:spitz, mood:gemütlich
  - rosa kariertes Schild · Schild · movable · small · none · box (0.91) · kind:Gegenstand, kind:Schild, form:eckig, mood:hell
  - Sonne · Sonne · fixed · huge · none · sun (0.79) · kind:Natur, kind:Sonne, form:rund, mood:warm, mood:freundlich
  - großer Zaun · Zaun · fixed · large · none · big fence (0.91) · kind:Zaun, kind:Gehege, form:lang, form:gebogen, mood:schützend
  - kleiner Zaun · kleiner Zaun · fixed · medium · none · small fence (0.73) · kind:Zaun, kind:Gehege, form:lang, form:gebogen, mood:schützend
- `openai/gpt-6-luna@low`:
  - Sonne · Die Sonne · fixed · huge · none · sun (0.80) · kind:Himmelskörper, kind:Sonne, form:rund, mood:freundlich
  - Hase · Hoppel · actor · small · front · bunny (0.71) · kind:Tier, kind:Hase, form:rund, form:lange Ohren, mood:freundlich, character:neugierig, pose:sitzend
  - Rechteckige Kiste · Die Kiste · movable · small · front · box (0.86) · kind:Gegenstand, kind:Kiste, form:rechteckig
  - Frosch · Quaki · actor · small · front · frog (0.80) · kind:Tier, kind:Frosch, form:rund, mood:fröhlich, character:freundlich, pose:sitzend
  - Figur mit spitzer Kapuze · Die Kapuzenfigur · actor · small · front · owl (0.81) · kind:Figur, kind:Kapuzenfigur, form:spitz, form:rund, mood:ruhig, pose:stehend
  - Großer ovaler Zaun · Der große Zaun · fixed · large · none · big fence (0.86) · kind:Zaun, form:oval, form:lang
  - Roter Vogel · Der rote Vogel · actor · small · front · red bird left (0.76) · kind:Tier, kind:Vogel, form:rund, mood:freundlich, character:neugierig, pose:stehend
  - Kleines Haus · Das kleine Haus · fixed · huge · front · house (0.81) · kind:Gebäude, kind:Haus, form:eckig, form:spitz
  - Roter Vogel · Der zweite Vogel · actor · small · front · red bird right (0.75) · kind:Tier, kind:Vogel, form:rund, mood:freundlich, character:neugierig, pose:stehend
  - Kleiner ovaler Zaun · Der kleine Zaun · fixed · medium · none · small fence (0.82) · kind:Zaun, form:oval, form:lang
- `meta/muse-ember@minimal`:
  - Sonne · die Sonne · fixed · huge · none · sun (0.71) · kind:Himmelskörper, kind:Sonne, form:rund, mood:ruhig, mood:freundlich
  - Hase in Kiste · Häschen · actor · small · front · bunny (0.56) · kind:Tier, kind:Hase, form:rund, mood:fröhlich, mood:ruhig, character:neugierig, character:freundlich, pose:sitzend
  - Frosch · Frosch · actor · small · front · frog (0.71) · kind:Tier, kind:Frosch, form:rund, mood:ruhig, mood:fröhlich, character:ruhig, character:freundlich, pose:sitzend
  - Eule im Kapuzenmantel · Eulchen · actor · small · front · owl (0.67) · kind:Tier, kind:Eule, form:rund, mood:fröhlich, mood:ruhig, character:freundlich, character:neugierig, pose:stehend
  - kleine Hütte · das Häuschen · fixed · large · front · house (0.60) · kind:Gebäude, kind:Haus, form:eckig, mood:ruhig, mood:gemütlich
  - roter Vogel · Pünktchen · actor · small · front · red bird left (0.72) · kind:Tier, kind:Vogel, form:rund, mood:fröhlich, character:fröhlich, character:neugierig, pose:stehend
  - roter Vogel · Rotkäppchen · actor · small · front · red bird right (0.76) · kind:Tier, kind:Vogel, form:rund, mood:fröhlich, character:fröhlich, character:neugierig, pose:stehend
- `google/gemma-4-31b-it`:
  - eine braune Eule · Eulen-Freund · actor · medium · front · no match · kind:Tier, kind:Vogel, kind:Eule, form:rund, mood:froh, character:freundlich, pose:stehend
  - ein grüner Frosch · Froschi · actor · small · front · frog (0.34) · kind:Tier, kind:Amphibie, kind:Frosch, form:rund, mood:ruhig, character:neugierig, pose:stehend
  - ein weißes Kaninchen · Häschen · actor · small · front · no match · kind:Tier, kind:Säugetier, kind:Kaninchen, form:rund, mood:froh, character:schüchtern, pose:stehend
  - ein karierter Kasten · das Häuschen · movable · small · front · no match · kind:Gegenstand, kind:Kasten, form:eckig, mood:neutral, pose:stehend
  - zwei kleine rote Vögel · Rote Vögel · actor · tiny · front · no match · kind:Tier, kind:Vogel, form:rund, mood:fröhlich, character:gesellig, pose:stehend
  - ein kleines rotes Vogelhaus · Vogelhaus · fixed · small · front · no match · kind:Gebäude, kind:Vogelhaus, form:eckig, mood:neutral, pose:stehend
  - eine gelbe Sonne · die Sonne · fixed · huge · none · sun (0.38) · kind:Himmelskörper, kind:Sonne, form:rund, mood:ruhig
- `z-ai/glm-5.3-flash@low`:
  - weißer Hase am Zaun · Hoppel · actor · small · front · bunny (0.40) · kind:Tier, kind:Hase, form:rund, mood:neugierig, pose:stehend
  - grüner Frosch · Quax · actor · small · front · frog (0.81) · kind:Tier, kind:Frosch, form:rund, mood:fröhlich, character:freundlich, pose:sitzen
  - Eule im braunen Kapuzenkleid · Ulla · actor · small · front · owl (0.84) · kind:Tier, kind:Eule, form:rund, mood:gespannt, character:weise, pose:stehend
  - rotes Huhn links · Henne · actor · small · front · red bird left (0.71) · kind:Tier, kind:Huhn, form:rund, mood:fröhlich, pose:stehend
  - rotes Huhn rechts · Küken · actor · small · front · red bird right (0.67) · kind:Tier, kind:Huhn, form:rund, mood:fröhlich, pose:stehend
  - kleines Ställchen · Hühnerhaus · fixed · small · front · house (0.81) · kind:Gebäude, kind:Haus, form:spitz
  - rundes Gehege mit Zaun · Tiergarten · fixed · large · top 0° · big fence (0.75) · kind:Zaun, kind:Gehege, form:rund
  - rundes Hühner-Gehege · Hühnerhof · fixed · medium · top 0° · small fence (0.85) · kind:Zaun, kind:Gehege, form:rund
  - Sonne am Himmel · Sonnenschein · fixed · huge · none · sun (0.75) · kind:Sonne, kind:Himmel, form:rund, mood:fröhlich
- `mistralai/mistral-small-2603`:
  - Hase mit Korb · Hoppel · actor · medium · side 180° · bunny (0.38) · kind:tier, kind:hase, form:länglich, mood:fröhlich, character:freundlich, pose:stehend
  - Hund mit Knochen · Bello · actor · small · side 180° · frog (0.60) · kind:tier, kind:hund, form:rundlich, mood:neugierig, character:verspielt, pose:stehend
  - Katze mit Schleife · Mieze · actor · small · side 180° · owl (0.40) · kind:tier, kind:katze, form:rundlich, mood:sanft, character:lieb, pose:stehend
  - Schaf mit Blumenkranz · Lamm · actor · medium · side 180° · no match · kind:tier, kind:schaf, form:rundlich, mood:fröhlich, character:freundlich, pose:stehend
  - Huhn mit Hahn · Gacker · actor · small · side 180° · no match · kind:tier, kind:huhn, kind:hahn, form:rundlich, mood:munter, character:gesellig, pose:stehend
  - Blumenstrauß · Blumen · movable · small · none · no match · kind:pflanze, kind:blume, form:rundlich, mood:fröhlich
  - Zaun · Zaun · fixed · large · none · no match · kind:zaun, form:lang, mood:neutral
  - Haus mit Blumen · Häuschen · fixed · medium · side 180° · no match · kind:gebäude, kind:haus, form:eckig, mood:gemütlich
  - Sonne · Sonne · fixed · large · none · no match · kind:himmelskörper, kind:sonne, form:rund, mood:hell
- `deepseek/deepseek-v4-flash-vision-exp@none`:
  - Hund mit Kiste · Wauwau · actor · small · front · no match · kind:tier, kind:hund, form:eckig, mood:ruhig, character:freundlich, pose:sitzend
  - Frosch · Quak · actor · small · front · no match · kind:tier, kind:frosch, form:rund, mood:munter, character:fröhlich, pose:sitzend
  - Katze mit Kapuze · Mimi · actor · medium · front · owl (0.33) · kind:tier, kind:katze, form:rund, mood:fröhlich, character:neugierig, pose:stehend
  - Häuschen · das Häuschen · fixed · small · front · house (0.60) · kind:gebäude, kind:haus, form:eckig, mood:freundlich
  - Roter Vogel links · Piepmatz · actor · tiny · front · red bird left (0.34) · kind:tier, kind:vogel, form:rund, mood:munter, character:fröhlich, pose:stehend
  - Roter Vogel rechts · Piepmatz · actor · tiny · front · no match · kind:tier, kind:vogel, form:rund, mood:munter, character:neugierig, pose:stehend
- `qwen/qwen3-vl-235b-a22b-instruct`:
  - weißes Kaninchen mit Korb · Hoppel · actor · small · front · bunny (0.56) · kind:Tier, kind:Kaninchen, form:rund, form:weich, mood:freundlich, mood:neugierig, character:neugierig, pose:stehend
  - grüner Frosch · Froschi · actor · small · front · frog (0.74) · kind:Tier, kind:Frosch, form:rund, form:dick, mood:fröhlich, mood:ruhig, character:fröhlich, pose:sitzend
  - braune Eule · Ulli · actor · medium · front · owl (0.78) · kind:Tier, kind:Eule, form:rund, form:spitz, mood:klug, mood:ruhig, character:klug, pose:stehend
  - rotes Huhn links · Henni · actor · small · front · red bird left (0.53) · kind:Tier, kind:Huhn, form:rund, form:dick, mood:fröhlich, mood:lebhaft, character:lebhaft, pose:stehend
  - rotes Huhn rechts · Henny · actor · small · front · red bird right (0.41) · kind:Tier, kind:Huhn, form:rund, form:dick, mood:fröhlich, mood:lebhaft, character:lebhaft, pose:stehend
  - kleines rosa Haus · Hühnerhaus · fixed · small · front · no match · kind:Gebäude, kind:Haus, form:dreieckig, form:eckig, mood:süß, mood:gemütlich
  - gelbe Sonne · Sonnenschein · fixed · huge · top 0° · sun (0.81) · kind:Himmel, kind:Sonne, form:rund, form:strahlend, mood:warm, mood:heiter
- `anthropic/claude-sonnet-5.5@low`:
  - Eule mit brauner Kapuze · die Eule · actor · small · front · owl (0.82) · kind:Tier, kind:Eule, form:rund, mood:freundlich, character:neugierig, pose:stehend
  - Frosch · der Frosch · actor · small · front · frog (0.78) · kind:Tier, kind:Frosch, form:rund, mood:fröhlich, character:freundlich, pose:sitzend
  - Hase hinter einem Gitterkasten · Hoppel · actor · small · front · bunny (0.64) · kind:Tier, kind:Hase, form:rund, mood:freundlich, character:schüchtern, pose:schauend
  - roter Vogel links · – · actor · small · front · red bird left (0.75) · kind:Tier, kind:Vogel, form:rund, mood:fröhlich, character:neugierig, pose:stehend
  - roter Vogel rechts · – · actor · small · front · red bird right (0.67) · kind:Tier, kind:Vogel, form:rund, mood:fröhlich, character:neugierig, pose:stehend
  - kleines Häuschen · das Häuschen · fixed · large · front · house (0.75) · kind:Gebäude, kind:Haus, form:eckig, mood:ruhig
  - Sonne · die Sonne · fixed · huge · none · sun (0.77) · kind:Himmelskörper, kind:Sonne, form:rund, mood:freundlich
- `openai/gpt-6-sol@none`:
  - Tier mit Kapuze · Kapuzi · actor · medium · front · owl (0.80) · kind:Tier, form:spitz, form:rund, mood:freundlich, pose:stehend
  - grüner Frosch · Fröschlein · actor · small · front · frog (0.79) · kind:Tier, kind:Frosch, form:rund, mood:ruhig, pose:sitzend
  - kleines Tier auf einem Kasten · Öhrchen · actor · small · front · bunny (0.76) · kind:Tier, form:rund, mood:ruhig, pose:sitzend
  - karierter Kasten · Karo-Kasten · movable · medium · front · box (0.83) · kind:Kasten, form:eckig
  - linker roter Vogel · Pieps · actor · small · front · red bird left (0.65) · kind:Tier, kind:Vogel, form:rund, mood:freundlich, pose:stehend
  - rechter roter Vogel · Piepser · actor · small · front · red bird right (0.74) · kind:Tier, kind:Vogel, form:rund, mood:freundlich, pose:stehend
  - kleines Häuschen · das Häuschen · fixed · huge · front · house (0.70) · kind:Gebäude, kind:Haus, form:eckig, form:spitz, mood:ruhig
  - Sonne · die Sonne · fixed · huge · none · sun (0.73) · kind:Himmelskörper, kind:Sonne, form:rund, mood:heiter
- `google/gemini-3.1-pro-preview@low`:
  - Hase auf Kiste · Häschen · actor · small · front · bunny (0.57) · kind:Tier, kind:Hase, form:rund, form:eckig, mood:fröhlich, mood:aufmerksam, character:niedlich, character:freundlich, pose:stehend, pose:versteckend
  - Frosch · Froschi · actor · small · front · frog (0.85) · kind:Tier, kind:Frosch, form:rund, mood:fröhlich, mood:ruhig, character:niedlich, character:brav, pose:sitzend
  - Eule im braunen Mantel · Eulchen · actor · small · front · owl (0.85) · kind:Tier, kind:Vogel, kind:Eule, form:rund, form:spitz, mood:fröhlich, mood:neugierig, character:niedlich, character:gemütlich, pose:stehend
  - linker roter Vogel · Rotkehlchen · actor · tiny · front · red bird left (0.71) · kind:Tier, kind:Vogel, form:rund, mood:fröhlich, mood:aufmerksam, character:niedlich, character:klein, pose:stehend
  - rechter roter Vogel · Piepmatz · actor · tiny · front · red bird right (0.61) · kind:Tier, kind:Vogel, form:rund, mood:fröhlich, mood:aufmerksam, character:niedlich, character:klein, pose:stehend
  - Vogelhaus · Häuschen · fixed · small · front · house (0.77) · kind:Gebäude, kind:Vogelhaus, form:eckig, form:spitz, mood:ruhig, mood:gemütlich
  - Sonne · Sonne · fixed · huge · none · sun (0.70) · kind:Natur, kind:Himmelskörper, kind:Sonne, form:rund, mood:ruhig, mood:freundlich
  - großer Zaun · Zaun · fixed · medium · front · big fence (0.96) · kind:Gebäude, kind:Einfriedung, kind:Zaun, form:länglich, form:gebogen, mood:sicher
  - kleiner Zaun · Vogelzaun · fixed · medium · front · small fence (0.85) · kind:Gebäude, kind:Einfriedung, kind:Zaun, form:länglich, form:gebogen, mood:sicher
- `meta/muse-ember-1.1:free@minimal`:
  - Sonne · die Sonne · fixed · huge · none · sun (0.78) · kind:Natur, kind:Sonne, form:rund, mood:fröhlich, mood:warm
  - weißer Hase · Hoppel · actor · small · front · bunny (0.68) · kind:Tier, kind:Hase, form:rund, mood:fröhlich, mood:ruhig, character:freundlich, pose:stehend
  - rosa Kiste · die Kiste · movable · small · front · box (0.88) · kind:Ding, kind:Kiste, form:eckig, mood:ruhig, pose:stehend
  - grüner Frosch · der grüne Frosch · actor · small · front · frog (0.71) · kind:Tier, kind:Frosch, form:rund, mood:fröhlich, mood:ruhig, character:freundlich, pose:sitzend
  - Eule im braunen Kostüm · die braune Eule · actor · medium · front · owl (0.79) · kind:Tier, kind:Eule, form:rund, mood:fröhlich, mood:ruhig, character:freundlich, pose:stehend
  - rotes Huhn links · das rote Huhn · actor · small · front · red bird left (0.70) · kind:Tier, kind:Huhn, form:rund, mood:fröhlich, character:freundlich, pose:stehend
  - kleines rosa Haus · das kleine Haus · fixed · medium · front · house (0.76) · kind:Gebäude, kind:Haus, form:eckig, mood:ruhig, mood:gemütlich
  - rotes Huhn rechts · das rote Huhn · actor · small · front · red bird right (0.60) · kind:Tier, kind:Huhn, form:rund, mood:fröhlich, character:freundlich, pose:stehend

### girl-in-her-room
Expected: actors girl; items ceiling lamp (scenery), window left (scenery), window right (scenery), wardrobe (scenery), chest of drawers (scenery), clothes rack (scenery), bed (scenery), door (scenery), bedside lamp (scenery), TV (scenery), chair (scenery), box on the floor (prop), toy (prop).

| Model | Actors @0.5 / @0.3 | Items @0.5 / @0.3 | Unmatched | Roles | Time | Cost |
|---|---|---|---|---|---|---|
| `anthropic/claude-haiku-5.5@low` | 1 / 1 of 1 | 9 / 9 of 13 | 0 of 10 | 10/10 | 12.5 s | $0.0014 |
| `google/gemini-3.8-flash@low` | 1 / 1 of 1 | 9 / 9 of 13 | 0 of 10 | 9/10 | 14.1 s | $0.0101 |
| `google/gemini-3.8-flash` | 1 / 1 of 1 | 9 / 10 of 13 | 0 of 11 | 10/11 | 20.1 s | $0.0141 |
| `google/gemini-3.1-flash-lite@low` | 1 / 1 of 1 | 3 / 3 of 13 | 0 of 4 | 4/4 | 3.4 s | $0.0025 |
| `qwen/qwen3.8-flash@low` | 0 / 0 of 1 | 0 / 0 of 13 | 0 of 0 | 0/0 | 120.0 s | $0.0000 · AiProviderUnavailable |
| `openai/gpt-6-luna@low` | 1 / 1 of 1 | 10 / 10 of 13 | 0 of 11 | 10/11 | 9.0 s | $0.0010 |
| `meta/muse-ember@minimal` | 1 / 1 of 1 | 12 / 12 of 13 | 1 of 14 | 13/13 | 6.9 s | $0.0016 |
| `google/gemma-4-31b-it` | 1 / 1 of 1 | 7 / 7 of 13 | 1 of 9 | 8/8 | 8.8 s | $0.0007 |
| `z-ai/glm-5.3-flash@low` | 1 / 1 of 1 | 9 / 10 of 13 | 1 of 12 | 9/11 | 12.3 s | $0.0007 |
| `mistralai/mistral-small-2603` | 1 / 1 of 1 | 2 / 4 of 13 | 4 of 9 | 4/5 | 8.2 s | $0.0012 |
| `deepseek/deepseek-v4-flash-vision-exp@none` | 0 / 0 of 1 | 1 / 2 of 13 | 10 of 12 | 2/2 | 21.7 s | $0.0015 |
| `qwen/qwen3-vl-235b-a22b-instruct` | 1 / 1 of 1 | 9 / 10 of 13 | 1 of 12 | 9/11 | 47.0 s | $0.0054 |
| `anthropic/claude-sonnet-5.5@low` | 1 / 1 of 1 | 8 / 9 of 13 | 0 of 10 | 9/10 | 11.7 s | $0.0285 |
| `openai/gpt-6-sol@none` | 1 / 1 of 1 | 9 / 9 of 13 | 2 of 12 | 10/10 | 10.9 s | $0.0180 |
| `google/gemini-3.1-pro-preview@low` | 1 / 1 of 1 | 8 / 10 of 13 | 0 of 11 | 11/11 | 20.5 s | $0.0370 |
| `meta/muse-ember-1.1:free@minimal` | 1 / 1 of 1 | 11 / 11 of 13 | 0 of 12 | 12/12 | 6.3 s | $0.0000 |

| Model | Title · stage set · setting | Summary | Drawing tags |
|---|---|---|---|
| `anthropic/claude-haiku-5.5@low` | Mia in ihrem Zimmer · Mias Zimmer · ein gemütliches Kinderzimmer am Abend | Ein Mädchen steht mitten in seinem Zimmer. Am Fenster hängen rote Vorhänge, und an der Wand stehen ein Bett und ein großer Schrank. | mood:ruhig, theme:Zuhause, theme:Kinder, setting:Kinderzimmer, technique:Buntstift, technique:Bleistift |
| `google/gemini-3.8-flash@low` | Im Kinderzimmer · Gemütliches Kinderzimmer · in einem hellen Kinderzimmer mit Bett, Schränken und Staffelei | Ein Mädchen steht mitten in ihrem gemütlichen Kinderzimmer, umgeben von Bett, Schrank, Stuhl und einer kleinen Staffelei. An den Wänden hängen zwei kleine Fenster mit roten Vorhängen. | style:naiv, style:buntstift, mood:friedlich, mood:neugierig, theme:zuhause, theme:alltag, setting:kinderzimmer, setting:drinnen, technique:farbstift, technique:bleistift |
| `google/gemini-3.8-flash` | Überraschung im Kinderzimmer · Im gemütlichen Kinderzimmer · in einem hellen Kinderzimmer mit Bett, Schreibtisch und Teppich | Ein Mädchen steht erstaunt in ihrem Zimmer, während ein kleines freundliches Geisterchen über den Boden schwebt. Im Raum gibt es ein Bett, Möbel, einen Fernseher und eine Deckenlampe. | style:naiv, style:buntstift, mood:geheimnisvoll, mood:neugierig, mood:fröhlich, theme:kinderzimmer, theme:überraschung, theme:geheimnis, setting:zimmer, setting:schlafzimmer, technique:farbstift, technique:bleistift |
| `google/gemini-3.1-flash-lite@low` | Das Zimmer · Im Kinderzimmer · ein Zimmer mit Möbeln und Licht | Ein gemütliches Zimmer mit einer Lampe, einem Stuhl und einem Mädchen in der Mitte. | mood:gemütlich, theme:Zuhause, setting:Zimmer, technique:Buntstift |
| `openai/gpt-6-luna@low` | Ein Mädchen im Zimmer · Das Mädchen und der kleine Geist · In einem Zimmer mit Bett, Schrank und Bildern an der Wand | Ein Mädchen steht in einem Zimmer mit Bett, Schrank, Stuhl und Bildern an der Wand. Neben ihr sind ein kleiner Geist und ein Notenständer zu sehen. | style:Kinderzeichnung, mood:ruhig, theme:Zimmer, theme:Mädchen, setting:Schlafzimmer, technique:Buntstift, technique:Bleistift |
| `meta/muse-ember@minimal` | Ein Mädchen in einem Zimmer · Das Mädchen in ihrem Zimmer · ein Zimmer mit Möbeln auf einem hellen Boden | In der Mitte steht ein Mädchen mit zwei Zöpfen in einem Zimmer. Um sie herum sind Möbel, Bilder an der Wand, eine Deckenlampe und andere Dinge im Raum gezeichnet. | style:zeichnungen, mood:ruhig, mood:neugierig, theme:Familie, theme:Alltag, setting:Zimmer, setting:zu Hause, technique:Bleistift, technique:Buntstift, technique:Filzstift |
| `google/gemma-4-31b-it` | Das Kinderzimmer · Linas Zimmer · Ein helles Kinderzimmer mit vielen Möbeln | Ein Bild von einem gemütlichen Zimmer. Ein Mädchen mit Zöpfen steht in der Mitte des Raums zwischen Möbeln wie einer Kommode und einem Bett. | style:kindlich, mood:friedlich, theme:Zuhause, theme:Alltag, setting:Kinderzimmer, technique:Buntstift |
| `z-ai/glm-5.3-flash@low` | Das Mädchen im Schlafzimmer · Morgen im Kinderzimmer · ein gemütliches Kinderzimmer mit Bett, Fernseher und zwei Fenstern | Ein Mädchen mit Zöpfen steht in ihrem Zimmer und hält einen Haartrockner. Im Zimmer gibt es ein Bett, einen Kleiderschrank, einen Fernseher, eine Kommode und zwei Fenster mit rosa Vorhängen. Eine Lampe leuchtet von der Decke. | style:kindlich, style:detailreich, mood:gemütlich, mood:morgenstimmung, theme:alltag, theme:zimmerszene, setting:kinderzimmer, technique:buntstift, technique:bleistift |
| `mistralai/mistral-small-2603` | Linas Zimmer · Linas gemütliches Zimmer · ein kleines Kinderzimmer mit Möbeln und Bildern an den Wänden | Ein Mädchen steht in einem kleinen Zimmer mit Möbeln. An den Wänden hängen Bilder. Eine Lampe hängt von der Decke. | style:einfach, style:kindlich, mood:gemütlich, theme:Zuhause, theme:Kind, theme:Zimmer, setting:Zimmer, setting:Innenraum, technique:Bleistift, technique:Buntstift |
| `deepseek/deepseek-v4-flash-vision-exp@none` | Mädchen im Zimmer · Linas Kinderzimmer · In einem Kinderzimmer mit Bett, Schreibtisch und Schrank | Ein Mädchen mit langen Haaren steht in einem Zimmer. Das Zimmer ist voller Möbel wie einem Bett, einem Schreibtisch und einem großen Schrank. Es gibt zwei Fenster an der Wand. | style:kindlich, mood:überrascht, theme:Zuhause, theme:Zimmer, setting:Kinderzimmer, technique:Buntstift |
| `qwen/qwen3-vl-235b-a22b-instruct` | Linas Zimmer mit Überraschung · Linas Überraschung im Zimmer · ein gemütliches Kinderzimmer mit Möbeln und Bildern an der Wand | Ein Mädchen namens Lina steht in ihrem Zimmer und hält einen Stift. Um sie herum sind Möbel wie Schreibtisch, Schrank und Stuhl. An der Wand hängen Bilder und eine Lampe leuchtet von oben. | style:kindlich, style:einfach, mood:freundlich, mood:überrascht, theme:Zimmer, theme:Alltag, theme:Kind, setting:Zimmer, setting:Innenraum, technique:Bleistift, technique:Buntstift |
| `anthropic/claude-sonnet-5.5@low` | Das Zimmer mit dem Mädchen · Im Kinderzimmer · ein gemütliches Zimmer mit Bett und Schrank | Ein Mädchen steht in einem Zimmer. Es gibt ein Bett, einen Schrank, Fenster, eine Lampe und einen Stuhl. Der Boden ist rosa gemalt. | mood:gemütlich, theme:Zuhause, setting:Zimmer, technique:Buntstift, technique:Bleistift |
| `openai/gpt-6-sol@none` | Das Mädchen im Zimmer · Ein Zimmer mit zwei Bildern · Ein Zimmer mit Bett, Lampen und zwei Bildern an der Wand. | Ein Mädchen steht in einem Zimmer mit einem Bett, Lampen und Möbeln. An der Wand hängen zwei Bilder. | style:einfach, mood:ruhig, theme:Zimmer, theme:Möbel, setting:Zimmer, technique:Buntstift, technique:Stift |
| `google/gemini-3.1-pro-preview@low` | Mädchen im Zimmer · Mädchenzimmer · in einem gemütlichen Kinderzimmer | Ein Mädchen steht in seinem Zimmer. Es gibt ein Bett, einen Schrank, einen Fernseher und Fenster. | style:Buntstiftzeichnung, mood:ruhig, mood:alltäglich, theme:Zimmer, theme:Mädchen, setting:drinnen, setting:Schlafzimmer, technique:Buntstift, technique:Bleistift |
| `meta/muse-ember-1.1:free@minimal` | Mädchen im Zimmer · Das Mädchen im Zimmer · ein Zimmer mit Möbeln und Bildern an der Wand | Im Zimmer steht ein Mädchen mit langen dunklen Haaren und Zöpfen in der Mitte. Um sie herum sind Möbel wie ein Bett, ein Schrank, ein Stuhl und ein Bildschirm auf einem Ständer zu sehen. An der Wand hängen zwei Bilder und oben hängt eine Lampe. | style:Strichzeichnung, mood:ruhig, mood:neugierig, theme:Mädchen, theme:Zimmer, setting:Zimmer, setting:Innenraum, technique:Bleistift, technique:Buntstift |

Figures per model: what · name · role · size · view · matched target (IoU) · tags · extras (what the parser could not map, as written)

- `anthropic/claude-haiku-5.5@low`:
  - Mädchen mit zwei Zöpfen · Mia · actor · medium · front · girl (0.83) · kind:person, kind:Kind, form:lang, mood:überrascht, character:neugierig, pose:stehend
  - Bett · das Bett · fixed · large · side 0° · bed (0.97) · kind:möbel, kind:Bett, form:eckig
  - Schrank mit Knöpfen · der große Schrank · fixed · huge · front · wardrobe (0.63) · kind:möbel, kind:Schrank, form:eckig
  - Stuhl · der Stuhl · fixed · medium · front · chair (0.90) · kind:möbel, kind:Stuhl, form:eckig
  - Bild am Fenster links · – · fixed · small · front · window left (0.86) · kind:fenster, form:eckig
  - Bild am Fenster rechts · – · fixed · small · front · window right (0.75) · kind:fenster, form:eckig
  - Lampe an der Decke · – · fixed · medium · front · ceiling lamp (0.93) · kind:lampe, form:rund
  - Nachttischlampe · – · fixed · small · front · bedside lamp (0.68) · kind:lampe, form:rund
  - Kleiner Koffer oder Kasten · – · movable · small · front · box on the floor (0.78) · kind:behälter, form:eckig
  - Fernseher auf Ständer · – · fixed · medium · front · TV (0.92) · kind:gerät, form:eckig
- `google/gemini-3.8-flash@low`:
  - Mädchen · Mädchen · actor · medium · front · girl (0.88) · kind:person, kind:kind, kind:mädchen, form:lang, mood:überrascht, mood:neugierig, character:aufgeweckt, pose:stehend
  - Staffelei mit Bild · Staffelei · fixed · medium · front · TV (0.94) · kind:möbel, form:eckig, mood:kreativ, pose:stehend
  - Bett · Bett · fixed · large · front · bed (0.91) · kind:möbel, kind:bett, form:eckig, mood:gemütlich, pose:stehend
  - Nachttisch mit Lampe · Nachttisch · fixed · small · front · bedside lamp (0.57) · kind:möbel, kind:lampe, form:eckig, mood:hell, pose:stehend
  - Stuhl · Stuhl · movable · medium · side 0° · chair (0.92) · kind:möbel, kind:stuhl, form:eckig, mood:ruhig, pose:stehend
  - Schrank und Schreibtisch · Schrank · fixed · large · front · wardrobe (0.69) · kind:möbel, kind:schrank, form:eckig, mood:ordentlich, pose:stehend
  - Deckenlampe · Lampe · fixed · small · front · ceiling lamp (0.96) · kind:möbel, kind:lampe, form:halbrund, mood:hell, pose:hängend
  - Fenster links · linkes Fenster · fixed · medium · front · window left (0.82) · kind:fenster, form:eckig, mood:gemütlich, pose:hängend
  - Fenster rechts · rechtes Fenster · fixed · medium · front · window right (0.81) · kind:fenster, form:eckig, mood:gemütlich, pose:hängend
  - Kiste · Kiste · movable · small · front · box on the floor (0.88) · kind:kiste, form:eckig, mood:geheimnisvoll, pose:stehend
- `google/gemini-3.8-flash`:
  - Mädchen · Mädchen · actor · medium · front · girl (0.88) · kind:person, kind:kind, kind:mädchen, form:lang, mood:überrascht, mood:aufgeregt, character:neugierig, character:mutig, pose:stehend
  - kleiner Geist · Geistchen · actor · tiny · side 180° · toy (0.44) · kind:wesen, kind:geist, form:rund, form:geschwungen, mood:fröhlich, mood:frech, character:lustig, character:verspielt, pose:fliegend, pose:schwebend
  - Fernseher auf Standfuß · Fernseher · movable · medium · front · TV (1.00) · kind:gerät, kind:fernseher, form:eckig, mood:neutral, pose:stehend
  - Bett mit Garderobe · Bett · fixed · large · front · clothes rack (0.52) · kind:möbel, kind:bett, form:eckig, mood:gemütlich, pose:stehend
  - Nachttisch mit Lampe · Nachttischlampe · fixed · small · front · bedside lamp (0.64) · kind:möbel, kind:lampe, kind:tisch, form:eckig, mood:hell, pose:stehend
  - Deckenlampe · Deckenlampe · fixed · small · front · ceiling lamp (0.93) · kind:möbel, kind:lampe, form:rund, mood:hell, pose:hängend
  - großer Schrank · Kleiderschrank · fixed · large · front · wardrobe (0.90) · kind:möbel, kind:schrank, form:eckig, mood:neutral, pose:stehend
  - Schreibtisch mit Stuhl · Schreibtisch · fixed · large · front · chest of drawers (0.67) · kind:möbel, kind:tisch, kind:stuhl, form:eckig, mood:ordentlich, pose:stehend
  - Kiste auf dem Boden · Kiste · movable · small · front · box on the floor (0.94) · kind:behälter, kind:kiste, form:eckig, mood:neutral, pose:stehend
  - Bild mit Vorhängen links · Fensterbild links · fixed · small · front · window left (0.86) · kind:bild, kind:fenster, form:eckig, mood:gemütlich, pose:hängend
  - Bild mit Vorhängen rechts · Fensterbild rechts · fixed · small · front · window right (0.94) · kind:bild, kind:fenster, form:eckig, mood:gemütlich, pose:hängend
- `google/gemini-3.1-flash-lite@low`:
  - Mädchen · Das Mädchen · actor · medium · front · girl (0.80) · kind:Person, kind:Mädchen, form:aufrecht, mood:überrascht, character:freundlich, pose:stehend
  - Stuhl · Der Stuhl · fixed · medium · side 0° · chair (0.83) · kind:Möbel, kind:Stuhl, form:eckig, pose:stehend
  - Lampe · Die Lampe · fixed · small · front · ceiling lamp (0.88) · kind:Gegenstand, kind:Lampe, form:rund, mood:gemütlich, pose:hängend
  - Kleine Lampe · Tischlampe · fixed · tiny · front · bedside lamp (0.52) · kind:Gegenstand, kind:Lampe, form:rund, mood:gemütlich, pose:stehend
- `openai/gpt-6-luna@low`:
  - Mädchen mit langen Haaren · Das Mädchen · actor · medium · front · girl (0.88) · kind:Person, kind:Mädchen, form:schmal, mood:ruhig, pose:stehend
  - kleiner Geist · Der kleine Geist · actor · small · front · toy (0.58) · kind:Fabelwesen, kind:Geist, form:rund, form:wellig, pose:schwebend
  - Deckenlampe · Die Lampe · fixed · medium · front · ceiling lamp (0.92) · kind:Lampe, form:gebogen
  - Bild mit Vorhängen · Das linke Bild · fixed · small · front · window left (0.86) · kind:Bild, kind:Wandbild, form:rechteckig
  - Bild mit Vorhängen · Das rechte Bild · fixed · small · front · window right (0.75) · kind:Bild, kind:Wandbild, form:rechteckig
  - Bett mit Kissen · Das Bett · fixed · large · side 0° · bed (0.51) · kind:Möbel, kind:Bett, form:rechteckig
  - kleiner Tisch mit Lampe · Der kleine Tisch · fixed · small · side 0° · bedside lamp (0.52) · kind:Möbel, kind:Tisch, form:eckig
  - Notenständer · Der Notenständer · movable · medium · front · TV (1.00) · kind:Möbel, kind:Ständer, form:rechteckig, form:lang
  - Stuhl · Der Stuhl · fixed · medium · side 0° · chair (0.76) · kind:Möbel, kind:Stuhl, form:eckig
  - Schrank · Der Schrank · fixed · large · front · wardrobe (0.69) · kind:Möbel, kind:Schrank, form:rechteckig
  - kleine dunkle Schachtel · Die Schachtel · movable · small · front · box on the floor (0.83) · kind:Gegenstand, kind:Schachtel, form:rechteckig
- `meta/muse-ember@minimal`:
  - Mädchen mit zwei Zöpfen · das Mädchen · actor · medium · front · girl (0.86) · kind:Person, kind:Mädchen, form:lang, mood:überrascht, character:neugierig, pose:stehend
  - Deckenlampe · die Deckenlampe · fixed · small · none · ceiling lamp (0.80) · kind:Gegenstand, kind:Lampe, form:rund, mood:ruhig
  - Bild an der Wand links · das erste Bild · fixed · small · front · window left (0.87) · kind:Gegenstand, kind:Bild, form:eckig, mood:ruhig
  - Bild an der Wand rechts · das zweite Bild · fixed · small · front · window right (0.94) · kind:Gegenstand, kind:Bild, form:eckig, mood:ruhig
  - Schrank mit Schubladen · der große Schrank · fixed · large · front · wardrobe (0.71) · kind:Möbel, kind:Schrank, form:eckig, mood:ruhig
  - Stuhl · der Stuhl · fixed · medium · side 0° · chair (0.84) · kind:Möbel, kind:Stuhl, form:eckig, mood:ruhig
  - Fernseher auf Ständer · der Fernseher · fixed · medium · front · TV (0.94) · kind:Gegenstand, kind:Fernseher, form:eckig, mood:ruhig
  - Tisch mit rosa Platte · der Tisch · fixed · medium · front · bed (0.88) · kind:Möbel, kind:Tisch, form:eckig, mood:ruhig
  - Garderobe mit Kleidern · die Garderobe · fixed · medium · front · clothes rack (0.72) · kind:Möbel, kind:Garderobe, form:eckig, mood:ruhig
  - Tür · die Tür · fixed · large · front · door (0.56) · kind:Gebäude, kind:Tür, form:eckig, mood:ruhig
  - kleine Lampe auf Tisch · die kleine Lampe · fixed · small · front · bedside lamp (0.61) · kind:Gegenstand, kind:Lampe, form:rund, mood:ruhig
  - kleines weißes Tier · das kleine Tier · actor · tiny · front · toy (0.50) · kind:Tier, form:rund, mood:ruhig, character:ruhig, pose:sitzend
  - schwarze Kiste auf dem Boden · die kleine Kiste · movable · small · front · box on the floor (0.73) · kind:Gegenstand, kind:Kiste, form:eckig, mood:ruhig
  - Flasche in der Hand · die Flasche · movable · tiny · none · no match · kind:Gegenstand, kind:Flasche, form:lang, mood:ruhig
- `google/gemma-4-31b-it`:
  - Mädchen mit Zöpfen · Lina · actor · medium · front · girl (0.83) · kind:Person, kind:Mädchen, form:lang, mood:ruhig, character:neugierig, pose:stehend
  - Kommode · die Kommode · fixed · large · front · wardrobe (0.88) · kind:Möbel, kind:Kommode, form:angular, mood:neutral
  - Tisch mit Monitor · der Computer · fixed · medium · front · TV (0.69) · kind:Möbel, kind:Technik, form:angular, mood:neutral
  - Lampe an der Decke · die Deckenlampe · fixed · small · front · ceiling lamp (0.85) · kind:Gegenstand, kind:Lampe, form:rund, mood:hell
  - Bett · das Bett · fixed · large · side 0° · bed (0.62) · kind:Möbel, kind:Bett, form:angular, mood:gemütlich
  - Bild an der Wand · das erste Bild · fixed · small · front · window left (0.78) · kind:Gegenstand, kind:Bild, form:angular, mood:neutral
  - Bild an der Wand · das zweite Bild · fixed · small · front · window right (0.75) · kind:Gegenstand, kind:Bild, form:angular, mood:neutral
  - kleine Lampe · die kleine Lampe · movable · tiny · front · no match · kind:Gegenstand, kind:Lampe, form:rund, mood:hell
  - Sessel oder Stuhl · der Stuhl · fixed · medium · side 0° · chair (0.53) · kind:Möbel, kind:Stuhl, form:angular, mood:neutral
- `z-ai/glm-5.3-flash@low`:
  - Mädchen mit Jacke und Haartrockner · Lena · actor · medium · front · girl (0.78) · kind:person, kind:mädchen, form:lang, mood:überrascht, character:frech, pose:stehend
  - Bett mit Kissen · das Bett · fixed · large · side 0° · bed (0.52) · kind:möbel, kind:bett, form:lang, mood:gemütlich
  - Kleiderschrank mit Kleidern · der Kleiderschrank · fixed · large · front · clothes rack (0.80) · kind:möbel, kind:schrank, form:eckig
  - Fernseher auf Ständer · der Fernseher · movable · large · front · TV (0.87) · kind:gerät, kind:fernseher, form:eckig
  - Deckenlampe an der Decke · die Lampe · fixed · medium · front · ceiling lamp (0.85) · kind:lampe, form:rund, mood:gemütlich
  - Fenster mit Vorhängen links · das Fenster · fixed · large · front · window left (0.95) · kind:fenster, form:eckig
  - Fenster mit Vorhängen rechts · das andere Fenster · fixed · large · front · window right (0.94) · kind:fenster, form:eckig
  - Kommode mit Knöpfen · die Kommode · fixed · large · front · wardrobe (0.70) · kind:möbel, kind:schrank, form:eckig
  - Stuhl · der Stuhl · movable · medium · side 180° · chair (0.59) · kind:möbel, kind:stuhl, form:eckig
  - Nachttisch mit Lämpchen · der Nachttisch · fixed · small · front · bedside lamp (0.65) · kind:möbel, kind:tisch, form:eckig, mood:gemütlich
  - Kasten auf dem Boden · der Kasten · movable · small · front · box on the floor (0.39) · kind:kiste, form:eckig
  - Teppich · der Teppich · fixed · large · top 0° · no match · kind:teppich, form:lang, mood:gemütlich
- `mistralai/mistral-small-2603`:
  - Mädchen mit Zöpfen · Lina · actor · medium · side 180° · girl (0.59) · kind:person, kind:Mädchen, form:lang, form:rechteckig, mood:neutral, character:neugierig, pose:stehend
  - Hocker · Hocker · movable · small · side 180° · no match · kind:Möbel, kind:Hocker, form:rechteckig, mood:neutral, pose:stehend
  - Stuhl · Stuhl · movable · small · side 180° · bed (0.34) · kind:Möbel, kind:Stuhl, form:rechteckig, mood:neutral, pose:stehend
  - Tisch · Tisch · fixed · small · side 180° · TV (0.47) · kind:Möbel, kind:Tisch, form:rechteckig, mood:neutral, pose:stehend
  - Buch · Buch · movable · tiny · top 0° · no match · kind:Gegenstand, kind:Buch, form:rechteckig, mood:neutral, pose:liegend
  - Lampe · Lampe · fixed · small · none · window right (0.52) · kind:Gegenstand, kind:Lampe, form:rund, mood:neutral, pose:hängend
  - Schrank · Schrank · fixed · large · side 180° · no match · kind:Möbel, kind:Schrank, form:rechteckig, mood:neutral, pose:stehend
  - Bilderrahmen · Bild · fixed · small · front · window left (0.78) · kind:Gegenstand, kind:Bilderrahmen, form:rechteckig, mood:neutral, pose:hängend
  - Bilderrahmen · Bild · fixed · small · front · no match · kind:Gegenstand, kind:Bilderrahmen, form:rechteckig, mood:neutral, pose:hängend
- `deepseek/deepseek-v4-flash-vision-exp@none`:
  - Mädchen · Lina · actor · medium · front · no match · kind:person, kind:Mädchen, form:schlank, mood:überrascht, mood:erstaunt, character:neugierig, pose:stehend
  - Tisch mit Lampe · Schreibtisch · fixed · medium · front · no match · kind:Möbel, kind:Tisch, form:eckig, mood:neutral, pose:stehend
  - Monitor · Bildschirm · movable · medium · front · no match · kind:Möbel, kind:Gerät, form:eckig, mood:neutral, pose:stehend
  - Schrank · Kleiderschrank · fixed · large · front · chest of drawers (0.32) · kind:Möbel, kind:Schrank, form:eckig, mood:neutral, pose:stehend
  - Bett · Bett · fixed · medium · front · no match · kind:Möbel, kind:Bett, form:eckig, mood:ruhig, pose:liegend
  - Kleiderständer · Kleiderständer · fixed · medium · side 0° · clothes rack (0.65) · kind:Möbel, kind:Ständer, form:eckig, mood:neutral, pose:stehend
  - Lampe oben · Deckenlampe · fixed · small · front · no match · kind:Gegenstand, kind:Lampe, form:rund, mood:hell, pose:hängend
  - Fenster links · Fenster · fixed · medium · front · no match · kind:Gebäude, kind:Fenster, form:eckig, mood:neutral, pose:stehend
  - Fenster rechts · Fenster · fixed · medium · front · no match · kind:Gebäude, kind:Fenster, form:eckig, mood:neutral, pose:stehend
  - Kleiner Tisch rechts · Nachttisch · fixed · small · front · no match · kind:Möbel, kind:Tisch, form:eckig, mood:neutral, pose:stehend
  - Hocker · Hocker · fixed · small · front · no match · kind:Möbel, kind:Hocker, form:eckig, mood:neutral, pose:stehend
  - Box · Kiste · movable · small · front · no match · kind:Gegenstand, kind:Kiste, form:eckig, mood:neutral, pose:stehend
- `qwen/qwen3-vl-235b-a22b-instruct`:
  - Mädchen mit Zöpfen und rosa Shirt · Lina · actor · medium · front · girl (0.85) · kind:person, kind:Mädchen, form:aufrecht, form:rundlich, mood:überrascht, mood:freundlich, character:neugierig, character:lebhaft, pose:stehend
  - Schreibtisch mit Stuhl · Schreibtisch von Lina · fixed · medium · front · bed (0.58) · kind:Möbel, kind:Schreibtisch, form:rechteckig, form:rund, mood:ordentlich, mood:gemütlich
  - Stehlampe mit gelbem Licht · Lampi · fixed · small · side 180° · bedside lamp (0.56) · kind:Lampe, kind:Beleuchtung, form:lang, form:dünn, mood:warm, mood:hell
  - Bilderrahmen mit Vorhängen · Bild mit Herz · fixed · small · front · window left (0.86) · kind:Bild, kind:Wanddekoration, form:rechteckig, form:verziert, mood:liebevoll, mood:süß
  - Bilderrahmen mit Wolke · Wolkenbild · fixed · small · front · window right (0.72) · kind:Bild, kind:Wanddekoration, form:rechteckig, form:verziert, mood:träumerisch, mood:leicht
  - Hängelampe mit Glühbirne · Deckenlampe · fixed · small · front · ceiling lamp (0.75) · kind:Lampe, kind:Beleuchtung, form:halbrund, form:hängend, mood:hell, mood:praktisch
  - Kleiderschrank mit Knöpfen · Schrank mit Knöpfen · fixed · large · front · wardrobe (0.83) · kind:Möbel, kind:Schrank, form:rechteckig, form:kantig, mood:ordentlich, mood:stabil
  - Stuhl neben dem Mädchen · Stuhl · movable · small · side 0° · chair (0.73) · kind:Möbel, kind:Stuhl, form:rechteckig, form:einfach, mood:nützlich, mood:ruhig
  - Kleiderständer mit Jacken · Kleiderständer · fixed · small · front · clothes rack (0.45) · kind:Möbel, kind:Kleiderständer, form:lang, form:dünn, mood:ordentlich, mood:bereit
  - Buch oder Kasten am Boden · Buch · movable · tiny · front · box on the floor (0.78) · kind:Buch, kind:Gegenstand, form:rechteckig, form:flach, mood:geheimnisvoll, mood:klein
  - Computer oder Bildschirm auf Ständer · Bildschirm · movable · small · front · TV (0.94) · kind:Elektronik, kind:Bildschirm, form:rechteckig, form:flach, mood:modern, mood:nützlich
  - Kleiner Gegenstand in der Hand · Stift · movable · tiny · – · no match · kind:Spielzeug, kind:Stift, form:lang, form:dünn, mood:bunt, mood:klein
- `anthropic/claude-sonnet-5.5@low`:
  - Mädchen mit Zöpfen · – · actor · medium · front · girl (0.80) · kind:Person, kind:Mädchen, form:lang, mood:überrascht, character:neugierig, pose:stehend
  - große Schrankwand · der Schrank · fixed · large · front · wardrobe (0.70) · kind:Möbel, kind:Schrank, form:eckig, mood:ruhig
  - Hängelampe · – · fixed · small · front · ceiling lamp (0.93) · kind:Lampe, form:halbrund, mood:gemütlich, pose:hängend
  - Fenster mit Vorhängen · – · fixed · medium · front · window left (0.86) · kind:Fenster, form:viereckig, mood:freundlich
  - zweites Fenster · – · fixed · medium · front · window right (0.75) · kind:Fenster, form:viereckig, mood:freundlich
  - Bett · – · fixed · large · side 0° · bed (0.89) · kind:Möbel, kind:Bett, form:lang, mood:gemütlich
  - Bildschirm auf Ständer · – · fixed · medium · front · TV (0.83) · kind:Fernseher, form:viereckig, mood:ruhig
  - schwarzer Stuhl · – · movable · medium · side 0° · chair (0.83) · kind:Möbel, kind:Stuhl, form:eckig
  - Nachttischlampe · – · fixed · small · front · bedside lamp (0.50) · kind:Lampe, form:klein, mood:gemütlich
  - schwarze Kiste · – · movable · small · front · box on the floor (0.94) · kind:Kiste, form:eckig
- `openai/gpt-6-sol@none`:
  - Mädchen · das Mädchen · actor · medium · front · girl (0.84) · kind:Person, kind:Mädchen, form:lang, pose:stehend
  - Bett · das Bett · fixed · large · – · bed (0.78) · kind:Möbel, kind:Bett, form:eckig
  - Schrank · der hohe Schrank · fixed · large · front · wardrobe (0.86) · kind:Möbel, kind:Schrank, form:eckig
  - Tisch · der Tisch · fixed · medium · front · chest of drawers (0.76) · kind:Möbel, kind:Tisch, form:eckig
  - Stehlampe · die Stehlampe · fixed · medium · front · TV (0.93) · kind:Möbel, kind:Lampe, form:eckig, form:lang
  - Hängelampe · die Hängelampe · fixed · medium · front · ceiling lamp (0.91) · kind:Lampe, form:rund
  - linkes Bild · das linke Bild · fixed · small · front · window left (0.75) · kind:Bild, form:eckig
  - rechtes Bild · das rechte Bild · fixed · small · front · window right (0.71) · kind:Bild, form:eckig
  - Stuhl · der Stuhl · fixed · medium · side 0° · chair (0.84) · kind:Möbel, kind:Stuhl, form:eckig
  - kleiner Kasten · der kleine Kasten · movable · small · front · box on the floor (0.81) · kind:Gegenstand, kind:Kasten, form:eckig
  - kleiner Gegenstand · der kleine Gegenstand · movable · small · – · no match · kind:Gegenstand, form:lang
  - kleine Tischlampe · die kleine Lampe · fixed · small · front · no match · kind:Lampe, form:rund
- `google/gemini-3.1-pro-preview@low`:
  - Mädchen · Mädchen · actor · medium · front · girl (0.76) · kind:person, kind:Mädchen, form:länglich, mood:fröhlich, character:freundlich, pose:stehend
  - Schrank · Schrank · fixed · large · front · wardrobe (0.89) · kind:Möbel, kind:Schrank, form:eckig
  - Bett · Bett · fixed · large · side 180° · bed (0.69) · kind:Möbel, kind:Bett, form:eckig
  - Fernseher · Fernseher · fixed · medium · front · TV (0.70) · kind:Möbel, kind:Fernseher, form:eckig
  - Stuhl · Stuhl · fixed · medium · side 180° · chair (0.54) · kind:Möbel, kind:Stuhl, form:eckig
  - Lampe · Lampe · fixed · medium · front · ceiling lamp (0.74) · kind:Möbel, kind:Lampe, form:rund
  - Fenster links · Fenster · fixed · medium · front · window left (0.69) · kind:Gebäudeteil, kind:Fenster, form:eckig
  - Fenster rechts · Fenster · fixed · medium · front · window right (0.64) · kind:Gebäudeteil, kind:Fenster, form:eckig
  - Kleiderständer · Kleiderständer · fixed · medium · front · clothes rack (0.45) · kind:Möbel, kind:Kleiderständer, form:eckig
  - Nachttisch mit Lampe · Nachttisch · fixed · small · front · bedside lamp (0.61) · kind:Möbel, kind:Tisch, form:eckig
  - Tasche · Tasche · movable · small · front · box on the floor (0.41) · kind:Tasche, kind:Kiste, form:eckig
- `meta/muse-ember-1.1:free@minimal`:
  - Mädchen mit Zöpfen · das Mädchen · actor · medium · front · girl (0.86) · kind:Person, kind:Mädchen, form:lang, mood:neugierig, character:neugierig, pose:stehend
  - Deckenlampe · die Deckenlampe · fixed · medium · front · ceiling lamp (0.93) · kind:Ding, kind:Lampe, form:rund, mood:ruhig
  - Bild mit Vorhängen links · das linke Bild · fixed · small · front · window left (0.86) · kind:Ding, kind:Bild, form:quadratisch, mood:ruhig
  - Bild mit Vorhängen rechts · das rechte Bild · fixed · small · front · window right (0.68) · kind:Ding, kind:Bild, form:quadratisch, mood:ruhig
  - großer Schrank mit Knöpfen · der große Schrank · fixed · large · front · wardrobe (0.69) · kind:Möbel, kind:Schrank, form:rechteckig, mood:ruhig
  - Bildschirm auf Ständer · der Bildschirm · fixed · medium · front · TV (0.85) · kind:Ding, kind:Bildschirm, form:rechteckig, mood:ruhig
  - Bett mit rosa Decke · das Bett · fixed · large · front · bed (0.85) · kind:Möbel, kind:Bett, form:rechteckig, mood:ruhig, pose:liegend
  - Gestell mit Kleidern · die Kleiderstange · fixed · large · front · clothes rack (0.90) · kind:Möbel, kind:Kleiderstange, form:rechteckig, mood:ruhig
  - schwarzer Stuhl · der schwarze Stuhl · fixed · medium · side 180° · chair (0.81) · kind:Möbel, kind:Stuhl, form:angular, mood:ruhig
  - kleine Kiste auf dem Boden · die kleine Kiste · movable · small · front · box on the floor (0.83) · kind:Ding, kind:Kiste, form:rechteckig, mood:ruhig
  - kleine Lampe auf Tisch · die kleine Lampe · fixed · small · front · bedside lamp (0.61) · kind:Ding, kind:Lampe, form:rechteckig, mood:ruhig
  - Tür am Rand · die Tür · fixed · large · front · door (0.66) · kind:Ding, kind:Tür, form:rechteckig, mood:ruhig

