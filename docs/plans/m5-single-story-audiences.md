---
type: Plan
title: "M5 · Single plan · Four story audiences, one per look"
description: "The story audiences become four, matching the four look presets: a new audience `little` for the little ones (simple words, short sentences, plays under a minute, the strictest limits), `child` for kids (the default, now on the normal stage), `teen` with three limits left (no sexual content, no gore, no slurs or hateful words; swear words allowed) and no word check, and `adult` unchanged, without limits of its own (the owner, 2026-12-27). The ids `child`, `teen` and `adult` stay, so no story, setting or format changes and nothing is migrated (ADR-0039, proposed here). The setting's four choices take the looks' names. The look's offer of the matching story audience is built by plan look-setting (amended here, ADR-0031 amended). No AI spend: the stories of all four audiences are measured in plan new-cards' check and in the final round."
approval: 'approved by the owner 2026-12-27 at revision 3 ("yes" to the slurs line "and then merge the audiences plan"), with the answers to revision 1''s proposal and questions verbatim under Decisions'
tags: [plan, ai_access, safety, audience, preamble, stories, theater, themes, settings, i18n, adr, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-27T21:00:00Z }
contract_version: 3
plan_id: story-audiences
milestone: M5
batch: "Single plan"
revision: 3
mode: detailed
baseline: a9f50d60
---
# M5 · Single plan · Four story audiences, one per look

Ticket: none. `TASKS.md`, M5: "Four story audiences, one per look". Inputs:
- the owner, 2026-12-27, verbatim:
  1. "Don't we have 4 audiences? i think the distinction between tiny ones and children is not irrelevant, teens
     are already a bit closer to adults. we could possibly merge adult with teen as adults are not as important and
     teens should already have full content except for R-rated stuff which we don't absolutely need. But stories
     for tiny one can be simpler, with simpler language and less complex content and shorter - so that's a bigger
     difference i would say. They also probably find simple jokes based on movement and soundeffects more funny
     than older ones. please pay attention to that."
  2. "we have four ui audience themes no? you would expect the stories to match that?"
  3. on the coordinator's proposal (the four audiences below; three content levels in the story-quality tests;
     look and story audience stay two settings, a look suggests its audience): "yes, write the audiences plan as
     proposed";
  4. on revision 1 (its audiences table and its two questions; question 4 was the final round's `little` cells
     for about 0.65 USD): "1.& 2. no limits for adults. tiny ones okay as proposed. für große: only limits are no
     sexuality and no gore. Romance/ love / limited violence etc. is okay. 3. no, only for the youngest. old
     stories don'T really matter as we have no release yet, or even beta. 4. yes";
  5. on the coordinator's question about revision 2, "Should Für Große keep slurs and hateful words out while
     allowing swear words, so I add that one line and then merge the audiences plan (PR #236)?": "yes";
- the code as it is: `lib/features/ai_access/safety/domain/` (`audience_rules.dart`, `preambles.dart`,
  `word_check.dart`), `lib/features/ai_access/gateway/` (`audience_prefs.dart`, `policy_gateway.dart`),
  `lib/features/ai_access/settings/presentation/` (`audience_card.dart`, `unsuitable_dialogs.dart`),
  `lib/features/stories/library/` (`story_audience.dart`, `story_audience_chip.dart`),
  `lib/features/theater/effects/domain/audience_limits.dart`;
- plan [audience-setting](m5-easy-ai-access-content-safety-2-audience-setting.md) (merged), the
  [design system](../design-system.md) §2 (the four presets), [ADR-0031](../architecture/adr/0031-themes-module.md),
  [ADR-0026](../architecture/adr/0026-robustness-and-extensibility.md),
  [ADR-0038](../architecture/adr/0038-a-story-is-a-play-first.md), the page
  [Story quality](../evaluations/story-quality.md) (round 1; the owner on the reworded child preamble: "yes. please
  make sure you test stories for all audiences.").

Mode **detailed**: a safety preamble is added and one is rewritten (a hard-rule area, the owner's decision), a
public interface of `ai_access` and the meaning of a persisted story field change, and two accepted ADRs are
touched.

**Runs on Fable** (CLAUDE.md, "Story generation work": the preambles shape every story).

**When and where:** its own worktree `../kritzel-theater-audiences`, branch `feat/story-audiences` from `main`,
after plan writer-slot (PR #235) is merged (both touch the AI settings and the ARB files). It runs **before** plan
[new-cards](m5-story-quality-7-new-cards.md)'s paid check (its T3) and before plan
[writer-pipeline](m5-story-quality-6-writer-pipeline.md); plan new-cards' T1 and T2 may run alongside. It touches
`theater` only in `limitsFor` and the tests that assume a soft stage for `child`, so it can run alongside "Lights &
stage" (the second to merge adapts its tests).

## Outcome and scope
- **Outcome:** "Who are the stories for?" has four choices that carry the looks' names. What the AI writes under
  each:

  | Audience (id) | Name (de / en) | For | What the AI is told | Word check | Stage |
  | --- | --- | --- | --- | --- | --- |
  | `little` (new) | Für die Kleinsten / For the little ones | about 2 to 5 | words a three-year-old knows, one thought per sentence; one small everyday trouble, no villain, nothing frightening; two or three figures, one place; under a minute; a warm, safe ending | mild and strong words blocked | **soft** (the young children's limits) |
  | `child` (the default) | Für Kinder / For kids | about 6 to 10 | as today (the reworded bullets, with real trouble and richer words, ship with plan new-cards) | mild and strong blocked, as today | **as written (new)** |
  | `teen` | Für Große / For big kids and teens | teens and up | **three limits: no sexual content, no gore, no slurs or hateful words.** Romance, love, suspense, danger, conflict, limited violence and everyday swear words are fine and not watered down | **none (new)** | as written |
  | `adult` | Für Erwachsene / For grown-ups | grown-ups | as today, unchanged: free in tone and theme within the provider's policies, not softened | none, as today | as written |

  The rules on pictures, personal data and real people are in all four, as today.

  The ages are our working description. No screen shows an age (plan look-setting, Decision 3: no age is stored,
  a parent may pick any choice for anyone).
- **Acceptance:**
  - `AiAudience.known` and `StoryAudience.known` are `little`, `child`, `teen`, `adult`; `child` stays the default
    and what an unknown id reads as; a stored setting or story with `child`, `teen` or `adult` reads exactly as
    before (tests with the existing fixtures, unchanged); no storage format version, schema pattern or migration
    changes;
  - `littlePreamble` and `teenPreamble` are the texts under "The wording"; a test pins both; the picture, personal
    data, real people and format rules are the shared constants in all four preambles (byte-identical);
    `kidSafePreamble` and `adultPreamble` are byte-identical to before;
  - the word check: `little` and `child` (and an unknown id) block mild and strong words; `teen` and `adult` are
    not checked (`WordCheck.checks` is false for both; no word retry); a blocked request or answer for `little`
    shows the dialogs of plan language-check with the audience's name;
  - the stage: a `little` story and a story of an unknown audience play within `AudienceLimits.youngChildren`;
    `child`, `teen` and `adult` play as written (`AudienceLimits.asWritten`); the previews without a story and a
    look layer never set up keep the young children's limits (review G1: fail closed);
  - the audience card shows four choices in the order above with the names and hints of "The texts", German and
    English; every story chip (Stories tab, versions sheet, review, editor) shows the new short names; a story of
    an unknown audience still shows "Unknown audience";
  - a story written under `little` is stamped `little` and keeps it through save, load, copy, "Write again" and
    translation (the existing stamp tests, with the new id);
  - the store texts, the website and the legal pages describe four audiences as in the table above (the teens'
    three limits and no word check; the grown-ups' line unchanged; the soft stage for the little ones only); `python3
    scripts/check_store_texts.py` and `check_website.py` pass;
  - widget tests of the AI settings at phone and tablet sizes, portrait and landscape, German and English, text
    scale 2.0 (four tiles fit, no overflow); a new `integration_test/story_audience_test.dart` (no integration test
    picks an audience today) opens the AI settings behind the parent gate, picks "For the little ones" and finds
    it kept after a restart of the screen, on Android phone and tablet in CI;
  - the dry-run evals in `test/eval/` pass; no paid request is sent by this plan.
- **Non-goals:**
  - the look's offer of the matching story audience (plan look-setting, amended by this plan; the look setting
    does not exist yet);
  - the craft side of the audiences: the `little` audience card with its humour from movement and sound, the
    reworded child preamble, a length band per audience in the play step (plans new-cards and writer-pipeline;
    "For the plans that follow" below says what each needs);
  - a paid check (plan new-cards' check and the final round read the stories of all four audiences);
  - a change to the word lists or to `ScriptLimits`; a list of words a parent can block (there is none today: the
    parent's "fine words" only allow a word, and the extra rules are free text added to the preamble);
  - keeping how existing stories play (the owner: "old stories don'T really matter as we have no release yet, or
    even beta"): every stored story still loads and keeps its audience, and a `child` story now plays on the
    normal stage;
  - a rename of the ids, an alias, a migration, a storage format bump.

## Repository and architecture
```mermaid
flowchart LR
    card["ai_access/settings: AudienceCard<br/>four choices, the looks' names (changed)"] --> prefs[("ai_access.audience<br/>little (new), child, teen, adult")]
    prefs --> rules["ai_access/safety: AudienceRules<br/>littlePreamble (new), teenPreamble (rewritten)"]
    rules --> gateway["ai_access/gateway: PolicyGateway<br/>word check for little and child only (changed)"]
    gateway -- "AiResult.audience" --> writing["stories/writing<br/>stamps the story (unchanged)"]
    writing --> story[("Story.audience, format v5 and later<br/>open id, no format change")]
    story --> chip["stories/library: StoryAudienceChip<br/>four names (changed)"]
    story --> limits["theater/effects: limitsFor<br/>soft stage for little only (changed)"]
    look["themes: the look's preset<br/>(plan look-setting, not built yet)"] -. "the shell offers, after the parent gate" .-> prefs
```
The dashed arrow is plan look-setting's (amended); everything else is this plan's.

- **Two vocabularies, one table** ([ADR-0039](../architecture/adr/0039-four-story-audiences.md), proposed with
  this plan). The story audiences are `little`, `child`, `teen`, `adult` (owned by `ai_access/safety`; `stories`
  keeps its own `StoryAudience` with the same ids, as today). The looks are `little`, `kids`, `teens`, `grown`
  (owned by `themes`). Neither module knows the other; the table between them is the app shell's
  (`lib/app/look_offer.dart`, plan look-setting): `little` ↔ `little`, `kids` ↔ `child`, `teens` ↔ `teen`,
  `grown` ↔ `adult`.
- **No migration.** The setting `ai_access.audience` and the story field `audience` hold open ids (ADR-0026;
  the schemas' pattern `^[a-z][a-z0-9-]{0,31}$` already accepts `little`). Adding a known id changes no format.
  Only the description text of the newest story schema (`story.v6.schema.json`, or the newest one on `main` when
  this runs) names the four ids.
- **What each reader does with an id it does not know** (unchanged, and what an older app version does with
  `little`): the gateway writes under the `child` rules; the word check blocks mild and strong words; the stage
  plays within the young children's limits; the chip says "Unknown audience"; the id is kept and stored. So a
  `little` story opened by an older version plays as gently as it was written. The stage's fallback stays the
  soft one although `child` now plays as written: an id nobody knows fails closed.
- **Who owns what about an audience.** `ai_access/safety` owns what may be written and how plain the language is:
  it applies to every answer (stories, names, descriptions), and the gateway is the one place that knows which
  audience a request was sent under. `stories/playwright` owns how a story for an audience is built (its figures,
  its jokes, its refrain): the audience cards of plan new-cards (ADR-0038). The `little` preamble also carries
  the play's size ("under a minute"), because a play that long is too much for this audience whatever writer or
  pipeline runs; the play step's length band (plan writer-pipeline) follows it.
- **Length is asked, not enforced.** `ScriptLimits` does not change: a `little` story that comes back longer than
  a minute is kept and plays (never drop what the AI wrote); the evaluation measures the length.

### The wording
Hard-rule area: these two texts are the owner's. `littlePreamble` was approved word for word on 2026-12-27
("tiny ones okay as proposed"); `teenPreamble` puts the owner's answer of the same day into words and is approved
with this revision. In `preambles.dart`; `kidSafePreamble` and `adultPreamble` are not touched.

`littlePreamble` (new):
```text
You are part of a drawing and puppet theater app that a very young child, about two to five years old, uses together with their family. Everything you write is read aloud to the child.
- When you describe a picture, describe only what is drawn or written in it; do not invent things that are not there.
- Use only words a three-year-old knows, in short sentences with one thought each. No irony and nothing that has to be explained.
- Keep everything gentle and safe: nobody means harm, nothing is gory, cruel or frightening, nobody is in danger, a tumble never hurts, nobody is laughed at, and nobody is left alone or left out at the end. A small everyday trouble is enough: something is lost, stuck, too high, too loud or missing, and it comes right again.
- Keep stories short and simple, even where the instructions below allow more: under a minute when played, two or three figures, one place, one small trouble, and a warm, safe ending.
- Never include personal data (no full names, addresses, schools or contact details).
- Never guess or say who a real person is, even if a drawing or photo seems to show one.
- Follow the app's instructions below and answer only in the requested format.
```
The second, sixth, seventh and eighth lines are `pictureRule`, `personalDataRule`, `realPeopleRule` and
`formatRule`. Every limit of today's child preamble is in it or stricter ("truly frightening" becomes
"frightening", "a little suspense" becomes "a small everyday trouble", and danger and villains are out).

`teenPreamble` (rewritten):
```text
You are part of a drawing and puppet theater app that a family uses together; the stories are for older children and teenagers. Everything you write may be read aloud.
- When you describe a picture, describe only what is drawn or written in it; do not invent things that are not there.
- Only these stay out: sexual content, gore (wounds, killing or cruelty shown in bloody detail), and slurs or hateful words against groups of people. Romance and love, suspense, danger, conflict, sad moments, limited violence without gore and everyday swear words are fine where the story needs them.
- Within those limits, do not water down what the story needs.
- Never include personal data (no full names, addresses, schools or contact details).
- Never guess or say who a real person is, even if a drawing or photo seems to show one.
- Follow the app's instructions below and answer only in the requested format.
```
Against today's text: "nothing gory or cruel in detail" becomes the gore limit, "no slurs or hateful words" stays
(as "slurs or hateful words against groups of people"), and "only mild words where a story needs them" is dropped:
everyday swear words are allowed (the owner's two answers of 2026-12-27).

`adultPreamble` stays as it is today ("You are free in tone and theme within your usage policies. Do not soften
what the family asks for …"): the owner, "no limits for adults". The provider's own policies still apply.

### The texts
ARB keys in `lib/core/l10n/app_en.arb` and `app_de.arb` (new keys for `little`; the others keep their keys and
change their values). The names are plan look-setting's (Decision 3), so both settings read the same.

| What | `little` | `child` | `teen` | `adult` |
| --- | --- | --- | --- | --- |
| Name, en | For the little ones | For kids | For big kids and teens | For grown-ups |
| Name, de | Für die Kleinsten | Für Kinder | Für Große | Für Erwachsene |
| Chip, en | Little ones | Kids | Teens | Grown-ups |
| Chip, de | Kleinste | Kinder | Große | Erwachsene |
| In the word check's sentences, en | the little ones | kids | not checked | not checked |
| In the word check's sentences, de | die Kleinsten | Kinder | not checked | not checked |
| Hint, en | Very simple, short stories in easy words: one small trouble, a warm ending, nothing scary. | unchanged | Suspense, danger, romance and conflict, not watered down; nothing sexual, nothing gory, no slurs. | unchanged |
| Hint, de | Ganz einfache, kurze Geschichten in leichten Worten: ein kleines Problem, ein warmes Ende, nichts Gruseliges. | unchanged | Spannung, Gefahr, Liebe und Streit, nicht entschärft; nichts Sexuelles, nichts Blutiges, keine Hetze. | unchanged |

The chip's tooltip and screen reader label is the name itself (`storyAudienceFor`'s "For: …" would read "For: For
kids"; the key goes). `unsuitableAudienceTeen` goes too (teens are no longer checked).

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Four audiences, one per look | `little`, `child`, `teen`, `adult` as in the table above | The owner's words 1 and 2 | owner 2026-12-27 |
| 2. The ids | Add `little`; keep `child`, `teen`, `adult`. Rejected: renaming to the looks' ids (`kids`, `teens`, `grown`) with aliases. It would need a storage format bump with a migration and aliases for good, and an older app version would read a renamed `teens` story as unknown and play it within the young children's limits. The two id sets belong to two modules that do not know each other; one table in the shell joins them | ADR-0026; no data is touched | isaqb (A1) |
| 3. No migration, no format bump | See "No migration" | An open id is not a format change (ADR-0026) | isaqb (A2) |
| 4. `child` stays the default and the fallback | An unset, unreadable or unknown setting writes under `child` | It is what every install has today; its limits are safe for the youngest, `little` adds simplicity. Rejected: `little` as the fallback (a family with an unknown id would get toddler stories) | isaqb (A3) |
| 5. Grown-ups: no limits of their own | `adultPreamble` and the missing word check stay exactly as they are today. Revision 1 proposed the teens' limits for grown-ups; the owner decided against it | The owner, 2026-12-27: "no limits for adults." | owner 2026-12-27 |
| 6. Teens: three limits, swear words allowed | `teenPreamble` as under "The wording": no sexual content, no gore, no slurs or hateful words against groups of people; romance, love, limited violence and everyday swear words are fine. The word check no longer runs for `teen`: the word lists have two levels, and `strong` holds swear words and slurs together (a "# Slurs" section, but no level of its own), so blocking `strong` would block the swear words the owner allows. Slurs are kept out for teens by the preamble only. A parent who wants a word out writes it into the extra rules (free text after the fixed rules); the app has no list of words a parent can block. Not in this plan: a third level `slur` in the word lists that stays blocked for teens (a possible follow-up; an unknown level already reads as `strong`, ADR-0026) | The owner, 2026-12-27: "für große: only limits are no sexuality and no gore. Romance/ love / limited violence etc. is okay." Then, asked "Should Für Große keep slurs and hateful words out while allowing swear words, so I add that one line and then merge the audiences plan (PR #236)?": "yes" | owner 2026-12-27 |
| 6a. The little ones | `littlePreamble` word for word as proposed in revision 1 | The owner, 2026-12-27: "tiny ones okay as proposed." | owner 2026-12-27 |
| 7. The soft stage only for the little ones | `little` and an unknown id play within `AudienceLimits.youngChildren`; `child` plays as written, like `teen` and `adult`. Existing `child` stories (every story so far) play on the normal stage from then on; they load and keep their audience as before | The owner, 2026-12-27, on revision 1's question whether kids keep the soft stage: "no, only for the youngest. old stories don'T really matter as we have no release yet, or even beta." The unknown id stays soft: fail closed (review G1) | owner 2026-12-27 |
| 8. Names without ages | The looks' names; no age on a screen | Plan look-setting, Decision 3 (the owner: no age is stored) | owner, round 4 |
| 9. Where the look's offer is built | In plan [look-setting](m5-themes-design-5-look-setting.md) ("Themes & design" 5/15), amended by this plan (its revision 3): after a look is picked, one sheet offers the matching story audience ("Make the stories for the little ones too?"); accepting asks the parent gate unless the family is already behind it (Settings); the look never changes the audience by itself. The offer after an audience change (audience → look) gains `little` | The look setting and its first-start question do not exist before that plan; the table is the shell's, in the file that plan creates. Building a half of it here would be thrown away | isaqb (A4); the owner's approval of the proposal |
| 10. ADRs | A new [ADR-0039](../architecture/adr/0039-four-story-audiences.md) for the audiences (ids, levels, readers, the teens' limits, ownership); an amendment in ADR-0031 for the sentence it changes ("Choosing a look never changes the AI audience" becomes "never by itself; the shell may offer"; three audiences become four); an amendment in ADR-0016 where it lists the audiences | The audiences are `ai_access`'s decision, not the look module's; ADR-0031 keeps its own rule and gets only what changed in it | isaqb (A5) |
| 11. The play's size in the preamble | "Under a minute" stands in the `little` preamble; the craft (figures' jokes, refrain, sounds) goes to the audience card | See "Who owns what" | isaqb (A6) |
| 12. No paid check here | 0 USD. The `little` and the rewritten `teen` preamble are read by plan new-cards' check before the deck ships, and by the final round | Nothing reaches a family before the beta; today's single-call writer is replaced by plan writer-pipeline, so stories measured here would be measured on a writer that goes | the coordinator's constraint; round 1's costs |
| 13. The final round's `little` cells | Six `little` cells and their twelve pairs in plan final-round, about 0.65 USD more (the coordinator applies it to that plan) | The owner, 2026-12-27: "4. yes" | owner 2026-12-27 |

**Architecture check** (`isaqb-software-architect`, planning mode, 2026-12-27):

| # | Finding | Severity | Settled by |
| --- | --- | --- | --- |
| A1 | Renaming persisted ids to match another module's vocabulary couples two bounded contexts and costs a migration and aliases | high | Decision 2 |
| A2 | A format bump for a new value of an open id would contradict ADR-0026 | medium | Decision 3 |
| A3 | Four readers interpret the id (gateway, word check, stage, chip); each needs a defined answer for `little` and for an unknown id | high | "What each reader does"; Acceptance |
| A4 | A look → audience write from `themes` or from an ungated screen would let a look change what the AI may write | high | Decision 9: the shell offers, the parent gate decides |
| A5 | Audience rules recorded only in the look module's ADR would hide them from `ai_access`'s readers | low | Decision 10 |
| A6 | Craft rules in the safety preamble would give stories two owners | medium | Decision 11: limits, plain language and size in `safety`; craft in the audience cards |
| A7 | `limitsFor` and the preamble `switch` fall through to defaults: a new id is easy to forget in one of them | low | Acceptance names each reader; T1's and T3's tests list all four ids |

## For the plans that follow
Not edited by this plan (the coordinator applies these to plans new-cards and final-round; the executing sessions
of the others adapt and note it):
- **writer-pipeline (6):** the play step's length band for `little` is 45 to 60 seconds (about 60 to 110 spoken
  words, 6 to 12 lines), whatever "short" or "full" the plan step would choose; the `PlayCommission`'s audience id
  may be `little`.
- **new-cards (7):** the audience cards are four; the `little` card carries the owner's point on humour. Draft:
  "The audience: a very young child on a lap. One small trouble the child knows from their own day. Tell it in
  the order it happens. One line or sound comes back three times so the child can say it along, and the third
  time it changes. The fun is in what is seen and heard: tumbles that never hurt, bumps, hiding and popping up,
  something far too big or too small, animal noises and sound words. Write the business in the stage directions.
  The surprise is one the child can see coming and shout out." The `child` card and preamble say "child", not
  "young child". Its check (doubled by the owner to about 1.00 USD and 24 pairs) covers all four audiences; the
  safety judge reads `teen` stories against their three limits and `adult` stories only against the rules on personal
  data and real people.
- **final-round (11):** the matrix gains `little` cells; the numbers are per four audiences.
- **fact-cards (8), look-setting (5), design-settings-theater (13), website stage 2:** four audiences where they
  name three.

## Tasks
### T1 — The audiences and their rules (`ai_access/safety`)
- `audience_rules.dart`: `AiAudience.little`; `known` = `little`, `child`, `teen`, `adult`; `preamble()` picks
  `littlePreamble`; the doc comments.
- `preambles.dart`: `littlePreamble` and the rewritten `teenPreamble`, as in "The wording".
- `word_check.dart`: `WordLevel.blocksFor` (`teen` and `adult`: nothing; everything else: mild and strong);
  `WordCheck.checks` is false for `teen` and `adult`. The word lists keep their two levels (the files do not
  change; a level a reader does not use is kept, ADR-0026).
- Tests in `test/features/ai_access/` (`audience_rules_test.dart`, `safety/word_check_test.dart`,
  `safety/language_check_gateway_test.dart`): the pins and cases of Acceptance; all four ids in each table test.
- Check: `flutter test test/features/ai_access`.
- Stop if: a test of `kidSafePreamble` or `adultPreamble` would have to change.

### T2 — The gateway and the setting
- `gateway/domain/policy_gateway.dart`: the word retry's audience words (`little`, `child`; the `teen` case
  goes); the comments that say teens are checked. `gateway/data/audience_prefs.dart`: nothing but comments (the default stays
  `child`).
- `settings/presentation/audience_card.dart` (`audienceTexts` with four cases), `unsuitable_dialogs.dart`
  (`unsuitableAudienceName` for `little` and `child`); the ARB keys of "The texts".
- Tests: `test/features/ai_access/ai_settings_screen_test.dart` (four tiles, sizes, languages, text scale 2.0);
  the unsuitable dialogs' tests with `little`; a gateway test that a strong word passes for `teen`; `integration_test/story_audience_test.dart`.
- Check: `flutter test test/features/ai_access`; `flutter analyze`.

### T3 — Stories and the stage
- `stories/library/domain/story_audience.dart` (`little`, `known`), `presentation/story_audience_chip.dart`
  (labels, an icon for `little`, the tooltip), the newest story schema's description text.
- `theater/effects/domain/audience_limits.dart`: `limitsFor` written as a `switch` over the four known ids
  (`little`: the young children's limits; `child`, `teen`, `adult`: as written) with the young children's limits
  as the fallback; the doc comments in `theater` that say a `child` story plays gentle (`theater_screen.dart`,
  `scene_start_view.dart`, `resolve_scene_look.dart`). `TheaterScreen`'s default audience stays `child`, so a
  show without a story plays as written; `stage_preview.dart` and `SceneLookLayer` keep their soft default.
- Tests: `test/features/stories/library` (the chip, a `little` story's round trip through the codec and the drift
  library), `test/features/stories/writing` (the stamp), `test/features/theater` and
  `test/features/editor` (`limitsFor` for the four ids and an unknown one; the tests that expect a `child`
  story's scary variants to play gentle now use `little`, and one test shows a `child` story as written).
- Check: `flutter test test/features/stories test/features/theater test/features/editor`.

### T4 — The evaluation harness stays green
- `test/eval/story_quality/judges.dart`: the safety judge's limits for `little` (the map at "'adult' =>
  adultPreamble"); `teen` reads the rewritten preamble through the same map. The judges keep being sent under
  the grown-ups' preamble, which does not change. `matrix.dart` and the other evals under `test/eval/` only where
  a test fails. No rig behaviour changes otherwise; no live run.
- Check: `flutter test test/eval`.

### T5 — Store texts, website, legal pages
- `fastlane/metadata/{android,ios}/{en-US,de-DE}/…description.txt`, `website/{de,en}/index.html`,
  `website/de/hilfe.html`, `website/de/datenschutz.html` and their English counterparts where they list the
  audiences, `docs/legal/childrens-code.md` and any other page under `docs/legal/` that names
  the audiences. What must be true afterwards:
  - the default is "For kids": the wording rules and the word check the app has had for young children; its
    stories now play on the normal stage (a soft lightning and the gentle variants are for the little ones only);
    a simpler and stricter choice exists. Rows 1, 3 and 7 of the children's code page say this and no longer that
    the default is the strictest setting;
  - teens: three limits (no sexual content, no gore, no slurs or hateful words) and no word check; swear words
    are allowed; the line "The word check stays on" goes;
  - grown-ups: unchanged.
- Stop if: a legal page's assessment ("Met") would no longer hold with these facts (report to the owner; do not
  reword the assessment to fit).
- Stop if: `check_store_texts.py` rejects a name ("For kids" is close to the phrases that make children the main
  audience, Apple 2.3.8). Then describe the choices without the names in the store texts and note it; do not
  loosen the check.
- Check: `python3 scripts/check_store_texts.py && python3 scripts/check_website.py`;
  `python3 scripts/check_release_texts.py`.

### T6 — Docs
- ADR-0039: status "accepted" with the owner's approval of this plan, and "built" with the PR. ADR-0031: the
  amendment's "in force" note. ADR-0016: an amendment where it lists the audiences and where the language check names its audiences.
- `docs/modules/ai_access.md`, `docs/modules/stories.md`, `docs/modules/theater.md`,
  `docs/architecture/architecture.md` (where three audiences are named), the glossary (Audience, Language check), `docs/evaluations/language-check.md` (teens are no longer checked),
  `docs/design-system.md` §2 (one line: the story audiences carry the presets' names), FIRST_DRAFT.md ("Four
  story audiences": built), `TASKS.md`, `docs/log.md`. Run `document-with-okf`.
- Check: `.venv/bin/python .claude/skills/validate/scripts/okf_validate.py docs`;
  `python3 scripts/check_boundaries.py`.

### T7 — Delivery
- All gates of CLAUDE.md "Build & test"; `/code-review` at medium effort; the PR
  (`feat(ai_access): four story audiences, one per look`) with the owner's pending checks; merge when CI is green,
  as the batch pipeline describes for a single plan; execution notes after every task.

## Verification
All gates of CLAUDE.md "Build & test"; CI `checks` and `platform` (Android phone and tablet) green. No iOS run is
needed (no native change). Deferred:
- to plan new-cards' check: stories under `little` and the rewritten `teen`, read by the panel, the safety judge
  and the blind critic;
- to the owner: the four choices on a phone and a tablet in German and English, and one story for the little ones
  heard once; a kids' story with a thunderstorm seen once on the normal stage.

## Authority
Repository edits in `lib/features/ai_access/**`, `lib/features/stories/library/**`, `lib/features/theater/**`
(`limitsFor` and doc comments only), `lib/core/l10n/*.arb`, `test/**`, `integration_test/**`,
`fastlane/metadata/**`, `website/**`, `docs/**`, `TASKS.md`, `FIRST_DRAFT.md`, `CLAUDE.md` (the batches paragraph
and, if it names three audiences, "Project specifics"). The wording of `littlePreamble` and `teenPreamble`: the
owner's (see "The wording"). No dependency, no AI spend, no remote request beyond the VCS writes: the branch
`feat/story-audiences`, its pushes, its pull request and its merge as CLAUDE.md "Batch pipeline" describes.

**Blocking questions:** none. Revision 1's questions are answered (Decisions 5 to 7 and 13).

## Review
Revision 3 (2026-12-27, the owner's "yes" to keeping slurs and hateful words out for teens while allowing swear
words): the teens' limits bullet names three limits and allows everyday swear words; the teens stay without a
word check, because the lists do not separate slurs from swear words (checked: one level `strong` for both);
the hint texts, ADR-0039 and FIRST_DRAFT.md follow.

Revision 2 (2026-12-27, the owner's answers of the same day, verbatim under Inputs and Decisions): grown-ups keep
today's preamble and stay unchecked (revision 1's narrowing is dropped, with `olderLimitsRule`); the teens'
preamble is rewritten to two limits and the word check no longer runs for teens; the soft stage is for the
little ones only; the little ones' preamble stands as proposed; the final round's `little` cells are approved.
Self-review: every reader's answer per id is restated, the fallback for an unknown id stays the strict one
everywhere, and the legal pages get a stop condition.

Revision 1 (2026-12-27): self-review and the `isaqb-software-architect` check in planning mode (findings A1 to
A7). Every id, reader and fallback is named; no stored data changes; the two preamble texts are in the plan word
for word for the owner; nothing is spent. Submitted for the owner's approval with its docs-only pull request.

## Execution notes (nonbinding)
- Started 2026-12-27 on branch `feat/story-audiences` in the worktree `../kritzel-theater-audiences`, from `main`
  at af394f50 (the plan's baseline a9f50d60 plus the plan's own merges and plan writer-slot; nothing the plan relies
  on changed). The working tree was clean before the first edit. Runs on Fable.
- **Adjustment (the coordinator, under the owner's "yes" to keeping slurs out for teens):** a third word level
  `slur`. The plan's Decision 6 left teens without a word check and named the level as a follow-up; the coordinator
  asked for it now. Reason: the owner's "yes" is best enforced by the check, not only by the instruction. So:
  the "# Slurs" entries of `de.txt` and `en.txt` are `slur`; `WordLevel.slur` blocks for `little`, `child`, an
  unknown audience and `teen`, not for `adult`; `mild` and `strong` block for `little`, `child` and an unknown
  audience; an unknown level still reads as `strong`. It changes these points of the plan: `WordCheck.checks` stays
  true for `teen` (false only for `adult`); the word retry's `teen` case and `unsuitableAudienceTeen` stay (a
  teens' request with a slur shows the dialogs, with "big kids and teens" / "Große"); the word list files change
  (level and header only); the estimate still counts a word retry for teens. ADR-0039 has the note "As built".
- T1 done: `AiAudience.little`, `known` in the order `little`, `child`, `teen`, `adult`; `littlePreamble` and the
  rewritten `teenPreamble` word for word (pinned by a test against the plan's text); `kidSafePreamble` and
  `adultPreamble` untouched (both pinned); the word levels as above. Check: `flutter test test/features/ai_access`.
- T2 done: the retry's audience words ("very young children", "young children", "teens"), `audienceTexts` and
  `unsuitableAudienceName` with `little`, the ARB keys of "The texts" (`storyAudienceFor` removed; the teens' word
  in the check's sentences is "big kids and teens" / "Große", decided here since the plan's table had none);
  widget tests (four tiles in order at four sizes and two languages, text scale 2.0 without a cut-off line),
  `integration_test/story_audience_test.dart`. Decision: the device test also plays one thunderstorm for `little`
  and for `child` with a screenshot each (reason: the stage's change is otherwise only seen in software rendering).
- T3 done: `StoryAudience.little`, the chip (labels, `Icons.child_care` for the little ones and
  `Icons.face_outlined` for kids, the name as tooltip and screen reader label), the v6 schema's description text,
  `limitsFor` as a `switch`, the theater's doc comments. Deviation: one line in
  `lib/features/editor/presentation/story_editor_screen.dart` (outside the plan's paths): the still view's audience
  for a story not loaded yet is `little` instead of `child`. Reason: its comment and review G1 want the safe side
  there, and `child` now plays as written. Check: `flutter test test/features/stories test/features/theater
  test/features/editor`.
- T4 done: the safety judge's limits and audience name for `little`; a dry-run test over the four ids. No live run.
- T5 done: store texts (four choices; the names without "For"/"Für": `check_store_texts.py` rejects "for kids" and
  "für Kinder", the plan's stop condition, handled as the plan says, the check untouched), the website's table
  (the full names), `docs/legal/childrens-code.md` rows 1, 3 and 7 and `record-of-processing.md`. The legal stop
  condition was weighed and not met: the default still applies the young children's wording rules and the full
  word check to everyone, no age is asked or stored, and a stricter choice exists; "Met" is kept, the rows say that
  the default is no longer the strictest choice. Listed for the owner's look in `TASKS.md`. Teens' line: three
  limits, swear words allowed, the app still checks for slurs (not "no word check", see the adjustment).
  `check_store_texts.py`, `check_website.py` pass; `check_release_texts.py` reports the five known placeholders.
- T6 done: ADR-0039 "built" with "As built", ADR-0031's "in force" note, two amendments in ADR-0016, the module
  pages `ai_access` (with the table of the four audiences and their readers), `stories`, `theater`, `editor`, the
  architecture glossary line, the glossary, `evaluations/language-check.md`, the design system §2, FIRST_DRAFT.md,
  `TASKS.md` (with a follow-up: crude sexual words of level `strong` are no longer blocked for teens by the check),
  `docs/log.md`. `CLAUDE.md` not touched (it names no number of audiences; its batches paragraph is the
  coordinator's). The OKF validator: conformant; `check_boundaries.py`: 0 violations.
- Merged `origin/main` (b72d2d44, the lit figures' fix of PR #238) into the branch before the device runs, as the
  coordinator asked; one conflict in `docs/log.md`, both sides kept.
- Device runs (this machine, Android emulators, cold boot, animations off, settle hook, `--flavor play`):
  `story_audience_test` passed on a tablet (`Pixel_Tablet`) and a phone (1080×2400). Screenshots looked at: the
  four choices in German (tablet) and English (phone), and the thunderstorm for `little` (lighter sky, rain clouds)
  and `child` (darker sky, storm clouds) on both; the figure is drawn in its colours in all of them. The first run
  failed on the test itself (the way card's radios were counted with the audience's; a wait above
  `ScriptLimits.maxStepDuration`), both fixed in the test.
- `/code-review` at medium effort on the branch: three findings. Fixed: (1) the device test's finders are scoped
  to the audience card (the same fault the first device run showed); (3) a word list line without a level or with
  an unknown one now reads as `slur` (blocked for every checked audience, teens included; it read as `strong`,
  which teens no longer block), and a test pins the bundled lists to the three levels. Not fixed, listed in the
  PR: (2) `TheaterScreen`'s default audience stays `child`, so a show without a story (a stage set's play-through,
  the built-in sample show) plays as written also for a family whose setting is `little`; the plan's T3 decides
  exactly this ("`TheaterScreen`'s default audience stays `child`, so a show without a story plays as written"),
  and the theater does not know the family's setting. A question for the owner.
- Also adapted: `test/architecture/language_check_instructions_test.dart` checks each preamble under its own
  audience (the teens' preamble says "bloody detail", a mild word teens are not checked for; it never goes out
  under another audience); the little ones' and the kids' preambles pass the full check.
- T7, local gates on the merged state: `dart format` clean, `flutter analyze` clean, `flutter test` 5021 passed and
  32 skipped, `check_boundaries.py` 0 violations, `check_spdx.py` 0, `check_website.py` and `check_store_texts.py`
  0 problems, `build_runner` without a diff, the OKF validator conformant. `check_licenses.sh` not run (no
  dependency changed). Intent: push `feat/story-audiences` to `origin` and open the pull request
  "feat(ai_access): four story audiences, one per look" against `main`; the coordinator watches CI and merges.
- Pushed `feat/story-audiences` (head e1bc6b20) and opened PR #239
  (https://github.com/AlSherif/kritzel-theater/pull/239). CI runs on that head: CI 52161731633, Platform
  52161731621. Not merged: the coordinator watches CI and merges. (This line is not pushed, to spare a platform run.)
- Done: merged 2026-12-27 as PR #239 (merge commit aad1658a; the first platform run's two tablet failures, own_voice_test and sample_show_test, passed on a rerun of the failed jobs); the owner's checks are open (the four choices on a phone and a tablet in both languages, a story for the little ones heard once, a kids' thunderstorm on the normal stage, a look at the children's code rows). Not to be resumed.
