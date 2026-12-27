---
type: Plan
title: "M5 · Single plan · Four story audiences, one per look"
description: "The story audiences become four, matching the four look presets: a new audience `little` for the little ones (simple words, short sentences, plays under a minute, the strictest limits), `child` as today for kids (the default), `teen` as today, and `adult` narrowed to the teens' content limits with a grown-up tone (nothing R-rated, the word check on). The ids `child`, `teen` and `adult` stay, so no story, setting or format changes and nothing is migrated (ADR-0039, proposed here). The setting's four choices take the looks' names. The look's offer of the matching story audience is built by plan look-setting (amended here, ADR-0031 amended). No AI spend: the stories of all four audiences are measured in plan new-cards' check and in the final round."
tags: [plan, ai_access, safety, audience, preamble, stories, theater, themes, settings, i18n, adr, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-27T21:00:00Z }
contract_version: 3
plan_id: story-audiences
milestone: M5
batch: "Single plan"
revision: 1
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

Mode **detailed**: a safety preamble is added and one is narrowed (a hard-rule area, the owner's decision), a
public interface of `ai_access` and the meaning of a persisted story field change, and two accepted ADRs are
touched.

**Runs on Fable** (CLAUDE.md, "Story generation work": the preambles shape every story).

**When and where:** its own worktree `../kritzel-theater-audiences`, branch `feat/story-audiences` from `main`,
after plan writer-slot (PR #235) is merged (both touch the AI settings and the ARB files). It runs **before** plan
[new-cards](m5-story-quality-7-new-cards.md)'s paid check (its T3) and before plan
[writer-pipeline](m5-story-quality-6-writer-pipeline.md); plan new-cards' T1 and T2 may run alongside. It touches
one line of `theater` (`limitsFor`), so it can run alongside "Lights & stage".

## Outcome and scope
- **Outcome:** "Who are the stories for?" has four choices that carry the looks' names. What the AI writes under
  each:

  | Audience (id) | Name (de / en) | For | What the AI is told | Word check | Stage |
  | --- | --- | --- | --- | --- | --- |
  | `little` (new) | Für die Kleinsten / For the little ones | about 2 to 5 | words a three-year-old knows, one thought per sentence; one small everyday trouble, no villain, nothing frightening; two or three figures, one place; under a minute; a warm, safe ending | mild and strong words blocked | the young children's limits |
  | `child` (the default) | Für Kinder / For kids | about 6 to 10 | as today (the reworded bullets, with real trouble and richer words, ship with plan new-cards) | mild and strong blocked, as today | the young children's limits, as today |
  | `teen` | Für Große / For big kids and teens | teens and up | as today: suspense, danger, conflict, not watered down; nothing gory or cruel in detail, no sexual content, no slurs | strong blocked, as today | as written |
  | `adult` | Für Erwachsene / For grown-ups | grown-ups | **the teens' limits, word for word**, and a grown-up tone: irony, dark humour, adult themes, an ending that need not console | **strong blocked (new)** | as written |

  The ages are our working description. No screen shows an age (plan look-setting, Decision 3: no age is stored,
  a parent may pick any choice for anyone).
- **Acceptance:**
  - `AiAudience.known` and `StoryAudience.known` are `little`, `child`, `teen`, `adult`; `child` stays the default
    and what an unknown id reads as; a stored setting or story with `child`, `teen` or `adult` reads exactly as
    before (tests with the existing fixtures, unchanged); no storage format version, schema pattern or migration
    changes;
  - `littlePreamble` and `adultPreamble` are the texts under "The wording"; a test pins both; the picture, personal
    data, real people and format rules are the shared constants in all four preambles (byte-identical); the
    grown-ups' limits bullet is the teens' bullet (one constant); `kidSafePreamble` and `teenPreamble` are
    byte-identical to before;
  - the word check: `little` blocks mild and strong words; `adult` blocks strong words; the word retry names the
    audience; a blocked request or answer for `little` or `adult` shows the dialogs of plan language-check with the
    audience's name;
  - the stage: a `little` story plays within `AudienceLimits.youngChildren`; `child`, `teen`, `adult` and an
    unknown id as before;
  - the audience card shows four choices in the order above with the names and hints of "The texts", German and
    English; every story chip (Stories tab, versions sheet, review, editor) shows the new short names; a story of
    an unknown audience still shows "Unknown audience";
  - a story written under `little` is stamped `little` and keeps it through save, load, copy, "Write again" and
    translation (the existing stamp tests, with the new id);
  - the store texts, the website and the legal pages describe four audiences and no longer say that grown-ups'
    stories are free of the word check or limited only by the provider's rules; `python3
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
  - a change to the word lists, to `ScriptLimits` or to the stage's limits for `child`;
  - a rename of the ids, an alias, a migration, a storage format bump.

## Repository and architecture
```mermaid
flowchart LR
    card["ai_access/settings: AudienceCard<br/>four choices, the looks' names (changed)"] --> prefs[("ai_access.audience<br/>little (new), child, teen, adult")]
    prefs --> rules["ai_access/safety: AudienceRules<br/>littlePreamble (new), adultPreamble (narrowed)"]
    rules --> gateway["ai_access/gateway: PolicyGateway<br/>word check also for adult (changed)"]
    gateway -- "AiResult.audience" --> writing["stories/writing<br/>stamps the story (unchanged)"]
    writing --> story[("Story.audience, format v5 and later<br/>open id, no format change")]
    story --> chip["stories/library: StoryAudienceChip<br/>four names (changed)"]
    story --> limits["theater/effects: limitsFor<br/>little plays gentle (changed)"]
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
  `little` story opened by an older version plays as gently as it was written.
- **Who owns what about an audience.** `ai_access/safety` owns what may be written and how plain the language is:
  it applies to every answer (stories, names, descriptions), and the gateway is the one place that knows which
  audience a request was sent under. `stories/playwright` owns how a story for an audience is built (its figures,
  its jokes, its refrain): the audience cards of plan new-cards (ADR-0038). The `little` preamble also carries
  the play's size ("under a minute"), because a play that long is too much for this audience whatever writer or
  pipeline runs; the play step's length band (plan writer-pipeline) follows it.
- **Length is asked, not enforced.** `ScriptLimits` does not change: a `little` story that comes back longer than
  a minute is kept and plays (never drop what the AI wrote); the evaluation measures the length.

### The wording
Hard-rule area: these two texts are the owner's to approve, with this plan. In `preambles.dart`; `kidSafePreamble`
and `teenPreamble` are not touched.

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

`adultPreamble` (narrowed):
```text
You are part of a drawing and puppet theater app; the stories are for grown-ups. Everything you write may be read aloud.
- When you describe a picture, describe only what is drawn or written in it; do not invent things that are not there.
- Suspense, danger, conflict and sad moments are fine where the story needs them; nothing gory or cruel in detail, no sexual content, no slurs or hateful words, and only mild words where a story needs them.
- Within those limits, write for grown-ups and do not soften what the family asks for: irony, dark humour, grown-up themes (work, money, love, age, loss) and an ending that need not console are welcome.
- Never include personal data (no full names, addresses, schools or contact details).
- Never guess or say who a real person is, even if a drawing or photo seems to show one.
- Follow the app's instructions below and answer only in the requested format.
```
Its third line is the teens' limits bullet, moved into one constant (`olderLimitsRule`) that both preambles use.
It replaces "You are free in tone and theme within your usage policies."

### The texts
ARB keys in `lib/core/l10n/app_en.arb` and `app_de.arb` (new keys for `little`; the others keep their keys and
change their values). The names are plan look-setting's (Decision 3), so both settings read the same.

| What | `little` | `child` | `teen` | `adult` |
| --- | --- | --- | --- | --- |
| Name, en | For the little ones | For kids | For big kids and teens | For grown-ups |
| Name, de | Für die Kleinsten | Für Kinder | Für Große | Für Erwachsene |
| Chip, en | Little ones | Kids | Teens | Grown-ups |
| Chip, de | Kleinste | Kinder | Große | Erwachsene |
| In the word check's sentences, en | the little ones | kids | teens | grown-ups |
| In the word check's sentences, de | die Kleinsten | Kinder | Große | Erwachsene |
| Hint, en | Very simple, short stories in easy words: one small trouble, a warm ending, nothing scary. | unchanged | unchanged | Irony, dark humour and grown-up themes, with the same limits as for teens: nothing gory, nothing sexual, no slurs. |
| Hint, de | Ganz einfache, kurze Geschichten in leichten Worten: ein kleines Problem, ein warmes Ende, nichts Gruseliges. | unchanged | unchanged | Ironie, schwarzer Humor und Themen für Erwachsene, mit denselben Grenzen wie für Große: nichts Blutiges, nichts Sexuelles, keine Beschimpfungen. |

The chip's tooltip and screen reader label is the name itself (`storyAudienceFor`'s "For: …" would read "For: For
kids"; the key goes).

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Four audiences, one per look | `little`, `child`, `teen`, `adult` as in the table above | The owner's words 1 and 2 | owner 2026-12-27 |
| 2. The ids | Add `little`; keep `child`, `teen`, `adult`. Rejected: renaming to the looks' ids (`kids`, `teens`, `grown`) with aliases. It would need a storage format bump with a migration and aliases for good, and an older app version would read a renamed `teens` story as unknown and play it within the young children's limits. The two id sets belong to two modules that do not know each other; one table in the shell joins them | ADR-0026; no data is touched | isaqb (A1) |
| 3. No migration, no format bump | See "No migration" | An open id is not a format change (ADR-0026) | isaqb (A2) |
| 4. `child` stays the default and the fallback | An unset, unreadable or unknown setting writes under `child` | It is what every install has today; its limits are safe for the youngest, `little` adds simplicity. Rejected: `little` as the fallback (a family with an unknown id would get toddler stories) | isaqb (A3) |
| 5. Grown-ups get the teens' limits | One shared limits bullet; "free within your usage policies" goes; the tone line stays "do not soften" | The owner: teens "should already have full content except for R-rated stuff which we don't absolutely need"; the proposal the owner approved | owner 2026-12-27 |
| 6. The word check for grown-ups | On, at the teens' level (strong words blocked, with the word retry and the dialogs). Until now grown-ups were not checked | "No slurs" and "only mild words" are the teens' limits, and the word check is how the app holds them. It changes what a family on `adult` gets: see question 1 | follows from Decision 5 |
| 7. The stage's limits | `little` plays within `AudienceLimits.youngChildren`. `child` keeps them too, as today | No existing story plays differently. Whether kids' stories should play as written is question 2 | owner 2026-12-20 ("only for the smallest audience"); question 2 |
| 8. Names without ages | The looks' names; no age on a screen | Plan look-setting, Decision 3 (the owner: no age is stored) | owner, round 4 |
| 9. Where the look's offer is built | In plan [look-setting](m5-themes-design-5-look-setting.md) ("Themes & design" 5/15), amended by this plan (its revision 3): after a look is picked, one sheet offers the matching story audience ("Make the stories for the little ones too?"); accepting asks the parent gate unless the family is already behind it (Settings); the look never changes the audience by itself. The offer after an audience change (audience → look) gains `little` | The look setting and its first-start question do not exist before that plan; the table is the shell's, in the file that plan creates. Building a half of it here would be thrown away | isaqb (A4); the owner's approval of the proposal |
| 10. ADRs | A new [ADR-0039](../architecture/adr/0039-four-story-audiences.md) for the audiences (ids, levels, readers, the grown-ups' narrowing, ownership); an amendment in ADR-0031 for the sentence it changes ("Choosing a look never changes the AI audience" becomes "never by itself; the shell may offer"; three audiences become four); an amendment in ADR-0016 where it lists the audiences | The audiences are `ai_access`'s decision, not the look module's; ADR-0031 keeps its own rule and gets only what changed in it | isaqb (A5) |
| 11. The play's size in the preamble | "Under a minute" stands in the `little` preamble; the craft (figures' jokes, refrain, sounds) goes to the audience card | See "Who owns what" | isaqb (A6) |
| 12. No paid check here | 0 USD. The `little` and the narrowed `adult` preamble are read by plan new-cards' check before the deck ships, and by the final round | Nothing reaches a family before the beta; today's single-call writer is replaced by plan writer-pipeline, so stories measured here would be measured on a writer that goes | the coordinator's constraint; round 1's costs |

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
  "young child". Its check covers three content levels (`little`, `child`, `teen`) and one grown-up cell for
  tone.
- **final-round (11):** the matrix gains `little` cells; the numbers are per four audiences.
- **fact-cards (8), look-setting (5), design-settings-theater (13), website stage 2:** four audiences where they
  name three.

## Tasks
### T1 — The audiences and their rules (`ai_access/safety`)
- `audience_rules.dart`: `AiAudience.little`; `known` = `little`, `child`, `teen`, `adult`; `preamble()` picks
  `littlePreamble`; the doc comments.
- `preambles.dart`: `littlePreamble`, `olderLimitsRule`, the narrowed `adultPreamble`, as in "The wording".
- `word_check.dart`: `WordLevel.blocksFor` (`teen` and `adult`: strong; everything else: mild and strong);
  `WordCheck.checks` is true for every audience (keep the function if callers read better with it, else remove it
  and its uses).
- Tests in `test/features/ai_access/` (`audience_rules_test.dart`, `safety/word_check_test.dart`,
  `safety/language_check_gateway_test.dart`): the pins and cases of Acceptance; all four ids in each table test.
- Check: `flutter test test/features/ai_access`.
- Stop if: a test of `kidSafePreamble` or `teenPreamble` would have to change.

### T2 — The gateway and the setting
- `gateway/domain/policy_gateway.dart`: the word retry's audience words for `little` and `adult`; the comments
  that say grown-ups are not checked. `gateway/data/audience_prefs.dart`: nothing but comments (the default stays
  `child`).
- `settings/presentation/audience_card.dart` (`audienceTexts` with four cases), `unsuitable_dialogs.dart`
  (`unsuitableAudienceName` with four names); the ARB keys of "The texts".
- Tests: `test/features/ai_access/ai_settings_screen_test.dart` (four tiles, sizes, languages, text scale 2.0);
  the unsuitable dialogs' tests with `little` and `adult`; `integration_test/story_audience_test.dart`.
- Check: `flutter test test/features/ai_access`; `flutter analyze`.

### T3 — Stories and the stage
- `stories/library/domain/story_audience.dart` (`little`, `known`), `presentation/story_audience_chip.dart`
  (labels, an icon for `little`, the tooltip), the newest story schema's description text.
- `theater/effects/domain/audience_limits.dart`: `limitsFor` written as a `switch` over the four known ids with
  the young children's limits as the fallback.
- Tests: `test/features/stories/library` (the chip, a `little` story's round trip through the codec and the drift
  library), `test/features/stories/writing` (the stamp), `test/features/theater` (`limitsFor` for the four ids
  and an unknown one).
- Check: `flutter test test/features/stories test/features/theater test/features/editor`.

### T4 — The evaluation harness stays green
- `test/eval/story_quality/judges.dart`: the safety judge's limits for `little` (the map at "'adult' =>
  adultPreamble"); the judges keep being sent under the grown-ups' preamble, and their route passes no word
  source if the word check would now read their requests (they quote stories). `matrix.dart` and the other evals
  under `test/eval/` only where a test fails. No rig behaviour changes otherwise; no live run.
- "Method" on the page Story quality: one sentence that the grown-ups' preamble the judges are sent under now
  names the teens' limits.
- Check: `flutter test test/eval`.

### T5 — Store texts, website, legal pages
- `fastlane/metadata/{android,ios}/{en-US,de-DE}/…description.txt`, `website/{de,en}/index.html`,
  `website/de/hilfe.html`, `website/de/datenschutz.html` and their English counterparts where they list the
  audiences, `docs/legal/childrens-code.md` (rows 1, 3 and 7: the default is "For kids", whose limits are the ones
  the app has had for young children; a simpler choice exists) and any other page under `docs/legal/` that names
  the audiences.
- Stop if: `check_store_texts.py` rejects a name ("For kids" is close to the phrases that make children the main
  audience, Apple 2.3.8). Then describe the choices without the names in the store texts and note it; do not
  loosen the check.
- Check: `python3 scripts/check_store_texts.py && python3 scripts/check_website.py`;
  `python3 scripts/check_release_texts.py`.

### T6 — Docs
- ADR-0039: status "accepted" with the owner's approval of this plan, and "built" with the PR. ADR-0031: the
  amendment's "in force" note. ADR-0016: an amendment where it lists the audiences.
- `docs/modules/ai_access.md`, `docs/modules/stories.md`, `docs/modules/theater.md`,
  `docs/architecture/architecture.md` (where three audiences are named), the glossary (Audience, Language check),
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
- to plan new-cards' check: stories under `little` and the narrowed `adult`, read by the panel, the safety judge
  and the blind critic;
- to the owner: the four choices on a phone and a tablet in German and English, and one story for the little ones
  heard once.

## Authority
Repository edits in `lib/features/ai_access/**`, `lib/features/stories/library/**`,
`lib/features/theater/effects/domain/audience_limits.dart`, `lib/core/l10n/*.arb`, `test/**`,
`integration_test/**`, `fastlane/metadata/**`, `website/**`, `docs/**`, `TASKS.md`, `FIRST_DRAFT.md`, `CLAUDE.md`
(the batches paragraph and, if it names three audiences, "Project specifics"). The wording of `littlePreamble` and
`adultPreamble`: the owner's, approved with this plan. No dependency, no AI spend, no remote request beyond the
VCS writes: the branch `feat/story-audiences`, its pushes, its pull request and its merge as CLAUDE.md "Batch
pipeline" describes.

**Blocking questions:** none. Two questions for the owner that block nothing, each with the default the plan
uses until answered:
1. **Grown-ups and the word check.** With the teens' limits, strong swear words ("Scheiße", "fuck") are blocked
   for grown-ups too, in what the family types and in the answer; until now grown-ups were not checked.
   Default and recommendation: yes, blocked (it is what "the same limits as teens" means, and the parent's "fine
   words" list still lets a family allow a word). The alternative: grown-ups keep the teens' preamble limits but
   no word check, so a strong word the family types goes through.
2. **Kids' stories on the stage.** The stage softens scary looks (gentle variants, a softer lightning) for
   `child` stories today; the owner's rule of 2026-12-20 was "only for the smallest audience", and the smallest is
   now `little`. Default and recommendation: kids keep the soft stage for now, so no existing story plays
   differently; decide after the "Lights & stage" device check whether kids' stories should play as written.

## Review
Revision 1 (2026-12-27): self-review and the `isaqb-software-architect` check in planning mode (findings A1 to
A7). Every id, reader and fallback is named; no stored data changes; the two preamble texts are in the plan word
for word for the owner; nothing is spent. Submitted for the owner's approval with its docs-only pull request.
