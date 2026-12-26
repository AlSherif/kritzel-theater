---
type: Plan
title: "M5 · Themes & design · 13/15 · The look on settings and around the stage"
description: "Ninth plan of the batch: the last screens. The settings hub and its pages (sound and speech, AI settings with the model picker, stage settings, licences, the developer page), the parent gate, and the theater: the frame around the stage, its controls, the show choice, 'Try on stage', and captions in the preset's reading font with a stage setting to override it. The stage itself stays unthemed. Looks at U35 again."
tags: [plan, themes, design, settings, theater, ai_access, audio, captions, usability, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-24T20:00:00Z }
contract_version: 3
plan_id: design-settings-theater
milestone: M5
batch: "Themes & design"
revision: 2
mode: detailed
baseline: 06016929
approved: "owner, 2026-12-25 (batch questions 1 to 6 and OFL-1.1: yes); revision 2 of the batch approved by the owner 2026-12-26 ('7. till 8. as recommended'; ADR-0032 to ADR-0035 accepted, story format v7)"
---
# M5 · Themes & design · 13/15 · The look on settings and around the stage

Ticket: none. `TASKS.md`, M5, batch "Themes & design", line 13. Inputs: the [design system](../design-system.md)
(sections 9, 10 and 12), plans 1 to 12 as delivered (plan 10's "Conversion steps for a screen" and "Checks for a
converted screen" hold here), [ADR-0007](../architecture/adr/0007-theater-stage.md) (the fixed stage),
`docs/modules/theater.md` (stage settings, the caption style), the
[UI/UX exploration](../evaluations/ui-exploration-story-spike.md) (U35), and the batch "Easy AI access & content
safety" as merged (the AI settings' audience section, the maths parent gate, Kritzel AI and the subscription
pages, "About and legal").

Mode **detailed**: a new stage setting (persisted) and the theater's frame on every device. No diagram: one
setting read by one overlay; the rest takes existing components.

**When and where:** after plan 12 is merged; worktree `../kritzel-theater-next`, branch
`feat/design-settings-theater`. Open layout questions go to a session running on Fable, as in plan 10.

## Outcome and scope
- **Outcome:** no screen of the app is plain Material any more. The parents' area behind the gate is calm and
  always looks the same; the theater has a frame that belongs to the look, and its captions use the preset's font.
- **Acceptance:**
  - the settings hub and every page reached from it (Look, Language, Stage, Sound and speech, AI with the model
    picker, the audience and the provider pages that exist by then, "What the AI asked for" entry, About and legal,
    Licences, Developer in developer builds) use `ScreenHeading`, drawn icons and themed lists inside
    `ParentAreaScope` (Decision 3); long explanations in the reading font;
  - the parent gate's maths question sits on a `PaperDialog`, usable in phone landscape with the number pad open;
  - the theater: the stage's letterbox bars carry the theme's ground (paper edge, page edge, dark wall), the
    controls (play, pause, skip, close, captions) are drawn icons that fade after three seconds, the "turn the
    device" hint on an iPad in portrait is a drawn note; nothing of the frame overlaps the 1600 × 900 stage;
  - revision 2: the end of a show offers "Play again", "Edit" and "Made together" (plan 9) as drawn actions on
    the frame, outside the stage;
  - captions use the preset's reading font by default; Stage settings → "Caption font" offers "As the look" and
    each bundled reading font; a `child`-audience or any other story plays with the same captions' size rules as
    today; the caption style's existing options (size, background) keep working;
  - the figures, sets, effects and looks on the stage are pixel-identical before and after the plan (the theater's
    existing stage tests pass unchanged);
  - U35 checked on the Android phone emulator: with the frame's own close mark visible, the first system back
    either leaves the show or the remaining platform hint is documented as Android's own with a screenshot-free
    description in the PR; fixed if the fix stays inside the frame;
  - the checks of plan 10, "Checks for a converted screen"; the theater's bench (`KRITZEL_LAB=bench-all`, plan
    tablet-effects) is not slower with the frame than before the plan, on the Android tablet emulator.
- **Non-goals:** a text style stored in a story (a `TASKS.md` line: "ideally settable in the story", a format
  change); stories rendered in a preset's medium or a dark style (the owner's later idea, its own `TASKS.md` line);
  curtains (dropped by the owner, 2026-12-19); the store pages' texts.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Caption font | A stage setting `theater.captionFont` (`look` by default, or a bundled font's family name; an unknown value reads as `look`), owned by `theater` with its other stage settings; `theater`'s caption overlay asks `themes` for the preset's reading font | Owner, Q13: follows the preset, can be overridden; the stage settings own the caption style already | owner, theater module |
| 2. The stage is not themed | Only the frame outside the 16:9 stage and the overlay controls change | A story must look the same for everyone it is shared with | design system §10 |
| 3. The parents' area | Everything behind the parent gate (the settings hub and its pages) always shows the grown-ups' look with graphite as line only, whatever look the family chose, through plan 3's `ParentAreaScope`; the Look page's preview tile shows the chosen look | The round-4 settings sketch says "this area always looks the same" and the owner left that board without a note; FIRST_DRAFT's "two zones". It is not a theme per screen: it is the one fixed area behind the gate. Asked as batch question 5 | round-4 settings board, batch question 5 |
| 4. Pages from the batch before | Whatever pages "Easy AI access & content safety" added are converted here by the same steps; the list is taken from `main`, not from this plan | The batch runs before this one | repo |

## Tasks
### T1 — The settings hub and its pages
- `lib/app/settings_screen.dart`, `sound_and_speech_screen.dart`, `developer/developer_screen.dart`;
  `lib/features/ai_access/settings/presentation/**` and the pages added by the batch before;
  `lib/features/audio/` (`voices/presentation/voice_settings_section`, `personal_voice_card`,
  `dictation/presentation/dictation_setting_card`, `hints/presentation/hint_setting_card`);
  `lib/features/theater/stage/presentation/stage_settings_screen.dart`, `stage_settings_section.dart`.
- Check: plan 10's checks; `ai_settings_test.dart`, `voice_settings_test.dart`, `own_voice_test.dart`,
  `screen_hints_test.dart`.

### T2 — The parent gate
- `lib/core/widgets/parent_gate.dart`: layout only, through Material's theme and its own spacing; its callers are
  untouched.
- Check: widget tests at phone landscape with the keyboard's inset, text scale 2.0; the integration tests' gate
  helper still passes.

### T3 — The theater's frame and controls
- `lib/features/theater/stage/presentation/theater_screen.dart` (frame, controls, the portrait hint),
  `performance/presentation/` (`show_choice`, `try_on_stage_screen`, `story_play`, `stage_set_play`); U35.
- Check: plan 10's checks (goldens of the frame with a made-up stage set); the theater's existing tests unchanged;
  `sample_show_test.dart`, `shadows_test.dart`, `stage_preview_test.dart`; the bench before and after.

### T4 — Captions
- The setting, its row in the stage settings, `stage/presentation/caption_overlay.dart`; ARB strings.
- Check: unit test of the setting's fallback; widget tests of the overlay in each preset and with an override, at
  text scale 2.0; `speaker_cues_test.dart`.

### T5 — Docs and delivery
- `docs/modules/theater.md` (the setting, the frame), `docs/modules/ai_access.md` and `audio.md` where a screen's
  structure changed, the design system (sections 10 and 12), `TASKS.md` (U35's result; the "settable in the story"
  line), `docs/log.md`.
- Batch pipeline; next branch `feat/audience-icons-logos`.

## Verification
All gates of `CLAUDE.md` "Build & test"; CI `checks` and `platform` green. Deferred to the owner: a show on the
iPhone (landscape) and the iPad (landscape and portrait with the hint) in the kids' and the teens' look; captions
with "As the look" and one override; the parent gate on the iPhone in landscape.

## Authority
Repository edits in `lib/app/**`, `lib/core/widgets/parent_gate.dart`,
`lib/features/{ai_access,audio,theater}/**/presentation/**`, the stage settings' store in `lib/features/theater/`
(the one new key), `lib/features/themes/**` (icon ids, small component fixes), `assets/themes/icons/**`,
`lib/core/l10n/*.arb`, `tool/themes_gallery/**`, `test/**`, `integration_test/**`, `docs/**`, `TASKS.md`. No story
format change, no new dependency, no AI spend. VCS writes as the batch pipeline describes. Blocking questions: none
(batch question 5, the parents' area: answered yes by the owner on 2026-12-25).

## Execution notes (nonbinding)

## Review
Revision 1: self-review. Submitted with the batch for the owner's approval.

Revision 2 (2026-12-25). Revision 1 was **approved by the owner on 2026-12-25** with the batch (PR #200); the answers as the coordinator recorded them: question 1 (ADR-0031, the module `themes`): yes; question 2 (the look and the AI audience as two settings): yes; question 3 (Hershey Sans with its credit line): yes; question 4 (generated sounds): yes; question 5 (the parents' area always in the grown-ups' look): yes; question 6 (four forms for tier 1 icons only): yes; OFL-1.1 for fonts: yes; on the icon page of usability round 5: "it'S okay for now". Usability round 5 (2026-12-25) is folded in with the owner's answers of the same day (FIRST_DRAFT.md, "Usability round 5"); the batch has 15 plans, the four functional plans 6 to 9 run before the screen plans ("hm ok"). Changes in this plan (was plan 9): the end of a show's three links ("Play again", "Edit", "Made together") get the frame's look (one acceptance line); batch question 5 answered yes.

Revision 2 of the batch **approved by the owner on 2026-12-26** ("7. till 8. as recommended" to the coordinator's question "Approve 'Themes & design' revision 2 (PR #200) … format: (a) story format v7, recommended; (b) no bump; (c) don't save"): the 15 plans as written, ADR-0032 to ADR-0035 accepted, ADR-0035 with option (a), the story storage format v7 for `everyonePlays` and `leftOut`. Order: the batch runs after the batch "Lights & stage" and before plan B "Effect pieces and props"; the basic figure animation and the story-quality round come later, in an order still to be settled.
