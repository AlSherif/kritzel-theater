---
type: Plan
title: "M5 · Easy AI access & content safety · 2/8 · The AI audience setting and every story's audience"
description: "Second plan of the batch: a parent-gated AI audience setting in ai_access (child by default, teen, adult, plus an optional custom text added after the fixed rules, never replacing them), one preamble per audience in a new pure part ai_access/safety, the audience used returned with every AI result; every story records its intended audience (a story-level field carried by format v5, which the batch 'Lighting & looks' plan 3 adds in its revision; an additive bump only if v5 shipped without it), set by every writer, kept by edits and imports, shown on the story cards and in the review; the child audience caps the stage's scary effect variants; the parent gate becomes a maths question. Live check up to 0.15 USD."
tags: [plan, ai_access, stories, theater, audience, safety, parent-gate, format, m5]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-21T18:00:00Z }
contract_version: 3
plan_id: audience-setting
milestone: M5
batch: "Easy AI access & content safety"
revision: 2
mode: detailed
baseline: e2b967d
---
# M5 · Easy AI access & content safety · 2/8 · The AI audience setting and every story's audience

Ticket: none. `TASKS.md`, M5, batch "Easy AI access & content safety", line 2. It replaces the M5 lines "AI audience
setting" and "Parent gate as a code or a maths question". Inputs:
- the owner, 2026-12-15 (the setting: child, teen, adult or custom text; the rules on personal data and real people
  stay in every option);
- the owner, 2026-12-20: "not all stories need to be soft, we don'T have only tiny kids"; effect limits "only for the
  smallest audience";
- the owner, 2026-12-21: "All stories must be marked with their intended audience. Plan that in where appropriate.";
- the coordinator's Q1 (recommended, **decided 2026-12-21**: "The rest as recommended"): FIRST_DRAFT.md, "Easy AI access: the
  owner's decisions".

Mode **detailed**: a persisted format field, the gateway's preamble and a new parent gate.

**When and where:** after plan 1 is merged; worktree `../kritzel-theater-next`, branch `feat/audience-setting` from
`origin/main`. Check first whether "Lighting & looks" plan 3 shipped format v5 with the `audience` field
(Decision 3).

## Outcome and scope
- **Outcome:**
  - the AI settings hold "Who are the stories for?" (behind the parent gate, as the whole settings hub): **Young
    children** (`child`, the default), **Older children and teens** (`teen`), **Grown-ups** (`adult`), and an optional
    "Extra rules" text that is added after the fixed rules;
  - the gateway opens every system message with that audience's preamble;
  - `AiResult.audience` says which audience the answer was made under;
  - every story carries its audience; the story cards, the versions sheet and the review show it as a small chip;
  - the theater plays a `child` story with its scary effect variants softened;
  - the parent gate is a maths question.
- **Acceptance:**
  - preamble unit tests: each audience keeps the rules on personal data and on not identifying real people; the custom
    text comes after the fixed rules and can't remove them; `child` is today's preamble word for word;
  - every way a story is made sets its audience: maker, one tap, one idea, translation, "make a new story from this",
    ask the AI again (when it changes a story), samples (`child`);
  - edits keep the audience, an import keeps it;
  - v1–v4 documents migrate to `child`;
  - a document with an unknown audience id keeps it and shows "unknown audience";
  - widget tests show the chip at phone and tablet sizes;
  - a theater test plays a `child` story whose script asks for a scary variant and gets the gentle one;
  - the parent gate test passes with the right answer only.
- **Non-goals:**
  - no word check (plan 3);
  - no image check (it runs only on export or upload, planned after the image check spike);
  - no import gate by audience (the `.story` import plan; Decision 6);
  - no filter of the Stories tab by audience;
  - no epilepsy setting (its own line).

## Repository and architecture
- `ai_access/gateway/domain/kid_safe_prompt.dart` (`kidSafePreamble`, `withKidSafePreamble`) moves into the new part
  **`safety`** (pure domain, the bottom part; `gateway → safety`), which plan 3 extends with the word check:

```dart
/// An open id (ADR-0026): known 'child', 'teen', 'adult'; an unknown id reads as child for the gateway.
extension type const AiAudience(String id) {
  static const child = AiAudience('child');
  static const teen = AiAudience('teen');
  static const adult = AiAudience('adult');
}
final class AudienceRules {           // what the gateway applies
  final AiAudience audience;
  final String? extraRules;           // the parent's custom text, at most 1,000 characters
  String preamble();                  // fixed rules for the audience, then the extra rules
}
```

  The setting lives in `ai_access` (`shared_preferences`: `ai_access.audience`, `ai_access.audience.extraRules`),
  shown in `settings`; `currentAudienceProvider` is exported. The gateway reads it per request (the consumer can't
  choose) and returns it in `AiResult.audience` (with `hasExtraRules`).
- **The story's audience** is owned by `stories/library` (`Story.audience`, a `StoryAudience` open id with the same
  known values; `stories` never imports the `ai_access` type into its domain, the writing part maps it). Stored in the
  storage format as `"audience": "child"` at story level. `Story.marks` gains the open mark `extra-audience-rules` when
  the parent's custom text was in force.
- **Where it is set:** `stories/writing` stamps `AiResult.audience` on every AI-made story (maker, one tap, one idea,
  translation, new story from this); a hand edit keeps the stored audience; samples are `child`; an import keeps the
  file's value (ADR-0026).
- **The stage:** `theater/effects` gets a rule `limitsFor(StoryAudience)`. For `child` it maps the effect variants
  that "Lighting & looks" marks as scary (an optional `forYoungChildren: <variant id>` key in the look definitions,
  added here where needed) to their gentle variant, and caps flash strength. Other audiences play as written. The
  theater reads the audience through what it already reads from `stories` (`PlayableStories`).
- **The parent gate** (`lib/core/widgets/parent_gate.dart`, `confirmByParent`): a maths question in words ("What is
  seven times eight?", the factors 3–9 chosen at random, the answer typed on a number pad, three tries, then a new
  question) replaces press-and-hold. Same API, so every caller keeps working. Reduced motion and large text as today.

```mermaid
flowchart LR
  settings["ai_access settings (changed): Who are the stories for?"] --> prefs[("audience, extra rules (new)")]
  prefs --> safety["ai_access/safety (new): AudienceRules, preambles"]
  safety --> gw["gateway (changed): preamble per audience, AiResult.audience"]
  gw --> writing["stories/writing (changed): stamps the audience"]
  writing --> lib["stories/library (changed): Story.audience, format v5 field"]
  lib --> cards["Stories tab, review (changed): audience chip"]
  lib --> theater["theater/effects (changed): child limits"]
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Levels | `child` (default), `teen`, `adult`, plus optional extra rules added after the fixed rules | The planned setting (2026-12-15), Q1 recommended; the extra rules never replace the privacy rules | owner, Q1 (decided 2026-12-21) |
| 2. Preambles | `child` = today's preamble unchanged; `teen`: suspense and conflict allowed, no gore, no sexual content, no slurs, mild words only where a story needs them; `adult`: creative freedom within the provider's policies, still no personal data and no identifying real people; written in English like every instruction | "not all stories need to be soft"; the live check (Decision 7) reads the difference | owner |
| 3. Where the field lives | A story-level `audience` in the storage format, added by "Lighting & looks" plan 3's bump to **v5** (its revision before it runs adds it, `TASKS.md`), the v4 → v5 migration writing `child`. If v5 shipped without it: an additive v5 → v6 bump here (schema, fixtures, a migration that only adds `child` and the version, as One-tap plan 1's v3 → v4 did) | One bump instead of two; ADR-0026 keeps the value in an older app's extras either way. A mark (`audience-child`) was rejected: marks say how a story was made, and the audience must be read, migrated and validated | coordinator, isaqb |
| 4. Old stories | Migrate to `child` | Every story so far was written under the child preamble or by the family in a child-only app | repo |
| 5. Translation and new versions | A new version records the audience it was made under (`AiResult.audience`), not the original's | The record must say which rules made the text | isaqb |
| 6. Imports above the device's audience | Not here: the `.story` import opens a story whose audience is above the device's setting only behind the parent gate (Q4, decided 2026-12-21; a note on that line) | The import doesn't exist yet | Q4 |
| 7. Live check | The writer (flow c) on three prompts (a dragon, a lost cat, a ghost ship) × three audiences on the default model = 9 stories, read for the difference; up to **0.15 USD** on the owner's eval key (`KRITZEL_EVAL_OPENROUTER_KEY="$(cat ~/.config/kritzel-eval/openrouter.key)"`, never printed), usage noted before and after | The preambles must make a readable difference without breaking validity | budget |
| 8. Parent gate | A maths question in words, typed answer; press-and-hold goes | "Parent gate as a code or a maths question" (owner, 2026-12-17); recommended over a parent-set code (no code to forget or reset); decided 2026-12-21 ("The rest as recommended") | owner line, recommended |
| 9. Labels | "Young children" / "Kleine Kinder", "Older children and teens" / "Größere Kinder und Jugendliche", "Grown-ups" / "Erwachsene", each with one sentence on whom it is for (plan 8 reuses them in the store texts) | The owner: "mention the audience settings and who they are for" | owner |

## Tasks
### T1 — The part `safety` and the setting
- `ai_access/safety/domain/` (`AiAudience`, `AudienceRules`, the preambles), the preamble moved from `gateway`;
  `parts.ai_access` gains `safety` (bottom), `gateway → safety`; the setting's store and `currentAudienceProvider`;
  the section in `AiSettingsScreen` with labels and one-sentence explanations (ARB de and en); `AiResult.audience`.
- Check: preamble unit tests (Acceptance); settings widget tests at phone and tablet sizes; boundary check.

### T2 — The story's audience
- `StoryAudience` and `Story.audience` in `stories/library`; codec, JSON Schema, fixtures, migration per Decision 3;
  `extra-audience-rules` mark; stamping in every writing path (`stories/writing`), the sample stories (`child`);
  the chip on the Stories tab's cards, the versions sheet and the review (`stories/library/presentation`,
  `stories/writing/presentation`).
- Check: codec round-trip and migration tests (v1–v4 → `child`; an unknown id kept); writer and one-tap tests assert
  the stamped audience; widget tests of the chip (phone and tablet, portrait and landscape).
- Stop if: v5 is not merged yet and "Lighting & looks" plan 3 is still to run (then this plan waits, the order is
  wrong).

### T3 — Child limits on the stage
- `limitsFor(StoryAudience)` in `theater/effects/domain/`; the `forYoungChildren` key on the scary variants in the look
  definitions (kept by older readers as unknown keys); applied where the stage resolves variants and flashes.
- Check: theater unit and widget tests (a `child` story's scary lightning plays the gentle variant; an `adult` one
  plays as written).

### T4 — The parent gate
- `lib/core/widgets/parent_gate.dart`: the maths question (Decision 8); every caller unchanged; tests of the gate and
  of the callers' widget tests that pass the gate (a test helper answers it).
- Check: `flutter test`; the integration tests' gate helper updated (`integration_test/support/`).

### T5 — Live check, docs, delivery
- Decision 7, results in [story-generation](../evaluations/story-generation.md) ("Audiences").
- Docs: `docs/modules/ai_access.md` (part `safety`, the setting), `docs/modules/stories.md` (the field, the stamping),
  `docs/modules/theater.md` (child limits), [ADR-0016](../architecture/adr/0016-ai-access-gate.md) amendment (the
  preamble per audience) and an ADR-0022 amendment (the `audience` field, whichever version carries it), the glossary
  ("Audience"), `TASKS.md`, `docs/log.md`.
- Batch pipeline; next branch `feat/language-check`.

## Verification
All gates of CLAUDE.md "Build & test"; the integration tests that pass the parent gate, on Android phone and tablet in
CI. Deferred: the owner reads the live check's nine stories; the owner's phone check of the gate and the chip.

## Authority
Repository edits in `lib/features/ai_access/**`, `lib/features/stories/**`, `lib/features/theater/**`,
`lib/core/widgets/parent_gate.dart`, `lib/core/l10n/*.arb`, `assets/**` (look definitions, sample stories' audience),
`test/**`, `integration_test/**`, `architecture-rules.json`, `docs/**`, `TASKS.md`, `CLAUDE.md`. Agreed extension: paid
OpenRouter requests, text only, within 0.15 USD on the owner's eval key. No new dependency. VCS writes as the batch
pipeline describes. Blocking questions: none (Decisions 1 and 8 run as recommended unless the owner changes them
before the batch starts).

## Review
Revision 1: self-review and an `isaqb-software-architect` check in planning mode (2026-12-21: the audience owned by
`ai_access` as a setting and by `stories` as a story fact, the field in v5 rather than a mark). Submitted with the
batch for the owner's approval.

Revision 2 (2026-12-21): **approved by the owner** with the batch on PR #163, in these words:

> "Target countries: UK, germany, austria, switzerland, ireland. I think the other countries don'T have a big enough
> audience in those languages, although we could push neglish to more countries. Anyway let's aim for those and the see
> the effort and barriers etc.
> Language check: the check should first run on the prompt or rather on the data package that is sent to AI before it
> is sent (block the request and propose a solution based on where the bad language was found). only after that we
> send and check the response
> scanning pictures: I think we can postpone it and only execute it when trying to upload or export. But it'S okay to
> have a spike to assess the option to use a local model and the effectiveness and decide afterwards.
> check if ios and android offer anything in that regard.
> The rest as recommended."

"The rest as recommended" settles the open points: the licence exception for Google's Play Integrity and
Play Billing libraries in the `play` flavour only; decision 11 (free models only with an own key, through the
setting; none on Kritzel AI keys); the parent gate as a maths question in words; the allowance shown as "about 150
stories a month"; Q1–Q8 as recommended (Q3 replaced by the image answer). The image check left the batch (it runs
only on export or upload, planned after its spike), so the batch has 8 plans and the privacy plan is now plan 8.
This revision: Q1, Q4 and the parent gate marked as decided; the image check's non-goal points at its new place; the store texts' plan is plan 8. No change of scope.

## Execution notes (nonbinding)
- Pre-existing changes at start (2026-12-24): none (working tree clean on `feat/audience-setting` at `bfc09000` = `origin/main` `1463e105` + plan provider-port's three unpushed close-out commits, kept as CLAUDE.md describes). Planning baseline `e2b967d` predates the history rewrite of 2026-12-23; re-read on `1463e105`: format v5 shipped **with** the story-level `audience` (Lighting & looks plan 3; `StoryAudience`, reader, writer, schema, the v4 → v5 migration to `child`, codec tests) and the storage format is at v6 since effects-round-2, so Decision 3's fallback bump is not needed and T2 shrinks to the stamp, the mark and the chip; the look definitions already mark the scary variants with `scary: true` and name their counterpart in `gentle` (plan looks-spike), so T3 uses those keys instead of a new `forYoungChildren` key (same meaning, no format change); `ai_access` has the parts `gateway` and `settings` since provider-port, so `safety` joins them. Commits follow CLAUDE.md (no `Co-Authored-By`, no `Claude-Session`); the PR is not merged by this session (launch message).
- T1 done: part `safety` (`ai_access/safety/domain/`: `AiAudience` open id with `effective`, `AudienceRules` with `preamble()`/`systemMessage()` and the cleaned extra rules, the `AudienceSetting` port and `FixedAudience`; `preambles.dart` = the moved `kid_safe_prompt.dart` with `kidSafePreamble` word for word plus `teenPreamble`, `adultPreamble` and the shared rules), `parts.ai_access` `safety` (bottom), `gateway → safety`, `settings → gateway, safety`, level-2 diagram; `AudiencePrefs` (`ai_access.audience`, `ai_access.audience.extraRules`) in `gateway/data`, `audiencePrefsProvider` and `currentAudienceProvider` (exported) in `gateway/presentation`; `PolicyGateway` reads the setting once per `complete` (the repair goes out under the same rules; an unreadable setting sends under the child rules) and returns `AiResult.audience` and `hasExtraRules`; `AudienceCard` ("Who are the stories for?", three radio tiles with one sentence each, the extra rules field, max 1,000) in the AI settings below the cost gate, en + de. Decisions: the store lives in `gateway/data` (the plan calls `safety` pure domain; the store is the setting's data like the cost gate's); extra rules keep line breaks but lose other control characters and any run of three quotes (they are framed in `"""`), and are framed as wishes that "never replace, loosen or switch off" a fixed rule; an unknown stored id reads as child and the result says `child` (the rules that were applied). Tests: `audience_rules_test.dart` (18), settings widget tests at four sizes in en and de (+3 single). The parent gate's ARB strings are added here too; the old hold strings go with T4.
- T2 done: `AuthoredStory` and `TranslatedTexts` carry `audience` (`StoryAudience`) and `extraRules`; the writing adapters map `AiResult.audience` by id (`storyAudienceOf`; the writer takes the kept answer's result, its own repair's when that is taken); `draftOf` stamps the audience and the open mark `extra-audience-rules` (`StoryMarks.extraAudienceRules`, not kept by `keptBy`), `withAudience` stamps a change round (`WriteStory.changedStory`, so `applyChange` and the late round too) and a translation; "Make a new story from this" (a copy, no AI) and hand edits keep the story's; samples are `child` (all 20 files already carry it, a test reads them); `StorySummary.audience`; `StoryAudienceChip` (short label, full label for the screen reader and tooltip, "Unknown audience" for an unknown id) on the Stories tab's cards, in the versions sheet and under the review's title. Decisions: a change round records the audience it was written under (Decision 5's rule for new text, also for an edit by the AI: the record says which rules made the text); an unknown audience shows "Unknown audience"; the chip's short labels "Young kids / Teens / Grown-ups" ("Kleine Kinder / Jugendliche / Erwachsene") because Decision 9's full labels don't fit a card. Codec, schema, fixtures and the v4 → v5 migration were already done by Lighting & looks plan 3 (tests in `story_storage_codec_test`, `story_v4_compat_test`). Tests: writer adapter, translation, `WriteStory` (write, write again, keep, change round, copy), one tap (picture and idea), marks, samples, the chip on cards and versions at four sizes in en and de, the review chip at four sizes in en and de. `flutter test test/features/stories` 1,397 passed.
- T3 done: `AudienceLimits` and `limitsFor(StoryAudience)` in `theater/effects/domain/audience_limits.dart` (young children: the gentle variants, a flash at most 0.6, no snap-on, a sky at most 0.2 dark; teen and adult as written); `LookCatalog.forAudience` maps a `scary` variant to its `gentle` one (only within the same renderer); applied where the stage resolves variants (`resolveSceneLook`'s variant map and lightning, `stepVariant` for rainbow, streams and a thunder step, the layer's step lightning); `SceneLookLayer.use`, `TheaterGame.useLooks` and `TheaterScreen.audience` (default `child`) carry it; `story_play` passes the story's audience (stored and draft). Decisions: the existing `scary`/`gentle` keys instead of a new `forYoungChildren` key (same meaning, already in the definitions, no format change); an unknown audience plays as child (the safe side, as the gateway reads an unknown setting); a show without a story (the app's built-in sample show, a stage set's show) plays with the child limits (the TheaterScreen default); the editor's still scene view (`SceneStartView`) keeps playing as written (it shows no flash; `lib/features/editor` is outside the plan's paths; noted as a follow-up). Visible change: every story so far is `child`, so a storm in an existing story now plays sheet lightning and rain clouds. Tests: resolve tests (every scary variant has a non-scary gentle one, the flash cap, teen/adult as written, unknown as child, another renderer's gentle not taken), the theater screen at four sizes (child: gentle; adult and teen: as written; no audience: child), `play_draft_test` (the audience reaches the theater). `flutter test test/features/theater` 638 passed.
- T4 done: the parent gate asks a multiplication in words (`ParentGateQuestion`: factors 3–9 at random, never the same question twice in a row; "What is seven times eight?" / "Wie viel ist sieben mal acht?"), answered on a number pad (keys `parentGateDigit0`–`9`, `parentGateDelete`, `parentGateConfirm`, the answer `parentGateAnswer`, two digits at most); three wrong answers bring a new question; `confirmByParent` and the keys `parentGate`, `parentGateCancel`, `parentGateDetail` unchanged, so every caller stays as it was; press-and-hold (`HoldToConfirmButton`, `parentGateHold`) and its string are gone, `parentGateHint` reworded. A short screen (a phone in landscape) puts the pad (48 px keys, four a row) beside the texts with Cancel under them; the dialog's state exposes the question for tests (`@visibleForTesting`). Helpers `test/support/parent_gate.dart` and `integration_test/support/parent_gate.dart` answer the gate; every unit and integration test that held the button now answers it (the library harness's `answerGate(right: false)` stands for the old too-short hold). Tests: `test/core/parent_gate_test.dart` (questions' range and words in en/de, only the right answer passes, three wrong answers → new question, the question survives turning, every key whole with nothing to scroll at five sizes × en/de). `flutter test` 4335 passed, 26 skipped; `flutter analyze` clean.
- T5 live check and docs done: the writer (flow c, Muse Ember 1.1 `low`, made-up drawings) on the three prompts (`audiencePrompts`: dragon, lost cat, ghost ship) × three audiences, three rounds = 27 stories, 27/27 valid (three after the gateway's repair), every one stamped with its audience; **0.0404 USD** of the 0.15 cap by the harness's count (key usage 0.6973 → 0.7354 USD right after). Round 1 showed hardly any difference: the writer's instructions began "for a young child and their family", pinning every audience to the child's tone. Decision: the writer's and the translator's instructions now say "for a family" and leave the audience to the preamble (reason: the instructions contradicted the teen and adult preambles; in scope, `stories/writing/data/llm`); round 2 (with "the rules above say whom the stories are for", 21 characters too long for the 22,000 budget with the longest input) and round 3 (as shipped) show a readable but small difference (teen and grown-up stories more tension, all end kindly). Not changed: the preambles' wording (Decision 2 is the owner's; whether "adult" should ask the writer not to soften is listed for the owner). `KRITZEL_EVAL_AUDIENCE` and `KRITZEL_STORY_AUDIENCE_PROMPTS` in `test/eval/story_eval_test.dart`. Results in `docs/evaluations/story-generation.md` ("Audiences"). Docs: `docs/modules/ai_access.md` (status, owned data, the gateway's order, the preambles, internal layout), `docs/modules/stories.md` (the stamping, the mark, the chip), `docs/modules/theater.md` (the audience's limits), ADR-0016 and ADR-0022 amendments, architecture §5 and the quality line (the audience's preamble), the glossary ("Audience", "Parent gate"), `CLAUDE.md` (the `ai_access` parts), `TASKS.md` (the plan line, the audience line and the parent gate line ticked; the follow-up for the editor's `SceneStartView` and the owner's checks added), `docs/log.md`; comments in the writer and the stage set analyzer. Left: the drawings' AI request comments still say "kid-safe preamble" (`lib/features/drawings/**` is outside the plan's paths; true for the default). OKF validator conformant (3 warnings, pre-existing).
- Review: `/code-review` at medium effort on `main...feat/audience-setting`, one finding (important), confirmed and fixed: `withAudience` put `draft` and `extra-audience-rules` before the story's marks and cut to `SystemMark.maxCount`, so restamping a story that already held 16 marks (e.g. from a newer app) silently dropped its last mark (ADR-0026). Now every mark the story holds stays and the new mark gives way when there is no room; test in `story_marks_test.dart`. Device runs on the agent's own emulator (fresh AVD `agent_audience_phone`, Pixel 7, API 34): `ai_settings_test`, `stories_test`, `voice_settings_test`, `sample_stories_test` all passed (the gate answered on a device). `flutter test test/features/stories` 1398 passed.
- Gates on the final state: format 0 changed, analyze clean, `flutter test` 4336 passed (26 skipped), boundary check 0, SPDX 0, licences allowlisted, build_runner current, OKF validator conformant (3 pre-existing warnings). Intent: push `feat/audience-setting` and open the PR.
- Pushed `feat/audience-setting` at 9e5cac3e; PR #201 https://github.com/AlSherif/kritzel-theater/pull/201 (this note is local, not pushed: no notes-only push).
- Done: merged as PR #201 (merge commit e040c47c) on 2026-12-24 by the coordinator; CI and Platform green at 9e5cac3e; 0.0404 of 0.15 USD spent. Not to be resumed.
