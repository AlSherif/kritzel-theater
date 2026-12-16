---
type: Evaluation
title: "AI scan: vision models on the six real photos"
description: The AI scan request (one straightened drawing in; per figure a rough box, name, default role, orientation, size class, description and tags) and the parts request (one cut-out figure in; its movable parts with attach points and links) run on the six real photos for several paid and free vision models through OpenRouter with data_collection deny; boxes measured against expected.json, roles, names and tags side by side, parts drawn as local overlays; cost and time per model.
tags: [evaluation, drawings, ai, openrouter, vision, ai-scan, m3]
generated: { by: test/eval/ai_scan_eval_test.dart, at: 2026-12-16T00:03:11Z }
---

# AI scan: vision models on the six real photos
Status: measured 2026-12-16 with plan [ai-scan-contract](../plans/m3-ai-scan-2-ai-scan-contract.md) (T4 harness, run with a credit-limited key of the owner); findings and recommendation: T5.

## Findings
Written 2026-12-16 from the run below (the final request after live tuning; see the plan's execution notes for
the tuning steps). Judgements of names, tags and parts are marked *(judgement)*.

**Recommendation for the `vision` default: `anthropic/claude-haiku-5.5`; runner-up `google/gemini-3.8-flash`.**

| Rank | Model | Actors @0.5 | Items @0.5 | Roles | Valid scans / parts | Time per scan | Cost per photo (scan) |
|---|---|---|---|---|---|---|---|
| 1 | `anthropic/claude-haiku-5.5` | 18/18 | 22/36 | 39/40 | 6/6 · 18/18 | 11.5 s | $0.0016 |
| 2 | `google/gemini-3.8-flash` | 18/18 | 22/36 | 38/40 | 6/6 · 18/18 | 17.2 s | $0.0119 |
| 3 | `google/gemini-3.1-flash-lite` (today's default) | 17/18 | 7/36 | 24/24 | 6/6 · 18/18 | 3.8 s | $0.0024 |
| – | `meta/muse-ember-1.1:free` | 18/18 | 24/36 | 45/45 | 6/6 · 17/18 | 32.3 s | free |
| – | `qwen/qwen3.8-flash` | 12/18 | 9/36 | 25/25 | 4/6 · 16/18 | 74.1 s | $0.0027 |

- **Claude Haiku 5.5** finds every actor (mean IoU 0.81) and most items, is the cheapest paid model (about
  0.16 cents per drawing, 0.07 cents per figure's parts), answers in about 11 s and kept every text in the asked
  language. Weak spots *(judgement)*: it read the owl drawing's red hearts as leaves (so did Muse Ember) and left 6 of 42
  names empty (leaves, hearts, the cat's ground, a window; allowed for things).
- **Gemini 3.8 Flash** matches its recall with the best boxes (mean IoU 0.84) and the richest parts, but costs about
  7× as much and takes 17 s; on 2 of 6 photos it wrote the tags in English although German was asked (12 of 40
  figures). Runner-up if Haiku's quality or availability drops.
- **Gemini 3.1 Flash Lite** (the default so far) is the fastest (under 4 s) but finds the fewest things (28 figures,
  items 7/36: it skips hearts, leaves and most furniture) and writes boxes in a mix of 0..1 and 0..1000; only the
  per-value reading added during tuning makes them usable (17/18), and on the owl photo its boxes are unusable
  anyway. Not recommended as the default.
- **Free models:** only Muse Ember 1.1 qualifies under `data_collection: deny` (Gemma 4 has no endpoint with
  structured outputs, Nemotron none that keeps the data). Its results are good (18/18, the most items), but it reasons
  for about 5,500 tokens per scan (32 s) and twice hit the 12,000-token cap; a fine free fallback, not a default.
- **Qwen 3.8 Flash** is not usable as it stands: two of six scans failed (a 120 s timeout, a length finish), 2 of 18
  parts requests too, and in the tuning runs Alibaba's own content filter refused three answers ("Output data may
  contain inappropriate content") on children's drawings.
- **Names** *(judgement)*: all models give child-friendly names in German ("Eulchen", "Mieze", "Prinzessin Zopf");
  Haiku tends to plain first names ("Lina", "Tim", "Mia"), Gemini 3.8 Flash to descriptive ones ("Mädchen im lila
  Kleid"). Every model takes the cat for a "kleiner Tiger" or a cat (both fit the README's prose); the "princess
  with glasses" is read as a prince or king by most, which the drawing allows.
- **Roles:** agreement is high everywhere (≥ 95 %); actors are always actors; the misses are items the README calls
  judgement calls only partly (a leaf as `fixed`, a picture frame as `movable`).
- **Stop condition** of the plan (no model reaching an actor recall of 0.5 at IoU ≥ 0.3): not hit.

**Tag categories (the spike, Decision 3):** fixed from 176 figure and 30 drawing answers of the tuning run, then
confirmed by this run. Figure: `kind`, `form`, `mood`, `character`, `pose`; drawing: `theme`, `setting`, `style`,
`mood`, `technique`. The figure category `style` was dropped (every model answered the drawing's technique or
"child-like" for every figure); `form` is asked as the outline shape only, `pose` as what the body does (not the
view), `kind` from general to specific (all models already did: "Tier, Katze"). No word lists: the words are in the
app's language, `technique` converged on three words without one (Buntstift, Bleistift, Filzstift), and an enum
would force a wrong word for an unlisted technique. With the sharper hints `form` no longer collects poses and
drawing styles (before: "stehend", "gezeichnet", "Strichfigur"); the drawing's `style` still says little
*(judgement)* ("bunt", "einfach", "kindlich" next to useful ones like "Comic", "skizzenhaft").

**Parts (for plan 7):** every model with valid scans got the parts request on the 18 expected actors (cut from the
photo with their expected box; the app would send the cut-out on white). The three paid models gave valid answers for
all 18, with a box for every part, no attach point outside its part and no broken link; Haiku 4.1 parts per figure
(7.6 s, 0.07 cents each), Gemini 3.8 Flash 5.4 (12.6 s, 0.8 cents), Flash Lite 3.5 (1.9 s). On the overlays
*(judgement)*: large, clear figures get usable parts (the owl's wings and feet, the cat's legs, ears and tail, every
crown worn on the head, the princess's bag held in her hand); limbs inside clothing get rough boxes (an arm box over
the torso, leg boxes shifted onto the dress), so a part box is a starting area for a cut, not a cut; tiny figures
(the two red birds, about 100 px) get invented parts (a crown and arms from Flash Lite, glasses and a bow from Gemini
3.8 Flash; Haiku answered none, which is right). **Recommendation: go for plan 7** with these conditions: parts are
suggestions the family confirms or redraws, figures below about 200 px on their long side get no parts request, and
plan 7 measures the cut quality on the overlays again with the cut-out on white.

Overlays to look at (local, not committed), all under
`/Users/patric.sherif/private/development/kritzel-theater-next/build/eval/`:
- typical, good: `ai-scan-parts/anthropic-claude-haiku-5.5/painted-owl-on-branch-0.png`,
  `ai-scan-parts/anthropic-claude-haiku-5.5/cat-by-tree-sideways-0.png`,
  `ai-scan-parts/google-gemini-3.8-flash/pencil-princesses-sideways-3.png`;
- typical, rough: `ai-scan-parts/anthropic-claude-haiku-5.5/family-on-meadow-sideways-0.png`,
  `ai-scan-parts/anthropic-claude-haiku-5.5/pencil-princesses-sideways-3.png`;
- bad: `ai-scan-parts/google-gemini-3.1-flash-lite/animals-in-enclosures-3.png`,
  `ai-scan-parts/google-gemini-3.8-flash/animals-in-enclosures-4.png`, and the scan boxes of
  `ai-scan-boxes/google-gemini-3.1-flash-lite/painted-owl-on-branch.png`.

**Cost:** this run $0.34 (scan and parts, all models); all live tuning and runs together about $0.84 of the approved
$2 (key usage before 0.009, after 0.852).

## Method
- **Request:** `scanRequest` (scan format 1) through the app's own gateway (`PolicyGateway`: kid-safe preamble, limits, output check) and client (`OpenRouterClient`: `provider.data_collection: "deny"`, `require_parameters: true`); text in `de`; the straightened sheet as the app stores it, scaled to a long side of 1280 px, JPEG q85; each model × photo once; up to 4 models side by side.
- **Boxes:** greedy one-to-one matching on box IoU against the actors and the items of `test/fixtures/drawings/real/expected.json` (all targets together, best pairs first), at IoU ≥ 0.5 and ≥ 0.3. Recall counts every photo run, an invalid answer as nothing found. "Unmatched" are answer figures without a target at ≥ 0.3 (unlisted things, bad boxes, or no usable box: the parser keeps those figures without a box, owner 2026-12-15). Mean IoU over the matches at ≥ 0.3.
- **Roles:** on the matches at ≥ 0.3: expected actor → `actor`, item `prop` → `movable`, `scenery` → `fixed`; the README's judgement calls (the toy, the box, hearts, leaf, spider, the princesses' props) count either way.
- **Parts:** every model with valid scan answers on at least 4 of the 6 photos gets the parts request (format 1) once per expected actor, with the actor's expected box cut from the straightened sheet (long side ≤ 768 px) and its expected name as `what`. **Difference to the app:** the app sends the cut-out figure on white, so neighbouring strokes inside the box don't show there. No ground truth: judged on the overlays.
- **Cost:** OpenRouter's reported cost per request (else tokens × the listed price); a budget guard stops new requests once $2.0000 is spent. Spent in this run: **$0.3388**.
- **Raw answers:** `docs/evaluations/ai-scan/<model>/<photo>.json` and `<photo>-parts.json` (answer as returned, parsed result, tokens, finish reason, time, cost). **Overlays** (local only, not committed): `build/eval/ai-scan-boxes/<model>/<photo>.png` (answer boxes red, expected actors green, items blue) and `build/eval/ai-scan-parts/<model>/<photo>-<n>.png`.

## Free models: data policy
| Model | Qualifies | Detail |
|---|---|---|
| `google/gemma-4-31b-it:free` | **no** | refused: No endpoints found that can handle the requested parameters. To learn more about provider routing, visit: https://openrouter.ai/docs/guides/routing/provider-selection |
| `google/gemma-4-26b-a4b-it:free` | **no** | refused: No endpoints found that can handle the requested parameters. To learn more about provider routing, visit: https://openrouter.ai/docs/guides/routing/provider-selection |
| `nvidia/nemotron-3.5-super-vl:free` | **no** | refused: No endpoints found matching your data policy (Free model training). Configure: https://openrouter.ai/settings/privacy |
| `meta/muse-ember-1.1:free` | yes | answered with data_collection: deny |

## Summary: the scan
| Model | Price in/out per M tokens | Valid | Actors @0.5 | Actors @0.3 | Items @0.5 | Items @0.3 | Mean IoU | Unmatched | Roles | Time mean / max | Cost (per photo) | Failures |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| `google/gemini-3.1-flash-lite` | $0.250 / $1.500 | 6/6 | 17/18 (94 %) | 17/18 (94 %) | 7/36 | 7/36 | 0.78 | 4/28 | 24/24 | 3.8 s / 4.9 s | $0.0146 ($0.0024) | none |
| `google/gemini-3.8-flash` | $0.825 / $4.125 | 6/6 | 18/18 (100 %) | 18/18 (100 %) | 22/36 | 22/36 | 0.84 | 0/40 | 38/40 | 17.2 s / 25.3 s | $0.0716 ($0.0119) | none |
| `qwen/qwen3.8-flash` | $0.150 / $0.470 | 4/6 | 12/18 (67 %) | 12/18 (67 %) | 9/36 | 13/36 | 0.78 | 0/25 | 25/25 | 74.1 s / 120.0 s | $0.0161 ($0.0027) | InvalidOutput 1, ProviderUnavailable 1 |
| `anthropic/claude-haiku-5.5` | $0.100 / $0.500 | 6/6 | 18/18 (100 %) | 18/18 (100 %) | 22/36 | 22/36 | 0.81 | 2/42 | 39/40 | 11.5 s / 13.4 s | $0.0098 ($0.0016) | none |
| `meta/muse-ember-1.1:free` | $0.000 / $0.000 | 6/6 | 18/18 (100 %) | 18/18 (100 %) | 24/36 | 27/36 | 0.79 | 1/46 | 45/45 | 32.3 s / 39.3 s | $0.0000 ($0.0000) | none |

Finish reasons and tokens (mean input / output, of which reasoning):

- `google/gemini-3.1-flash-lite`: stop 6; tokens 3336 / 1071 (0)
- `google/gemini-3.8-flash`: stop 6; tokens 3336 / 2517 (1051)
- `qwen/qwen3.8-flash`: stop 4, length 1; tokens 3173 / 6268 (4855)
- `anthropic/claude-haiku-5.5`: stop 6; tokens 4655 / 2346 (758)
- `meta/muse-ember-1.1:free`: stop 6; tokens 3271 / 6692 (5451)

## Summary: the parts
| Model | Valid | Parts per figure | Without box | Attach points outside | Broken links | Time mean | Cost | Failures |
|---|---|---|---|---|---|---|---|---|
| `google/gemini-3.1-flash-lite` | 18/18 | 3.5 | 0 | 0 | 0 | 1.9 s | $0.0182 | none |
| `google/gemini-3.8-flash` | 18/18 | 5.4 | 0 | 0 | 0 | 12.6 s | $0.1461 | none |
| `qwen/qwen3.8-flash` | 16/18 | 6.1 | 0 | 0 | 0 | 78.7 s | $0.0493 | ProviderUnavailable 2 |
| `anthropic/claude-haiku-5.5` | 18/18 | 4.1 | 0 | 0 | 0 | 7.6 s | $0.0129 | none |
| `meta/muse-ember-1.1:free` | 17/18 | 5.9 | 0 | 0 | 0 | 31.0 s | $0.0000 | InvalidOutput 1 |

### Parts per actor
Label (link → what it is attached to); overlays in `build/eval/ai-scan-parts/`.

**family-on-meadow-sideways #0, tallest person**

| Model | Parts |
|---|---|
| `google/gemini-3.1-flash-lite` | Kopf (joint → body); Linker Arm (joint → body); Rechtes Bein (joint → body); Linkes Bein (joint → body) |
| `google/gemini-3.8-flash` | Kopf (joint → body); Linker Arm (joint → body); Linkes Bein (joint → body); Rechtes Bein (joint → body); Rechter Arm (joint → body) |
| `qwen/qwen3.8-flash` | Kopf (joint → body); Arm (joint → body); rechtes Bein (joint → body); rechter Schuh (worn → rechtes Bein); linkes Bein (joint → body); linker Schuh (worn → linkes Bein) |
| `anthropic/claude-haiku-5.5` | Kopf (joint → body); linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `meta/muse-ember-1.1:free` | Kopf (joint → body); Arm links im Bild (joint → body); Bein rechts im Bild (joint → body); Bein links im Bild (joint → body); Arm rechts im Bild (joint → body); Schuh rechts im Bild (worn → Bein rechts im Bild); Schuh links im Bild (worn → Bein links im Bild); Ohr (fixed → Kopf) |

**family-on-meadow-sideways #1, person in blue**

| Model | Parts |
|---|---|
| `google/gemini-3.1-flash-lite` | linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); Kopf (joint → body) |
| `google/gemini-3.8-flash` | Linkes Bein (joint → body); Rechtes Bein (joint → body); Kopf (joint → body); Linker Arm (joint → body); Rechter Arm (joint → body) |
| `qwen/qwen3.8-flash` | rechtes Bein (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); Kopf (joint → body); linker Arm (joint → body); gehaltener Gegenstand (held → linker Arm) |
| `anthropic/claude-haiku-5.5` | rechter Arm (joint → body); linker Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); Kopf (joint → body) |
| `meta/muse-ember-1.1:free` | Bein rechts im Bild (joint → body); Arm rechts im Bild (joint → body); Bein links im Bild (joint → body); Arm links im Bild (joint → body); Kopf (joint → body) |

**family-on-meadow-sideways #2, middle person**

| Model | Parts |
|---|---|
| `google/gemini-3.1-flash-lite` | Kopf (joint → body); Linker Arm (joint → body); Rechter Arm (joint → body); Linkes Bein (joint → body); Rechtes Bein (joint → body) |
| `google/gemini-3.8-flash` | Kopf (joint → body); Rechter Arm (joint → body); Linker Arm (joint → body); Rechtes Bein (joint → body); Linkes Bein (joint → body) |
| `qwen/qwen3.8-flash` | Kopf (joint → body); rechter Zopf (joint → Kopf); linker Zopf (joint → Kopf); rechtes Bein (joint → body); linkes Bein (joint → body); rechter Arm (joint → body); linker Arm (joint → body) |
| `anthropic/claude-haiku-5.5` | Kopf (joint → body); linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `meta/muse-ember-1.1:free` | Zopf (fixed → Kopf); linker Arm (joint → body); Kopf (joint → body); linker Schuh (worn → linkes Bein); rechter Arm (joint → body); rechtes Bein (joint → body); linkes Bein (joint → body); rechter Schuh (worn → rechtes Bein) |

**family-on-meadow-sideways #3, second smallest**

| Model | Parts |
|---|---|
| `google/gemini-3.1-flash-lite` | Kopf (joint → body); Linker Arm (joint → body); Rechter Arm (joint → body); Linkes Bein (joint → body); Rechtes Bein (joint → body) |
| `google/gemini-3.8-flash` | Kopf (joint → body); Linker Arm (joint → body); Linkes Bein (joint → body); Rechtes Bein (joint → body); Rechter Arm (joint → body) |
| `qwen/qwen3.8-flash` | AiProviderUnavailable |
| `anthropic/claude-haiku-5.5` | Stock in der Hand (held → linker Arm); linker Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `meta/muse-ember-1.1:free` | AiInvalidOutput |

**family-on-meadow-sideways #4, smallest**

| Model | Parts |
|---|---|
| `google/gemini-3.1-flash-lite` | Kopf (joint → body); Linker Arm (joint → body); Rechter Arm (joint → body); Linkes Bein (joint → body); Rechtes Bein (joint → body) |
| `google/gemini-3.8-flash` | Kopf (joint → body); Rechtes Bein (joint → body); Linkes Bein (joint → body); Zopf (joint → Kopf); Linker Arm (joint → body); Rechter Arm (joint → body) |
| `qwen/qwen3.8-flash` | Kopf (joint → body); rechtes Bein (joint → body); linkes Bein (joint → body); Pferdeschwanz (joint → Kopf); linker Arm (joint → body); rechter Arm (joint → body) |
| `anthropic/claude-haiku-5.5` | Kopf (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); Pferdeschwanz (joint → Kopf) |
| `meta/muse-ember-1.1:free` | Kopf (joint → body); Pferdeschwanz (joint → Kopf); Bein links im Bild (joint → body); Bein rechts im Bild (joint → body); Schuh links im Bild (worn → Bein links im Bild); Schuh rechts im Bild (worn → Bein rechts im Bild) |

**cat-by-tree-sideways #0, cat**

| Model | Parts |
|---|---|
| `google/gemini-3.1-flash-lite` | Kopf (joint → body); Schwanz (joint → body) |
| `google/gemini-3.8-flash` | Kopf (joint → body); Hinterbein (joint → body); linkes Vorderbein (joint → body); rechtes Vorderbein (joint → body); Schwanz (joint → body) |
| `qwen/qwen3.8-flash` | Kopf (joint → body); Hinterlauf (joint → body); linker Vorderlauf (joint → body); rechter Vorderlauf (joint → body); linkes Ohr (joint → Kopf); rechtes Ohr (joint → Kopf); Schwanz (joint → body) |
| `anthropic/claude-haiku-5.5` | rechtes Vorderbein (joint → body); linkes Vorderbein (joint → body); Schwanz (joint → body); linkes Ohr (joint → body); rechtes Ohr (joint → body) |
| `meta/muse-ember-1.1:free` | Kopf (joint → body); Hinterbein rechts im Bild (joint → body); Vorderbein links im Bild (joint → body); Vorderbein rechts im Bild (joint → body); Schwanz (joint → body); Ohr links im Bild (joint → Kopf); Ohr rechts im Bild (joint → Kopf) |

**painted-owl-on-branch #0, owl**

| Model | Parts |
|---|---|
| `google/gemini-3.1-flash-lite` | linker Flügel (joint → body); rechter Flügel (joint → body) |
| `google/gemini-3.8-flash` | Linker Flügel (joint → body); Rechter Flügel (joint → body); Rechter Fuß (joint → body); Linker Fuß (joint → body) |
| `qwen/qwen3.8-flash` | linker Flügel (joint → body); rechter Flügel (joint → body); linkes Ohr (fixed → body); rechtes Ohr (fixed → body); rechtes Bein (joint → body); linkes Bein (joint → body) |
| `anthropic/claude-haiku-5.5` | linker Flügel (joint → body); rechter Flügel (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `meta/muse-ember-1.1:free` | Flügel links (joint → body); Flügel rechts (joint → body); Ohrenbüschel links (joint → body); Ohrenbüschel rechts (joint → body); Bein rechts (joint → body); Bein links (joint → body) |

**pencil-princesses-sideways #0, princess left**

| Model | Parts |
|---|---|
| `google/gemini-3.1-flash-lite` | Kopf (joint → body); Krone (worn → Kopf) |
| `google/gemini-3.8-flash` | Kopf (joint → body); Rechtes Bein (joint → body); Linkes Bein (joint → body); Linker Arm (joint → body); Rechter Arm (joint → body); Krone (worn → Kopf) |
| `qwen/qwen3.8-flash` | Kopf (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); Krone (worn → Kopf); linker Arm (joint → body); rechter Arm (joint → body) |
| `anthropic/claude-haiku-5.5` | Krone (worn → body); linker Arm (joint → body); rechter Arm (joint → body); Beine (joint → body) |
| `meta/muse-ember-1.1:free` | Kopf (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); rechter Arm (joint → body); linker Arm (joint → body); Krone (worn → Kopf) |

**pencil-princesses-sideways #1, princess with star**

| Model | Parts |
|---|---|
| `google/gemini-3.1-flash-lite` | Linker Arm (joint → body); Kopf (joint → body); Krone (worn → Kopf) |
| `google/gemini-3.8-flash` | Kopf (joint → body); Zopf (joint → Kopf); Rechtes Bein (joint → body); Linkes Bein (joint → body); Linker Arm (joint → body); Rechter Arm (joint → body); Krone (worn → Kopf) |
| `qwen/qwen3.8-flash` | AiProviderUnavailable |
| `anthropic/claude-haiku-5.5` | Krone (worn → body); linker Arm (joint → body); Schild mit Stern (held → linker Arm); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `meta/muse-ember-1.1:free` | Zopf (fixed → Kopf); Kopf (joint → body); Bein links (joint → body); Arm links (joint → body); Bein rechts (joint → body); Krone (worn → Kopf) |

**pencil-princesses-sideways #2, child**

| Model | Parts |
|---|---|
| `google/gemini-3.1-flash-lite` | Kopf (joint → body); Krone (worn → Kopf); Linker Arm (joint → body); Rechter Arm (joint → body); Linkes Bein (joint → body); Rechtes Bein (joint → body) |
| `google/gemini-3.8-flash` | Kopf (joint → body); Krone (worn → Kopf); linker Arm (joint → body); rechtes Bein (joint → body); rechter Arm (joint → body); linkes Bein (joint → body) |
| `qwen/qwen3.8-flash` | Kopf (joint → body); Krone (worn → Kopf); linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `anthropic/claude-haiku-5.5` | linker Arm (joint → body); rechter Arm (joint → body); Krone (worn → body) |
| `meta/muse-ember-1.1:free` | Kopf (joint → body); Krone (worn → Kopf); Bein links (joint → body); Arm links (joint → body); Arm rechts (joint → body); Bein rechts (joint → body) |

**pencil-princesses-sideways #3, large princess**

| Model | Parts |
|---|---|
| `google/gemini-3.1-flash-lite` | Kopf (joint → body); linker Arm (joint → body); rechter Arm (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); Krone (worn → Kopf); Tasche (worn → body) |
| `google/gemini-3.8-flash` | Kopf (joint → body); rechtes Bein (joint → body); linkes Bein (joint → body); linker Arm (joint → body); rechter Arm (joint → body); Umhängetasche (worn → body); Krone (worn → Kopf) |
| `qwen/qwen3.8-flash` | Kopf (joint → body); Bein rechts (joint → body); Bein links (joint → body); Arm links (joint → body); Arm rechts (joint → body); Krone (worn → Kopf) |
| `anthropic/claude-haiku-5.5` | Arm rechts (joint → body); Arm links (joint → body); Krone (worn → body); Tasche (held → Arm links); Beine (joint → body); Halskette (worn → body) |
| `meta/muse-ember-1.1:free` | Kopf (joint → body); Umhängetasche (worn → body); Bein im Bild rechts (joint → body); Bein im Bild links (joint → body); Arm im Bild links (joint → body); Arm im Bild rechts (joint → body); Krone (worn → Kopf); Halskette (worn → body) |

**pencil-princesses-sideways #4, princess with glasses**

| Model | Parts |
|---|---|
| `google/gemini-3.1-flash-lite` | Kopf (joint → body); Linker Arm (joint → body); Rechter Arm (joint → body); Krone (worn → Kopf) |
| `google/gemini-3.8-flash` | Linkes Bein (joint → body); Rechtes Bein (joint → body); Kopf (joint → body); Rechter Arm (joint → body); Linker Arm (joint → body); Krone (worn → Kopf) |
| `qwen/qwen3.8-flash` | rechtes Bein (joint → body); linkes Bein (joint → body); Kopf (joint → body); Krone (worn → Kopf); rechter Arm (joint → body); linker Arm (joint → body); Brille (worn → Kopf); gehaltener Gegenstand (held → linker Arm) |
| `anthropic/claude-haiku-5.5` | linkes Bein (joint → body); rechtes Bein (joint → body); linker Arm (joint → body); rechter Arm (joint → body); Krone (worn → body); Gegenstand in der Hand (held → linker Arm) |
| `meta/muse-ember-1.1:free` | Linkes Bein (joint → body); Rechtes Bein (joint → body); Kopf (joint → body); Krone (worn → Kopf); Rechter Arm (joint → body); Linker Arm (joint → body); Brille (worn → Kopf) |

**animals-in-enclosures #0, bunny**

| Model | Parts |
|---|---|
| `google/gemini-3.1-flash-lite` | linkes Ohr (joint → body); rechtes Ohr (joint → body) |
| `google/gemini-3.8-flash` | Linkes Ohr (joint → body); Rechtes Ohr (joint → body); Linke Pfote (joint → body); Rechte Pfote (joint → body) |
| `qwen/qwen3.8-flash` | Schild (held → linke Pfote); linkes Ohr (joint → body); rechtes Ohr (joint → body); linke Pfote (joint → body); rechte Pfote (joint → body) |
| `anthropic/claude-haiku-5.5` | linkes Ohr (joint → body); rechtes Ohr (joint → body); linke Pfote (joint → body); rechte Pfote (joint → body) |
| `meta/muse-ember-1.1:free` | Ohr rechts im Bild (joint → body); Ohr links im Bild (joint → body); Pfote links im Bild (joint → body); Pfote rechts im Bild (joint → body) |

**animals-in-enclosures #1, frog**

| Model | Parts |
|---|---|
| `google/gemini-3.1-flash-lite` | (none) |
| `google/gemini-3.8-flash` | Kopf (joint → body); rechtes Bein (joint → body); linkes Vorderbein (joint → body); rechtes Vorderbein (joint → body); linkes Hinterbein (joint → body) |
| `qwen/qwen3.8-flash` | Kopf (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); linker Arm (joint → body); rechter Arm (joint → body) |
| `anthropic/claude-haiku-5.5` | linkes Bein (joint → body); rechtes Bein (joint → body) |
| `meta/muse-ember-1.1:free` | Kopf (joint → body); Linkes Bein (joint → body); Rechtes Bein (joint → body); Linkes Vorderbein (joint → body); Rechtes Vorderbein (joint → body) |

**animals-in-enclosures #2, owl**

| Model | Parts |
|---|---|
| `google/gemini-3.1-flash-lite` | Kopf (joint → body) |
| `google/gemini-3.8-flash` | Kopf (joint → body); Linker Flügel (joint → body); Rechter Flügel (joint → body); Linker Fuß (joint → body); Rechter Fuß (joint → body) |
| `qwen/qwen3.8-flash` | Kopf (joint → body); linkes Ohr (fixed → Kopf); rechtes Ohr (fixed → Kopf); linker Flügel (joint → body); rechter Flügel (joint → body); linker Fuß (joint → body); rechter Fuß (joint → body) |
| `anthropic/claude-haiku-5.5` | linkes Ohr (joint → body); rechtes Ohr (joint → body); linker Fuß (joint → body); rechter Fuß (joint → body) |
| `meta/muse-ember-1.1:free` | Kopf (joint → body); Arm links im Bild (joint → body); Arm rechts im Bild (joint → body); Fuß links im Bild (joint → body); Fuß rechts im Bild (joint → body) |

**animals-in-enclosures #3, red bird left**

| Model | Parts |
|---|---|
| `google/gemini-3.1-flash-lite` | Krone (worn → body); Linker Arm (joint → body); Rechter Arm (joint → body); Linkes Bein (joint → body); Rechtes Bein (joint → body) |
| `google/gemini-3.8-flash` | Kamm (joint → body); Rechtes Bein (joint → body); Linkes Bein (joint → body); Linker Flügel (joint → body); Rechter Flügel (joint → body) |
| `qwen/qwen3.8-flash` | Krone (worn → body); linker Flügel (joint → body); rechter Flügel (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `anthropic/claude-haiku-5.5` | linkes Bein (joint → body); rechtes Bein (joint → body) |
| `meta/muse-ember-1.1:free` | linkes Bein (joint → body); rechtes Bein (joint → body); Kamm auf dem Kopf (fixed → body) |

**animals-in-enclosures #4, red bird right**

| Model | Parts |
|---|---|
| `google/gemini-3.1-flash-lite` | Krone (worn → body) |
| `google/gemini-3.8-flash` | Brille (worn → body); linker Flügel (joint → body); rechter Flügel (joint → body); Schleife (worn → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `qwen/qwen3.8-flash` | Krone (worn → body); linkes Bein (joint → body); rechtes Bein (joint → body) |
| `anthropic/claude-haiku-5.5` | (none) |
| `meta/muse-ember-1.1:free` | Krone (worn → body); linkes Bein (joint → body); rechtes Bein (joint → body) |

**girl-in-her-room #0, girl**

| Model | Parts |
|---|---|
| `google/gemini-3.1-flash-lite` | Linker Arm (joint → body); Kleines Ding (held → Linker Arm); Rechter Arm (joint → body); Kopf (joint → body) |
| `google/gemini-3.8-flash` | Kopf (joint → body); Linkes Bein (joint → body); Rechtes Bein (joint → body); Rechter Arm (joint → body); Linker Arm (joint → body); Gegenstand in der Hand (held → Rechter Arm) |
| `qwen/qwen3.8-flash` | Kopf (joint → body); linkes Bein (joint → body); rechtes Bein (joint → body); linker Arm (joint → body); rechter Arm (joint → body); Stab (held → rechter Arm); linker Schuh (worn → linkes Bein); rechter Schuh (worn → rechtes Bein) |
| `anthropic/claude-haiku-5.5` | Arm mit Gegenstand (joint → body); Gegenstand in der Hand (held → Arm mit Gegenstand); anderer Arm (joint → body); rote Haarspangen (worn → body); Beine (joint → body) |
| `meta/muse-ember-1.1:free` | Kopf (joint → body); Bein links im Bild (joint → body); Bein rechts im Bild (joint → body); Arm mit Gegenstand (joint → body); Arm an der Seite (joint → body); Gegenstand in der Hand (held → Arm mit Gegenstand); Schleife links im Bild (worn → Kopf); Schleife rechts im Bild (worn → Kopf) |

## Errors
- `qwen/qwen3.8-flash` (1×): AiInvalidOutput · finish length · provider Alibaba
- `qwen/qwen3.8-flash` (3×): AiProviderUnavailable
- `google/gemma-4-31b-it:free` (1×): AiModelUnsupported · HTTP 404 · No endpoints found that can handle the requested parameters. To learn more about provider routing, visit: https://openrouter.ai/docs/guides/routing/provider-selection
- `google/gemma-4-26b-a4b-it:free` (1×): AiModelUnsupported · HTTP 404 · No endpoints found that can handle the requested parameters. To learn more about provider routing, visit: https://openrouter.ai/docs/guides/routing/provider-selection
- `nvidia/nemotron-3.5-super-vl:free` (1×): AiModelUnsupported · HTTP 404 · No endpoints found matching your data policy (Free model training). Configure: https://openrouter.ai/settings/privacy
- `meta/muse-ember-1.1:free` (1×): AiInvalidOutput · finish length · provider Meta

## Appendix: per photo

### family-on-meadow-sideways
Expected: actors tallest person, person in blue, middle person, second smallest, smallest; items sun (scenery), rainbow with cloud (scenery).

| Model | Actors @0.5 / @0.3 | Items @0.5 / @0.3 | Unmatched | Roles | Time | Cost |
|---|---|---|---|---|---|---|
| `google/gemini-3.1-flash-lite` | 5 / 5 of 5 | 2 / 2 of 2 | 0 of 7 | 7/7 | 4.9 s | $0.0034 |
| `google/gemini-3.8-flash` | 5 / 5 of 5 | 2 / 2 of 2 | 0 of 7 | 7/7 | 14.0 s | $0.0098 |
| `qwen/qwen3.8-flash` | 5 / 5 of 5 | 2 / 2 of 2 | 0 of 7 | 7/7 | 21.7 s | $0.0014 |
| `anthropic/claude-haiku-5.5` | 5 / 5 of 5 | 2 / 2 of 2 | 0 of 7 | 7/7 | 12.7 s | $0.0016 |
| `meta/muse-ember-1.1:free` | 5 / 5 of 5 | 2 / 2 of 2 | 0 of 7 | 7/7 | 23.9 s | $0.0000 |

| Model | Title · stage set · setting | Summary | Drawing tags |
|---|---|---|---|
| `google/gemini-3.1-flash-lite` | Eine fröhliche Gruppe im Freien · Treffen auf der bunten Wiese · Eine sonnige Wiese mit einem Regenbogen am Himmel. | Das Bild zeigt fünf Kinder, die nebeneinander auf einer Wiese stehen. Über ihnen scheint die Sonne und ein kleiner Regenbogen ist zu sehen. | mood:fröhlich, theme:Freundschaft, theme:Kinder, setting:Wiese, technique:Buntstift |
| `google/gemini-3.8-flash` | Familie unter der Sonne · Der sonnige Hügel · Auf einem großen grünen Hügel unter einer warmen Sonne und einem Regenbogen | Fünf Personen stehen gemeinsam nebeneinander auf einem Hügel. Über ihnen scheinen eine leuchtende Sonne und ein bunter kleiner Regenbogen. | style:bunt, style:skizzenhaft, mood:fröhlich, mood:sonnig, mood:harmonisch, theme:familie, theme:gemeinschaft, theme:natur, setting:wiese, setting:hügel, setting:draußen, technique:buntstift, technique:bleistift |
| `qwen/qwen3.8-flash` | Freunde auf dem grünen Hügel · Ein Tag auf dem Hügel · Auf einem grünen Hügel unter blauem Himmel mit Sonne und Regenbogen. | Fünf fröhliche Kinder stehen nebeneinander auf einem grünen Hügel. Am blauen Himmel leuchten eine große Sonne und ein kleiner Regenbogen über einer Wolke. | style:kindlich, style:strichmännchen, style:bunt, mood:fröhlich, mood:heiter, mood:warm, theme:freundschaft, theme:familie, theme:kinder, setting:hügel, setting:wiese, setting:himmel, technique:buntstift, technique:bleistift |
| `anthropic/claude-haiku-5.5` | Freunde auf der Wiese · Fröhliche Freunde auf der Wiese · eine Wiese unter Sonne und Regenbogen | Fünf Figuren stehen nebeneinander auf einer grünen Wiese. Über ihnen scheint eine gelbe Sonne und ein bunter Regenbogen ist zu sehen. | style:bunt, mood:fröhlich, theme:Freundschaft, theme:Familie, setting:Wiese, technique:Buntstift, technique:Filzstift |
| `meta/muse-ember-1.1:free` | Fünf Freunde auf der Wiese · Fünf Freunde unter Sonne und Regenbogen · auf einer Wiese unter Sonne und Regenbogen | Fünf lächelnde Figuren stehen nebeneinander auf einer grünen Wiese. Oben rechts scheint eine gelbe Sonne, und in der Mitte leuchtet ein kleiner Regenbogen auf einer Wolke. Der Himmel ist mit blauen Strichen gemalt. | style:kritzlig, style:einfach, mood:fröhlich, mood:freundlich, theme:Freundschaft, theme:Zusammensein, setting:Wiese, setting:Himmel im Freien, technique:Buntstift, technique:Bleistift |

Figures per model: what · name · role · size · view · matched target (IoU) · tags · extras (what the parser could not map, as written)

- `google/gemini-3.1-flash-lite`:
  - Person mit rotem Kleid · Mädchen 1 · actor · medium · front · tallest person (0.81) · kind:Person, kind:Mädchen, form:eckig, mood:fröhlich, character:freundlich, pose:stehend
  - Person mit blauem Oberteil · Junge · actor · medium · front · person in blue (0.85) · kind:Person, kind:Junge, form:eckig, mood:fröhlich, character:mutig, pose:stehend
  - Person mit Pferdeschwanz · Mädchen 2 · actor · medium · front · middle person (0.86) · kind:Person, kind:Mädchen, form:eckig, mood:fröhlich, character:neugierig, pose:stehend
  - Person im violetten Kleid · Mädchen 3 · actor · medium · front · second smallest (0.70) · kind:Person, kind:Mädchen, form:eckig, mood:fröhlich, character:schüchtern, pose:stehend
  - Kleines Mädchen · Mädchen 4 · actor · medium · front · smallest (0.70) · kind:Person, kind:Mädchen, form:eckig, mood:fröhlich, character:lebhaft, pose:stehend
  - Sonne · Sonne · fixed · huge · none · sun (0.95) · kind:Natur, form:rund, mood:fröhlich
  - Regenbogen · Regenbogen · fixed · large · none · rainbow with cloud (0.58) · kind:Natur, form:rund, mood:fröhlich
- `google/gemini-3.8-flash`:
  - Sonne · Lachende Sonne · fixed · huge · none · sun (0.96) · kind:himmelskörper, kind:sonne, form:rund, form:sternförmig, mood:fröhlich, mood:hell
  - Person mit blauem T-Shirt · Junge im blauen Shirt · actor · medium · front · person in blue (0.89) · kind:person, kind:kind, form:aufrecht, mood:fröhlich, character:freundlich, pose:stehend
  - Person im gestreiften Kleid · Mädchen im roten Kleid · actor · medium · front · tallest person (0.94) · kind:person, kind:kind, form:aufrecht, mood:fröhlich, character:lebhaft, pose:stehend
  - Person in der Mitte · Mädchen in der Mitte · actor · medium · front · middle person (0.85) · kind:person, kind:kind, form:aufrecht, mood:fröhlich, character:freundlich, pose:stehend
  - Kleines Mädchen im lila Kleid · Mädchen im lila Kleid · actor · medium · front · second smallest (0.77) · kind:person, kind:kind, form:zierlich, mood:fröhlich, character:lieb, pose:stehend
  - Kleinstes Mädchen · Kleines Kind · actor · small · front · smallest (0.77) · kind:person, kind:kind, form:klein, mood:fröhlich, character:niedlich, pose:stehend
  - Regenbogen mit Wolke · Bunter Regenbogen · fixed · large · front · rainbow with cloud (0.92) · kind:wetter, kind:himmel, form:gebogen, mood:farbenfroh, mood:friedlich
- `qwen/qwen3.8-flash`:
  - Mädchen mit Pferdeschwanz im Kleid · Mäuschen · actor · medium · front · tallest person (0.95) · kind:person, kind:mädchen, form:lang, form:eckig, mood:fröhlich, character:freundlich, character:lustig, pose:stehend
  - Kind im blauen Oberteil · Blaumann · actor · medium · front · person in blue (0.91) · kind:person, kind:kind, form:lang, form:eckig, mood:fröhlich, character:lustig, character:offen, pose:stehend
  - Kind mit Pferdeschwanz in Grau · Grauschwanz · actor · medium · front · middle person (0.85) · kind:person, kind:kind, form:lang, form:eckig, mood:ruhig, character:still, character:freundlich, pose:stehend
  - Kind im rosa Kleid · Rosa · actor · medium · front · second smallest (0.73) · kind:person, kind:kind, form:lang, form:eckig, mood:friedlich, character:schüchtern, character:lieb, pose:stehend
  - Kind im orangen Kleid · Sonnenscheinchen · actor · small · front · smallest (0.75) · kind:person, kind:kind, form:klein, form:eckig, mood:fröhlich, character:neugierig, character:munter, pose:stehend
  - Regenbogen über einer Wolke · Glücksbogen · fixed · huge · none · rainbow with cloud (0.79) · kind:regenbogen, kind:wetter, form:bogenförmig, form:lang, mood:fröhlich
  - Sonne mit Strahlen · Große Sonne · fixed · huge · none · sun (0.96) · kind:sonne, kind:wetter, form:rund, form:spitz, mood:warm, mood:fröhlich
- `anthropic/claude-haiku-5.5`:
  - Mädchen mit Rock und Pferdeschwanz · Lina · actor · medium · front · tallest person (0.87) · kind:Person, kind:Mädchen, form:lang, mood:fröhlich, character:freundlich, pose:stehend
  - Junge im blauen Pullover · Tim · actor · medium · front · person in blue (0.88) · kind:Person, kind:Junge, form:lang, mood:fröhlich, character:mutig, pose:stehend
  - großes Mädchen im grauen Kleid · Mia · actor · medium · front · middle person (0.85) · kind:Person, kind:Mädchen, form:lang, mood:fröhlich, character:neugierig, pose:stehend
  - Mädchen im rosa Kleid · Emma · actor · small · front · second smallest (0.66) · kind:Person, kind:Mädchen, form:lang, mood:fröhlich, character:freundlich, pose:stehend
  - kleines Mädchen mit Pferdeschwanz · Mini · actor · small · front · smallest (0.70) · kind:Person, kind:Mädchen, form:lang, mood:fröhlich, character:schüchtern, pose:stehend
  - gelbe Sonne mit Strahlen · die Sonne · fixed · huge · none · sun (0.97) · kind:Himmelskörper, kind:Sonne, form:rund, form:strahlig, mood:fröhlich
  - Regenbogen mit Wolke · der Regenbogen · fixed · large · none · rainbow with cloud (0.89) · kind:Wetter, kind:Regenbogen, form:bogenförmig, mood:fröhlich
- `meta/muse-ember-1.1:free`:
  - Mädchen in rosa Kleid · Die Große in Rosa · actor · medium · front · tallest person (0.88) · kind:Person, kind:Mädchen, form:länglich, form:dreieckig, mood:fröhlich, character:freundlich, pose:stehdend
  - Person in blauem Oberteil · Die in Blau · actor · medium · front · person in blue (0.93) · kind:Person, form:länglich, mood:fröhlich, character:freundlich, pose:stehend
  - Mädchen mit Pferdeschwanz · Die in der Mitte · actor · medium · front · middle person (0.89) · kind:Person, kind:Mädchen, form:länglich, form:dreieckig, mood:fröhlich, character:freundlich, pose:stehend
  - kleines Mädchen in Kleid · Die Kleine · actor · medium · front · second smallest (0.76) · kind:Person, kind:Mädchen, form:länglich, form:dreieckig, mood:fröhlich, character:freundlich, pose:stehend
  - sehr kleines Mädchen in Kleid · Die Kleinste · actor · medium · front · smallest (0.77) · kind:Person, kind:Mädchen, form:länglich, form:dreieckig, mood:fröhlich, character:freundlich, pose:stehend
  - Sonne mit Strahlen · Sonnenschein · fixed · huge · none · sun (0.98) · kind:Natur, kind:Sonne, form:rund, form:strahlenförmig, mood:warm, mood:fröhlich
  - Regenbogen auf Wolke · Der bunte Bogen · fixed · huge · none · rainbow with cloud (0.88) · kind:Natur, kind:Regenbogen, form:bogenförmig, mood:fröhlich

### cat-by-tree-sideways
Expected: actors cat; items heart top (prop), heart left (prop), heart right (prop).

| Model | Actors @0.5 / @0.3 | Items @0.5 / @0.3 | Unmatched | Roles | Time | Cost |
|---|---|---|---|---|---|---|
| `google/gemini-3.1-flash-lite` | 1 / 1 of 1 | 0 / 0 of 3 | 0 of 1 | 1/1 | 3.9 s | $0.0014 |
| `google/gemini-3.8-flash` | 1 / 1 of 1 | 0 / 0 of 3 | 0 of 1 | 1/1 | 8.4 s | $0.0059 |
| `qwen/qwen3.8-flash` | 1 / 1 of 1 | 0 / 3 of 3 | 0 of 4 | 4/4 | 39.5 s | $0.0019 |
| `anthropic/claude-haiku-5.5` | 1 / 1 of 1 | 0 / 0 of 3 | 2 of 3 | 1/1 | 6.0 s | $0.0009 |
| `meta/muse-ember-1.1:free` | 1 / 1 of 1 | 0 / 3 of 3 | 0 of 4 | 4/4 | 23.6 s | $0.0000 |

| Model | Title · stage set · setting | Summary | Drawing tags |
|---|---|---|---|
| `google/gemini-3.1-flash-lite` | Der kleine Tiger · Im Reich des kleinen Tigers · Eine Wiese mit einem kleinen Tiger. | Eine Zeichnung von einem süssen kleinen Tiger, der von drei Herzen umgeben ist. | style:süß, mood:fröhlich, theme:Tiere, theme:Liebe, technique:Buntstift |
| `google/gemini-3.8-flash` | Der kleine Schmuse-Tiger · Beim kleinen Tiger · auf einem weichen Teppich im gemütlichen Zimmer | Ein gezeichneter kleiner Tiger mit großen Kulleraugen und kleinen roten Herzchen sitzt auf dem Boden. | style:Comic, style:niedlich, mood:herzlich, mood:fröhlich, mood:friedlich, theme:Tiere, theme:Liebe, theme:Freundschaft, setting:Zimmer, technique:Buntstift, technique:Bleistift |
| `qwen/qwen3.8-flash` | Kätzchen mit Herzen · Kätzchen und die Herzen · Ein Kätzchen sitzt auf einem grauen Boden, umgeben von kleinen roten Herzen. | Ein gezeichnetes Kätzchen sitzt auf einem grauen Bodenstrich. Um das Kätzchen sind drei kleine rote Herzen. | style:kindlich, style:niedlich, style:comic, mood:fröhlich, mood:lieb, theme:Tiere, theme:Freundschaft, theme:Liebe, setting:Boden, setting:einfacher Hintergrund, technique:Buntstift, technique:Bleistift |
| `anthropic/claude-haiku-5.5` | Die kleine Katze mit den Herzen · Die Katze auf dem Weg · ein stiller Platz mit roten Herzen | Eine gestreifte Katze mit großen Augen sitzt auf einem grauen Strich. Rote Herzen schweben um ihren Kopf. Das Bild wirkt lieb und fröhlich. | style:Comic, mood:fröhlich, mood:lieb, theme:Tiere, theme:Freundschaft, setting:Boden, technique:Bleistift, technique:Buntstift |
| `meta/muse-ember-1.1:free` | Niedliches Kätzchen mit Herzen · Das kleine Kätzchen und die Herzen · auf einer freien Fläche mit dem Kätzchen | Auf dem Blatt sitzt rechts ein niedliches Kätzchen mit großen Augen und Streifen. Drei kleine rote Herzen sind um seinen Kopf gezeichnet. Darunter ist eine graue Fläche als Boden angedeutet. | style:comichaft, mood:fröhlich, mood:lieb, theme:Tiere, theme:Liebe, setting:freie Fläche, technique:Bleistift, technique:Buntstift |

Figures per model: what · name · role · size · view · matched target (IoU) · tags · extras (what the parser could not map, as written)

- `google/gemini-3.1-flash-lite`:
  - kleiner Tiger · Tigerbaby · actor · small · front · cat (0.89) · kind:Tier, kind:Tiger, form:rund, mood:fröhlich, mood:niedlich, character:verspielt, pose:stehend
- `google/gemini-3.8-flash`:
  - kleiner Tiger · Streifchen · actor · small · front · cat (0.91) · kind:Tier, kind:Raubkatze, kind:Tiger, form:rundlich, form:kompakt, mood:fröhlich, mood:lieb, mood:süß, character:freundlich, character:neugierig, character:sanft, pose:sitzend
- `qwen/qwen3.8-flash`:
  - Kätzchen mit großen Augen · Miez · actor · medium · front · cat (0.91) · kind:Tier, kind:Katze, form:rund, form:lang, mood:fröhlich, mood:lieb, character:neugierig, character:schmusig, pose:sitzend
  - kleines rotes Herz · rotes Herz · movable · tiny · none · heart top (0.50) · kind:Herz, kind:Symbol, form:herzförmig, mood:lieb
  - kleines rotes Herz · rotes Herz · movable · tiny · none · heart left (0.37) · kind:Herz, kind:Symbol, form:herzförmig, mood:lieb
  - kleines rotes Herz · rotes Herz · movable · tiny · none · heart right (0.34) · kind:Herz, kind:Symbol, form:herzförmig, mood:lieb
- `anthropic/claude-haiku-5.5`:
  - Katze mit großen Augen · Mieze · actor · small · front · cat (0.92) · kind:Tier, kind:Katze, form:rund, mood:fröhlich, mood:lieb, character:verschmust, character:neugierig, pose:sitzend
  - rote Herzen · – · movable · tiny · none · no match · kind:Muster, form:herzförmig, mood:fröhlich, mood:lieb
  - graue Schattenlinien am Boden · – · fixed · large · none · no match · kind:Hintergrund, form:lang, mood:ruhig
- `meta/muse-ember-1.1:free`:
  - niedliches Kätzchen · Miezi · actor · small · front · cat (0.88) · kind:Tier, kind:Katze, form:rund, mood:fröhlich, mood:lieb, character:lieb, character:freundlich, pose:sitzend
  - rotes Herz · rotes Herzchen · movable · tiny · none · heart top (0.47) · kind:Symbol, kind:Herz, form:herzförmig, mood:fröhlich
  - rotes Herz · rotes Herzchen · movable · tiny · none · heart left (0.34) · kind:Symbol, kind:Herz, form:herzförmig, mood:fröhlich
  - rotes Herz · rotes Herzchen · movable · tiny · none · heart right (0.31) · kind:Symbol, kind:Herz, form:herzförmig, mood:fröhlich

### painted-owl-on-branch
Expected: actors owl; items heart top left (prop), heart bottom left (prop), large heart (prop), pink leaf (scenery), spider (prop), branch (scenery).

| Model | Actors @0.5 / @0.3 | Items @0.5 / @0.3 | Unmatched | Roles | Time | Cost |
|---|---|---|---|---|---|---|
| `google/gemini-3.1-flash-lite` | 0 / 0 of 1 | 0 / 0 of 6 | 3 of 3 | 0/0 | 2.8 s | $0.0020 |
| `google/gemini-3.8-flash` | 1 / 1 of 1 | 6 / 6 of 6 | 0 of 7 | 7/7 | 14.0 s | $0.0103 |
| `qwen/qwen3.8-flash` | 1 / 1 of 1 | 4 / 4 of 6 | 0 of 5 | 5/5 | 88.2 s | $0.0040 |
| `anthropic/claude-haiku-5.5` | 1 / 1 of 1 | 5 / 5 of 6 | 0 of 6 | 6/6 | 11.6 s | $0.0017 |
| `meta/muse-ember-1.1:free` | 1 / 1 of 1 | 6 / 6 of 6 | 0 of 7 | 7/7 | 32.3 s | $0.0000 |

| Model | Title · stage set · setting | Summary | Drawing tags |
|---|---|---|---|
| `google/gemini-3.1-flash-lite` | die braune eule · eule im herzenwald · ein ruhiger waldplatz mit einer eule. | ein gemälde einer braunen eule, umgeben von roten herzen. | mood:friedlich, theme:tiere, theme:liebe, setting:wald, technique:wasserfarbe, technique:filzstift |
| `google/gemini-3.8-flash` | Schlummernde Eule im Herbst · Der Zauberwald der kleinen Eule · auf einem Baumast im friedlichen Wald | Eine freundliche, braune Eule mit geschlossenen Augen sitzt auf einem Ast. Rund um sie schweben bunte Herbstblätter und Herzen. | style:painted, mood:calm, mood:cheerful, theme:animals, theme:nature, setting:forest, technique:paint, technique:felt pen |
| `qwen/qwen3.8-flash` | Eule und rote Herzen · Eule im Herzenwald · auf einem dünnen Ast mit vielen roten Herzen | Eine braune Eule steht in der Mitte. Um sie herum sind rote Herzen und ein Blatt gemalt. | style:kindlich, style:gemalt, style:kräftig, mood:gemütlich, mood:fröhlich, theme:Tiere, theme:Herzen, theme:Wald, setting:Ast, setting:Natur, technique:Wasserfarbe, technique:Filzstift |
| `anthropic/claude-haiku-5.5` | Eule im Herbst · Die Eule im Herbstwald · ein Wald im Herbst mit roten Blättern | Eine braune Eule mit geschlossenen Augen steht zwischen roten Blättern. Unten läuft ein dunkler Ast quer durchs Bild. Die Farben wirken warm und ruhig. | style:gemalt, mood:friedlich, mood:warm, theme:Tiere, theme:Herbst, setting:Wald, technique:Farbe, technique:Tusche |
| `meta/muse-ember-1.1:free` | Schlafende Eule im Herbst · Die schlafende Eule im Herbst · Auf einem Ast zwischen roten Herbstblättern | Eine braune Eule schläft mit geschlossenen Augen auf einem langen Ast. Ringsum sind große rote und helle Blätter im Herbst zu sehen. | style:locker, style:weich, mood:ruhig, mood:gemütlich, theme:Herbst, theme:Tiere, theme:Schlaf, setting:im Freien, setting:Ast, technique:Wasserfarbe |

Figures per model: what · name · role · size · view · matched target (IoU) · tags · extras (what the parser could not map, as written)

- `google/gemini-3.1-flash-lite`:
  - eule · die eule · actor · medium · front · no match · kind:tier, kind:vogel, form:rund, mood:ruhig, character:weise, pose:stehend
  - rotes herz · rotes herz · movable · tiny · none · no match · kind:symbol, form:herz-förmig, mood:fröhlich
  - rotes herz · kleines herz · movable · tiny · none · no match · kind:symbol, form:herz-förmig, mood:fröhlich
- `google/gemini-3.8-flash`:
  - gemalte Eule · Eulchen · actor · small · front · owl (0.99) · kind:animal, kind:bird, form:round, mood:calm, mood:cheerful, character:peaceful, character:sleepy, pose:standing
  - Ast · der Ast · fixed · medium · none · branch (0.90) · kind:plant, form:long, mood:calm
  - Herbstblatt · das Eichenblatt · movable · tiny · none · pink leaf (0.84) · kind:plant, mood:calm
  - großes rotes Herz · großes Herz · movable · small · none · large heart (0.94) · form:heart-shaped, mood:cheerful
  - rotes Herz · kleines Herz · movable · tiny · none · heart top left (0.87) · form:heart-shaped, mood:cheerful
  - kleines Herz · Herzenblatt · movable · tiny · none · heart bottom left (0.80) · form:heart-shaped, mood:cheerful
  - gezeichneter Stern · Sternchen · fixed · tiny · none · spider (0.85) · form:star-shaped, mood:cheerful
- `qwen/qwen3.8-flash`:
  - Eule mit zwei Flügeln · Eule · actor · medium · front · owl (0.99) · kind:Tier, kind:Vogel, kind:Eule, form:rund, form:spitz, mood:ruhig, mood:freundlich, character:sanft, character:schüchtern, pose:stehend
  - großes rotes Herz · Großes Herz · movable · small · none · large heart (0.88) · kind:Herz, form:herzförmig, form:rund, mood:lieb, mood:fröhlich
  - Herz mit schwarzem Zweig · Herz am Zweig · movable · small · none · heart top left (0.61) · kind:Herz, kind:Zweig, form:herzförmig, form:lang, mood:lieb
  - kleines rotes Herz · Kleines Herz · movable · small · none · heart bottom left (0.80) · kind:Herz, form:herzförmig, mood:lieb, mood:fröhlich
  - rotes Blatt mit Stiel · Rotes Blatt · movable · small · none · pink leaf (0.87) · kind:Blatt, kind:Pflanze, form:spitz, form:rund, mood:ruhig, mood:herbstlich
- `anthropic/claude-haiku-5.5`:
  - Eule mit geschlossenen Augen · Eulchen · actor · medium · front · owl (0.98) · kind:Tier, kind:Vogel, kind:Eule, form:rund, mood:friedlich, mood:fröhlich, character:ruhig, pose:stehend
  - großes rotes Blatt · das große Blatt · movable · small · none · large heart (0.86) · kind:Pflanze, kind:Blatt, form:herzförmig, mood:warm
  - rotes Blatt oben links · – · movable · tiny · none · heart top left (0.78) · kind:Pflanze, kind:Blatt, form:rund, mood:warm
  - rotes Blatt unten links · – · movable · tiny · none · heart bottom left (0.80) · kind:Pflanze, kind:Blatt, form:herzförmig, mood:warm, pose:liegend
  - helles Blatt unten rechts · – · movable · small · none · pink leaf (0.75) · kind:Pflanze, kind:Blatt, form:gezackt, mood:warm
  - dunkler Ast · der Ast · fixed · large · none · branch (0.90) · kind:Pflanze, kind:Ast, form:lang, mood:ruhig
- `meta/muse-ember-1.1:free`:
  - Eule mit geschlossenen Augen · Schlafeule · actor · small · front · owl (0.97) · kind:Tier, kind:Vogel, kind:Eule, form:rund, form:breit, mood:ruhig, mood:schläfrig, character:ruhig, character:sanft, character:gemütlich, pose:stehend
  - großes rotes Blatt · großes rotes Herbstblatt · fixed · tiny · none · large heart (0.90) · kind:Pflanze, kind:Blatt, form:herzförmig, form:rund, mood:herbstlich, mood:warm
  - helles Ahornblatt · helles Ahornblatt · fixed · tiny · none · pink leaf (0.76) · kind:Pflanze, kind:Blatt, form:gezackt, form:sternförmig, mood:herbstlich, mood:warm
  - kleines rotes Herzblatt · kleines rotes Herzblatt · fixed · tiny · none · heart bottom left (0.76) · kind:Pflanze, kind:Blatt, form:herzförmig, mood:herbstlich, mood:warm
  - kleines rotes Blatt · kleines rotes Blatt · fixed · tiny · none · heart top left (0.78) · kind:Pflanze, kind:Blatt, form:herzförmig, mood:herbstlich, mood:warm
  - langer Ast unten · langer schwarzer Ast · fixed · large · none · branch (0.84) · kind:Pflanze, kind:Ast, form:lang, form:dünn, form:gebogen, mood:ruhig
  - kleiner schwarzer Zweig · kleiner Zweig · fixed · small · none · spider (0.81) · kind:Pflanze, kind:Zweig, form:dünn, form:verzweigt

### pencil-princesses-sideways
Expected: actors princess left, princess with star, child, large princess, princess with glasses; items picture frame (prop), cupcake (prop), flower pot (prop), squiggle (prop), tick mark (prop), tree (scenery), wavy line (scenery).

| Model | Actors @0.5 / @0.3 | Items @0.5 / @0.3 | Unmatched | Roles | Time | Cost |
|---|---|---|---|---|---|---|
| `google/gemini-3.1-flash-lite` | 5 / 5 of 5 | 0 / 0 of 7 | 0 of 5 | 5/5 | 3.8 s | $0.0025 |
| `google/gemini-3.8-flash` | 5 / 5 of 5 | 3 / 3 of 7 | 0 of 8 | 8/8 | 25.3 s | $0.0161 |
| `qwen/qwen3.8-flash` | 5 / 5 of 5 | 3 / 4 of 7 | 0 of 9 | 9/9 | 55.2 s | $0.0029 |
| `anthropic/claude-haiku-5.5` | 5 / 5 of 5 | 3 / 3 of 7 | 0 of 8 | 8/8 | 13.4 s | $0.0018 |
| `meta/muse-ember-1.1:free` | 5 / 5 of 5 | 3 / 3 of 7 | 0 of 8 | 8/8 | 36.3 s | $0.0000 |

| Model | Title · stage set · setting | Summary | Drawing tags |
|---|---|---|---|
| `google/gemini-3.1-flash-lite` | Königliche Familie · Im königlichen Schloss · Ein Schlossraum, in dem sich die königliche Familie trifft. | Die Zeichnung zeigt mehrere Prinzessinnen und einen Prinzen, die zusammenstehen. | style:kindlich, mood:glücklich, theme:Familie, theme:Königshaus, setting:Schloss, technique:Bleistift |
| `google/gemini-3.8-flash` | Die königliche Familie · Im königlichen Schloss · Ein Schlosszimmer voller Liebe mit einer königlichen Familie | Eine königliche Familie mit Kronen steht beisammen und lächelt. An der Wand hängen ein kleines Bild, ein gestreiftes Herz und ein Blümchen. | style:strichzeichnung, style:einfach, mood:fröhlich, mood:friedlich, mood:herzlich, theme:familie, theme:königshaus, theme:prinzessin, setting:palast, setting:zimmer, technique:bleistift |
| `qwen/qwen3.8-flash` | Fünf Figuren mit Kronen · Das Königreich der Kronen · auf einem leeren Blatt, mit einer Wolke am Himmel | Eine Bleistiftzeichnung mit fünf stehenden Figuren, die alle Kronen tragen. Daneben ein Herz, eine Blume im Topf, ein gerahmtes Lächeln und eine Wolke oben. | style:kindlich, style:skizzenhaft, style:einfach, mood:fröhlich, mood:ruhig, theme:familie, theme:könige, theme:freundschaft, setting:leeres Blatt, setting:himmel, technique:bleistift |
| `anthropic/claude-haiku-5.5` | Familie mit Kronen · Die Königsfamilie · ein Zuhause mit einer Familie aus Königinnen und Prinzessinnen | Mehrere Figuren stehen nebeneinander, einige mit Kronen und Zöpfen. Oben sind ein Bild, ein Herz und eine kleine Pflanze gezeichnet. | mood:fröhlich, theme:familie, setting:zuhause, technique:Kugelschreiber |
| `meta/muse-ember-1.1:free` | Fünf Figuren lächeln zusammen · Die lachende Gruppe mit Herz und Blume · in einem Zimmer mit Bild, Herz und Blumentopf | Auf dem Bild stehen fünf Figuren nebeneinander und lächeln. Oben links sind ein Bild mit lachendem Gesicht, ein Herz und ein kleiner Blumentopf zu sehen. Fast alles ist mit Bleistift gezeichnet, nur eine kleine Stelle ist rot. | style:einfache Linien, mood:fröhlich, mood:freundlich, theme:Gruppe, theme:Zusammensein, setting:Zimmer, technique:Bleistift, technique:Farbstift |

Figures per model: what · name · role · size · view · matched target (IoU) · tags · extras (what the parser could not map, as written)

- `google/gemini-3.1-flash-lite`:
  - große Prinzessin mit Krone · die große Prinzessin · actor · medium · front · large princess (0.78) · kind:Person, kind:Prinzessin, form:lang, mood:freundlich, character:freundlich, character:mutig, pose:stehend
  - Prinz mit Krone · der Prinz · actor · medium · front · princess with glasses (0.82) · kind:Person, kind:Prinz, form:eckig, mood:fröhlich, character:fröhlich, character:mutig, pose:stehend
  - Prinzessin mit Zopf · die Prinzessin mit Zopf · actor · medium · front · princess with star (0.83) · kind:Person, kind:Prinzessin, form:lang, mood:glücklich, character:neugierig, character:lieb, pose:stehend
  - kleine Prinzessin · die kleine Prinzessin · actor · small · front · child (0.87) · kind:Person, kind:Kind, form:rund, mood:fröhlich, character:fröhlich, pose:stehend
  - Prinzessin mit hohem Haar · die kleine Prinzessin · actor · medium · front · princess left (0.89) · kind:Person, kind:Prinzessin, form:rund, mood:lächelnd, character:lieb, pose:stehend
- `google/gemini-3.8-flash`:
  - König mit Brille · König Papa · actor · large · front · princess with glasses (0.95) · kind:person, kind:könig, form:lang, mood:fröhlich, mood:freundlich, character:lieb, pose:stehend
  - Königin mit Krone und Tasche · Königin Mama · actor · large · front · large princess (0.85) · kind:person, kind:königin, form:lang, mood:fröhlich, mood:stolz, character:sanft, pose:stehend
  - Prinzessin mit langem Zopf · Prinzessin Zopf · actor · medium · front · princess with star (0.95) · kind:person, kind:prinzessin, form:rundlich, mood:fröhlich, character:aufgeweckt, pose:stehend
  - Kleine Prinzessin mit Krone · Kleine Prinzessin · actor · medium · front · princess left (0.89) · kind:person, kind:prinzessin, form:lang, mood:fröhlich, character:lieb, pose:stehend
  - Winzige Prinzessin · Mini-Prinzessin · actor · small · front · child (0.89) · kind:person, kind:baby, form:klein, mood:fröhlich, character:lieb, pose:stehend
  - Bild mit Gesicht im Rahmen · Wandbild · fixed · small · front · picture frame (0.88) · kind:möbel, kind:bild, form:eckig, mood:fröhlich
  - Gestreiftes Herz · Herz · movable · tiny · none · cupcake (0.89) · kind:form, kind:herz, form:herzförmig, mood:fröhlich
  - Vase mit Blumen · Blumenvase · fixed · tiny · front · flower pot (0.76) · kind:pflanze, kind:blume, form:eckig, mood:friedlich
- `qwen/qwen3.8-flash`:
  - Prinzessin mit Krone und Stern · die Prinzessin · actor · medium · front · large princess (0.93) · kind:person, kind:princess, form:lang, mood:fröhlich, character:stolz, pose:stehend
  - Prinz mit Krone und Brille · der Prinz · actor · medium · front · princess with glasses (0.97) · kind:person, kind:prince, form:lang, mood:fröhlich, character:schlau, pose:stehend
  - Prinzessin mit langem Zopf · die mit dem Zopf · actor · medium · front · princess with star (0.94) · kind:person, kind:princess, form:lang, mood:fröhlich, character:neugierig, pose:stehend
  - Prinzessin mit Pferdeschwanz · die mit dem Schopf · actor · medium · front · princess left (0.92) · kind:person, kind:princess, form:lang, mood:fröhlich, character:freundlich, pose:stehend
  - kleine Prinzessin mit Krone · die Kleine · actor · medium · front · child (0.89) · kind:person, kind:princess, form:rund, mood:fröhlich, character:schüchtern, pose:stehend
  - Herz · das Herz · movable · small · none · cupcake (0.75) · kind:herz, form:herzförmig, mood:lieb
  - Blume im Topf · die Blume · movable · small · none · flower pot (0.65) · kind:pflanze, kind:blume, form:rund, mood:ruhig
  - Bilderrahmen mit Gesicht · das Bild · movable · small · front · picture frame (0.83) · kind:bild, kind:rahmen, form:eckig, mood:fröhlich
  - Wolke · die Wolke · fixed · large · none · tree (0.42) · kind:wolke, form:lang, mood:ruhig
- `anthropic/claude-haiku-5.5`:
  - Mädchen mit Krone links · Prinzessin Lila · actor · medium · front · princess left (0.87) · kind:person, kind:prinzessin, form:lang, mood:fröhlich, character:freundlich, pose:stehend
  - Mädchen mit Zopf und Stern · Zopfmädchen · actor · medium · front · princess with star (0.90) · kind:person, kind:mädchen, form:lang, mood:fröhlich, character:freundlich, pose:stehend
  - große Frau mit Krone und Kleid · Die große Königin · actor · large · front · large princess (0.79) · kind:person, kind:königin, form:lang, mood:ruhig, character:elegant, pose:stehend
  - Frau mit Brille und Krone · Die Brillenfrau · actor · large · front · princess with glasses (0.87) · kind:person, kind:frau, form:lang, mood:fröhlich, character:freundlich, pose:stehend
  - kleine Figur mit Krone vorn · Das Kleine · actor · small · front · child (0.88) · kind:person, kind:kind, form:klein, mood:fröhlich, character:verspielt, pose:stehend
  - Bild mit lächelndem Gesicht · das Bild · fixed · medium · none · picture frame (0.79) · kind:bild, form:eckig, mood:fröhlich
  - Herz mit Streifen · das Herz · movable · tiny · none · cupcake (0.75) · kind:form, form:herzförmig, mood:lieb
  - kleine Pflanze im Topf · die Blume · fixed · small · none · flower pot (0.64) · kind:pflanze, kind:blume, form:rund, mood:fröhlich
- `meta/muse-ember-1.1:free`:
  - Frau mit Krone und Tasche · die Frau mit Krone · actor · medium · front · large princess (0.91) · kind:Person, kind:Frau, form:lang, mood:fröhlich, mood:freundlich, character:freundlich, pose:stehend
  - Person mit Brille und Dreieck · die Person mit Brille · actor · medium · front · princess with glasses (0.91) · kind:Person, form:lang, mood:fröhlich, character:freundlich, pose:stehend
  - Mädchen mit Zopf und Buch · das Mädchen mit Zopf · actor · medium · front · princess with star (0.92) · kind:Person, kind:Mädchen, form:lang, mood:fröhlich, character:freundlich, pose:stehend
  - Mädchen mit Pferdeschwanz · die Kleine mit Pferdeschwanz · actor · medium · front · princess left (0.95) · kind:Person, kind:Mädchen, form:lang, mood:fröhlich, character:freundlich, pose:stehend
  - kleine Figur mit Kleid · die kleinste Figur · actor · small · front · child (0.80) · kind:Person, kind:kleine Figur, form:klein, mood:fröhlich, character:freundlich, pose:stehend
  - Bild mit lachendem Gesicht · das lachende Bild · fixed · small · front · picture frame (0.84) · kind:Bild, kind:Rahmen, form:rechteckig, mood:fröhlich
  - Herz mit Streifen · das Herz · movable · small · none · cupcake (0.81) · kind:Herz, form:herzförmig, mood:fröhlich
  - Blumentopf mit Blumen · der Blumentopf · movable · small · front · flower pot (0.55) · kind:Blumentopf, kind:Blume, kind:Pflanze, mood:fröhlich

### animals-in-enclosures
Expected: actors bunny, frog, owl, red bird left, red bird right; items sun (scenery), box (prop), big fence (scenery), small fence (scenery), house (scenery).

| Model | Actors @0.5 / @0.3 | Items @0.5 / @0.3 | Unmatched | Roles | Time | Cost |
|---|---|---|---|---|---|---|
| `google/gemini-3.1-flash-lite` | 5 / 5 of 5 | 2 / 2 of 5 | 0 of 7 | 7/7 | 4.2 s | $0.0030 |
| `google/gemini-3.8-flash` | 5 / 5 of 5 | 5 / 5 of 5 | 0 of 10 | 10/10 | 17.6 s | $0.0157 |
| `qwen/qwen3.8-flash` | 0 / 0 of 5 | 0 / 0 of 5 | 0 of 0 | 0/0 | 119.9 s | $0.0058 · AiInvalidOutput |
| `anthropic/claude-haiku-5.5` | 5 / 5 of 5 | 3 / 3 of 5 | 0 of 8 | 8/8 | 12.9 s | $0.0018 |
| `meta/muse-ember-1.1:free` | 5 / 5 of 5 | 3 / 3 of 5 | 0 of 8 | 8/8 | 38.3 s | $0.0000 |

| Model | Title · stage set · setting | Summary | Drawing tags |
|---|---|---|---|
| `google/gemini-3.1-flash-lite` | Freunde auf der Wiese · Die bunte Wiese · Eine grüne Wiese an einem sonnigen Tag. | Eine schöne Zeichnung mit Tieren auf einer sonnigen Wiese. Ein Hase, ein Frosch, eine Eule und zwei Vögel spielen zusammen. | style:kindlich, mood:freundlich, mood:ruhig, theme:Tiere, theme:Freundschaft, setting:Wiese, technique:Buntstift |
| `google/gemini-3.8-flash` | Die kleinen Tierfreunde im Gehege · Auf der Tierwiese · eine weite Wiese mit Zäunen und einem kleinen Vogelhaus | Ein Häschen, ein Frosch und eine Eule stehen zusammen in einem runden Gehege auf einer Wiese. Daneben haben zwei rote Vögelchen ihr eigenes kleines Häuschen mit Zaun, während oben sanft die Sonne scheint. | style:liebevoll, style:zart, mood:friedlich, mood:ruhig, mood:fröhlich, theme:Tiere, theme:Freundschaft, theme:Natur, setting:Wiese, setting:Garten, setting:Bauernhof, technique:Buntstift, technique:Bleistift |
| `anthropic/claude-haiku-5.5` | Tiere auf der Wiese · Fröhliche Wiese mit Tieren · eine sonnige Wiese mit kleinem Häuschen | Ein weißer Hase, ein grünes Tier und ein Tier mit Kapuze stehen auf einer Wiese. Rechts stehen zwei rote Vögel neben einem kleinen Häuschen. Die gelbe Sonne scheint oben links. | style:bunt, mood:fröhlich, theme:Tiere, theme:Freundschaft, setting:Wiese, technique:Buntstift, technique:Bleistift |
| `meta/muse-ember-1.1:free` | Tiere auf der Wiese · Tierfreunde auf der Wiese · auf einer Wiese unter der gelben Sonne | Ein weißer Hase, ein grüner Frosch und eine braune Eule stehen zusammen auf der Wiese. Rechts stehen zwei rote Vögel neben einem rosa Haus. Oben links scheint eine blassgelbe Sonne. | style:einfach, style:niedlich, mood:fröhlich, mood:ruhig, theme:Tiere, theme:Tierfreunde, setting:Wiese, technique:Bleistift, technique:Buntstift |

Figures per model: what · name · role · size · view · matched target (IoU) · tags · extras (what the parser could not map, as written)

- `google/gemini-3.1-flash-lite`:
  - Hase hinter einem Zaun · Hoppel · actor · small · front · bunny (0.63) · kind:Tier, kind:Hase, form:rundlich, mood:freundlich, character:neugierig, pose:sitzend
  - Frosch · Froschi · actor · small · front · frog (0.81) · kind:Tier, kind:Frosch, form:rund, mood:fröhlich, character:verspielt, pose:sitzend
  - Eule mit Umhang · Euli · actor · small · front · owl (0.80) · kind:Tier, kind:Eule, form:spitz, mood:ruhig, character:klug, pose:stehend
  - roter Vogel · Vögelchen · actor · tiny · front · red bird left (0.58) · kind:Tier, kind:Vogel, form:rund, mood:freundlich, character:fröhlich, pose:stehend
  - roter Vogel · Vögelchen · actor · tiny · front · red bird right (0.58) · kind:Tier, kind:Vogel, form:rund, mood:freundlich, character:fröhlich, pose:stehend
  - kleines Haus · Vogelhäuschen · fixed · small · front · house (0.76) · kind:Gebäude, kind:Haus, form:spitz, mood:gemütlich
  - Sonne · Sonne · fixed · huge · none · sun (0.66) · kind:Natur, form:rund, mood:fröhlich
- `google/gemini-3.8-flash`:
  - Häschen · Häschen · actor · small · front · bunny (0.75) · kind:Tier, kind:Hase, form:rundlich, mood:fröhlich, mood:friedlich, character:lieb, character:neugierig, pose:sitzend
  - Frosch · Frosch · actor · small · front · frog (0.84) · kind:Tier, kind:Frosch, form:rundlich, mood:friedlich, mood:ruhig, character:geduldig, pose:hockend, pose:sitzend
  - Eule im Kapuzenmantel · Eulchen · actor · small · front · owl (0.84) · kind:Tier, kind:Eule, form:rundlich, mood:aufmerksam, mood:freundlich, character:klug, character:neugierig, pose:stehend
  - roter Vogel · Pieps · actor · tiny · front · red bird left (0.72) · kind:Tier, kind:Vogel, form:oval, form:rundlich, mood:munter, mood:fröhlich, character:fröhlich, pose:stehend
  - roter Vogel · Zwitscher · actor · tiny · front · red bird right (0.70) · kind:Tier, kind:Vogel, form:oval, form:rundlich, mood:munter, mood:neugierig, character:fröhlich, pose:stehend
  - kleines Häuschen · Vogelhaus · fixed · small · front · house (0.78) · kind:Gebäude, kind:Haus, form:eckig, form:spitz, mood:gemütlich, pose:stehend
  - karierte Kiste · Kiste · movable · small · front · box (0.85) · kind:Kiste, kind:Möbel, form:eckig, form:viereckig, pose:stehend
  - großer Zaun · Tierzaun · fixed · large · none · big fence (0.87) · kind:Zaun, form:oval, form:rund, mood:sicher, mood:beschützend
  - kleiner Zaun · Vogelzaun · fixed · medium · none · small fence (0.88) · kind:Zaun, form:oval, form:rund, mood:sicher
  - Sonne · Sonne · fixed · huge · none · sun (0.85) · kind:Sonne, kind:Himmel, form:rund, mood:warm, mood:sanft
- `anthropic/claude-haiku-5.5`:
  - Hase mit Kiste · Hoppel · actor · small · front · bunny (0.69) · kind:Tier, kind:Hase, form:rund, mood:fröhlich, character:neugierig, pose:sitzend
  - rosa Kiste · die Kiste · movable · small · front · box (0.83) · kind:Behälter, form:eckig
  - grünes Tier · Grünchen · actor · medium · front · frog (0.75) · kind:Tier, form:rund, mood:fröhlich, character:freundlich, pose:sitzend
  - braunes Tier mit Kapuze · Kapuzentier · actor · medium · front · owl (0.81) · kind:Tier, form:rund, mood:ruhig, character:mutig, pose:stehend
  - roter Vogel links · Rotkehlchen · actor · small · front · red bird left (0.66) · kind:Vogel, form:rund, mood:fröhlich, character:lebhaft, pose:stehend
  - roter Vogel rechts · Rotschopf · actor · small · front · red bird right (0.61) · kind:Vogel, form:rund, mood:fröhlich, character:neugierig, pose:stehend
  - kleines Haus · das Häuschen · fixed · medium · front · house (0.76) · kind:Gebäude, kind:Haus, form:spitz, form:eckig
  - Sonne · die Sonne · fixed · huge · none · sun (0.70) · kind:Himmelskörper, kind:Sonne, form:rund, mood:fröhlich
- `meta/muse-ember-1.1:free`:
  - Eule mit braunem Kleid · Euli · actor · small · front · owl (0.81) · kind:Tier, kind:Eule, form:rund, mood:ruhig, mood:freundlich, character:ruhig, character:neugierig, pose:stehend
  - grüner Frosch · Quaki · actor · small · front · frog (0.80) · kind:Tier, kind:Frosch, form:rund, mood:fröhlich, mood:ruhig, character:fröhlich, character:ruhig, pose:sitzend
  - weißer Hase · Hoppel · actor · medium · front · bunny (0.73) · kind:Tier, kind:Hase, form:rund, mood:freundlich, mood:ruhig, character:neugierig, character:freundlich, pose:stehend
  - roter Vogel links · Piep · actor · small · front · red bird left (0.62) · kind:Tier, kind:Vogel, form:rund, mood:fröhlich, character:fröhlich, character:aufgeweckt, pose:stehend
  - roter Vogel rechts · Piepo · actor · small · front · red bird right (0.67) · kind:Tier, kind:Vogel, form:rund, mood:fröhlich, character:fröhlich, character:aufgeweckt, pose:stehend
  - rosa Haus · das kleine Haus · fixed · huge · front · house (0.71) · kind:Gebäude, kind:Haus, form:eckig, mood:ruhig
  - rosa Kiste · die rosa Kiste · movable · medium · front · box (0.87) · kind:Gegenstand, kind:Kiste, form:eckig, mood:ruhig
  - Sonne · die Sonne · fixed · huge · none · sun (0.78) · kind:Natur, kind:Sonne, form:rund, mood:warm, mood:fröhlich

### girl-in-her-room
Expected: actors girl; items ceiling lamp (scenery), window left (scenery), window right (scenery), wardrobe (scenery), chest of drawers (scenery), clothes rack (scenery), bed (scenery), door (scenery), bedside lamp (scenery), TV (scenery), chair (scenery), box on the floor (prop), toy (prop).

| Model | Actors @0.5 / @0.3 | Items @0.5 / @0.3 | Unmatched | Roles | Time | Cost |
|---|---|---|---|---|---|---|
| `google/gemini-3.1-flash-lite` | 1 / 1 of 1 | 3 / 3 of 13 | 1 of 5 | 4/4 | 3.2 s | $0.0023 |
| `google/gemini-3.8-flash` | 1 / 1 of 1 | 6 / 6 of 13 | 0 of 7 | 5/7 | 23.7 s | $0.0139 |
| `qwen/qwen3.8-flash` | 0 / 0 of 1 | 0 / 0 of 13 | 0 of 0 | 0/0 | 120.0 s | $0.0000 · AiProviderUnavailable |
| `anthropic/claude-haiku-5.5` | 1 / 1 of 1 | 9 / 9 of 13 | 0 of 10 | 9/10 | 12.1 s | $0.0020 |
| `meta/muse-ember-1.1:free` | 1 / 1 of 1 | 10 / 10 of 13 | 1 of 12 | 11/11 | 39.3 s | $0.0000 |

| Model | Title · stage set · setting | Summary | Drawing tags |
|---|---|---|---|
| `google/gemini-3.1-flash-lite` | Mein Zimmer · Im Kinderzimmer · Ein gemütliches Zimmer mit Schreibtisch und Lampe. | Ein gezeichnetes Kinderzimmer mit einem Mädchen in der Mitte, das zwischen Möbeln steht. | mood:gemütlich, theme:Zuhause, setting:Kinderzimmer, technique:Buntstift |
| `google/gemini-3.8-flash` | Im Kinderzimmer · Im Zimmer · in einem hellen Kinderzimmer mit Bett, Schrank und Bildern an der Wand | Das Bild zeigt ein gemütliches Zimmer mit Bett, Schrank, Stuhl und Bildern. Mitten im Raum steht ein Mädchen mit Zöpfen und blickt überrascht nach vorn. | style:naiv, style:buntstiftzeichnung, mood:freundlich, mood:gemütlich, mood:neugierig, theme:alltag, theme:zuhause, theme:spielen, setting:kinderzimmer, setting:innenraum, technique:coloured pencil, technique:pencil |
| `anthropic/claude-haiku-5.5` | Mein Zimmer · Im Kinderzimmer · ein gemütliches Kinderzimmer mit Bett und Fenstern | Ein Mädchen steht in seinem Zimmer. Um sie herum sind ein Bett, ein Schrank, ein Stuhl und ein Bildschirm. Zwei Fenster mit roten Vorhängen hängen an der Wand. | style:schlicht, mood:gemütlich, mood:ruhig, theme:Zuhause, theme:Alltag, setting:Kinderzimmer, technique:Buntstift, technique:Bleistift, technique:Filzstift |
| `meta/muse-ember-1.1:free` | Mädchen im Zimmer · Im hellen Zimmer · in einem hellen Zimmer mit Möbeln | Ein Mädchen steht in der Mitte eines hellen Zimmers mit Möbeln, Fenstern und Lampen. Links steht ein Bett, rechts eine Kommode und ein Stuhl. Der Boden ist mit rosa und grauen Strichen gemalt. | style:einfach, style:Strichzeichnung, mood:ruhig, mood:hell, theme:Zuhause, theme:Zimmer, setting:helles Zimmer, technique:Buntstift, technique:Bleistift |

Figures per model: what · name · role · size · view · matched target (IoU) · tags · extras (what the parser could not map, as written)

- `google/gemini-3.1-flash-lite`:
  - Mädchen mit Zöpfen · Das Mädchen · actor · medium · front · girl (0.94) · kind:Mensch, form:lang, mood:überrascht, character:freundlich, pose:stehend
  - Schreibtisch mit Monitor · Der Computertisch · fixed · medium · side 180° · TV (0.95) · kind:Möbel, form:eckig
  - Kleiner Tisch mit Lampe · Das Lampentischchen · fixed · small · front · bedside lamp (0.59) · kind:Möbel, form:eckig, mood:gemütlich
  - Stuhl · Der Stuhl · fixed · medium · side 0° · chair (0.81) · kind:Möbel, form:eckig
  - Hängende Lampe · Die Deckenleuchte · fixed · small · front · no match · kind:Möbel, form:rund · extras: `{"box":[421,1,526,137]}`
- `google/gemini-3.8-flash`:
  - Mädchen mit Zöpfen · Mädchen · actor · medium · front · girl (0.85) · kind:person, kind:kind, form:aufrecht, mood:erstaunt, mood:neugierig, character:aufgeweckt, character:fröhlich, pose:stehend
  - großer Schrank · Kleiderschrank · fixed · large · front · wardrobe (0.69) · kind:furniture, kind:schrank, form:eckig, form:rechteckig, mood:ruhig, pose:stehend
  - Bett mit Kleiderständer · Bett · fixed · large · front · clothes rack (0.52) · kind:furniture, kind:bett, form:eckig, mood:gemütlich, pose:stehend
  - Bild auf Staffelei · Staffelei · movable · medium · front · TV (0.93) · kind:toy, kind:bild, form:eckig, mood:kreativ, pose:stehend
  - schwarzer Stuhl · Stuhl · movable · medium · side 180° · chair (0.83) · kind:furniture, kind:stuhl, form:eckig, mood:ruhig, pose:stehend
  - Deckenlampe · Lampe · fixed · small · front · ceiling lamp (0.92) · kind:furniture, kind:lampe, form:halbrund, mood:hell, pose:hängend
  - Nachttisch mit Tischlampe · Nachttisch · fixed · small · front · bedside lamp (0.59) · kind:furniture, kind:lampe, form:eckig, mood:gemütlich, pose:stehend
- `anthropic/claude-haiku-5.5`:
  - Mädchen mit Zöpfen · Lena · actor · medium · front · girl (0.89) · kind:Person, kind:Mädchen, form:lang, mood:fröhlich, character:neugierig, pose:stehend
  - Bett mit Kissen · das Bett · fixed · large · side 0° · bed (0.94) · kind:Möbel, kind:Bett, form:eckig, mood:ruhig
  - Hängelampe · die Lampe · fixed · small · none · ceiling lamp (0.93) · kind:Lampe, form:rund, mood:hell, pose:hängend
  - Fenster mit roten Vorhängen · das Fenster · fixed · large · front · window left (0.79) · kind:Gebäude, kind:Fenster, form:eckig, mood:freundlich
  - zweites Fenster mit Vorhängen · – · fixed · large · front · window right (0.75) · kind:Gebäude, kind:Fenster, form:eckig, mood:freundlich
  - großer Schrank mit Knöpfen · der Schrank · fixed · huge · front · wardrobe (0.67) · kind:Möbel, kind:Schrank, form:eckig, mood:ruhig
  - Stuhl · der Stuhl · movable · medium · side 180° · chair (0.88) · kind:Möbel, kind:Stuhl, form:eckig
  - schwarze Kiste · die Kiste · movable · small · front · box on the floor (0.85) · kind:Gegenstand, form:eckig, pose:liegend
  - Bildschirm auf Ständer · der Bildschirm · fixed · medium · front · TV (0.91) · kind:Gerät, kind:Bildschirm, form:eckig, pose:stehend
  - kleine Nachttischlampe · die Nachttischlampe · fixed · small · front · bedside lamp (0.52) · kind:Lampe, form:rund, mood:hell, pose:stehend
- `meta/muse-ember-1.1:free`:
  - Mädchen mit zwei Zöpfen · das Mädchen · actor · medium · front · girl (0.91) · kind:Person, kind:Mädchen, form:schmal, mood:überrascht, pose:stehend
  - Deckenlampe mit Kabel · die Deckenlampe · fixed · medium · front · ceiling lamp (0.98) · kind:Lampe, form:halbrund, form:lang, mood:hell, pose:hängend
  - Fenster mit roten Vorhängen · das linke Fenster · fixed · medium · front · window left (0.82) · kind:Fenster, form:quadratisch, mood:ruhig
  - kleines Fenster mit Vorhängen · das rechte Fenster · fixed · medium · front · window right (0.87) · kind:Fenster, form:quadratisch, mood:ruhig
  - Tafel auf einem Ständer · die Tafel · fixed · medium · front · TV (1.00) · kind:Tafel, form:rechteckig, mood:ruhig
  - Bett mit Kleiderstange · das Bett · fixed · large · front · clothes rack (0.52) · kind:Möbel, kind:Bett, form:lang, form:rechteckig, mood:ruhig
  - Kommode mit Schubladen · die Kommode · fixed · large · front · wardrobe (0.65) · kind:Möbel, kind:Kommode, form:rechteckig, form:hoch, mood:ruhig
  - schwarzer Stuhl · der Stuhl · fixed · medium · side 0° · chair (0.87) · kind:Möbel, kind:Stuhl, form:eckig, mood:ruhig
  - Nachttisch mit Lampe · der Nachttisch · fixed · medium · front · bedside lamp (0.58) · kind:Möbel, kind:Nachttisch, form:rechteckig, mood:ruhig
  - Tür am linken Rand · die Tür · fixed · large · front · door (0.75) · kind:Tür, form:rechteckig, form:lang, mood:ruhig
  - kleine schwarze Kiste · die kleine Kiste · movable · small · front · box on the floor (0.94) · kind:Kiste, form:rechteckig, mood:ruhig
  - Flasche in der Hand · die Flasche · movable · tiny · side 0° · no match · kind:Flasche, form:lang

