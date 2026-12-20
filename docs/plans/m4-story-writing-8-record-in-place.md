---
type: Plan
title: "M4 · Story writing · 8/11 · Record a line in place, with the story editor v1"
description: "Creates the editor module (approved by the owner 2026-12-19) with the story editor v1: navigate a saved story's scenes and lines, edit a line's text, and record a line in place (record, listen, re-record, trim, delete); the recording plays instead of the voice. The recordings live in audio's new part recordings (audio.sqlite, AAC .m4a mono files, name, tags, where used, stored trim points) with a first Sounds tab body; the theater plays them through TheaterClips; stories tracks them in story_uses. Every edit is a pure operation in stories/script, the editor keeps only the session (undo, redo). With review C4 (the overwrite-or-copy rule out of the stage set editor widget) and C9's shared helper. Native recording code: full iOS suite locally."
tags: [plan, editor, audio, recordings, stories, theater, native, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-19T22:00:00Z }
contract_version: 3
plan_id: record-in-place
milestone: M4
batch: "Story writing"
revision: 2
mode: detailed
baseline: c6e61ec
---
# M4 · Story writing · 8/11 · Record a line in place, with the story editor v1

Ticket: none. TASKS.md, M4: "Record a line in place" (first and most important part of recorded lines), "Story editor v1
after generation" (navigate scenes and lines, edit text, record), "Regenerate story or one scene, edit line text"
(the edit), the M5 line "Audio items with metadata" (its first slice: recordings as library items); review C4 and C9's
helper ([review](../evaluations/architecture-review-story-foundations.md)). The module `editor` was approved by the
owner on 2026-12-19 ("yes, editor module as described"), the part `recordings` of `audio` on 2026-12-18 (ADR-0019).
Batch plan 8 of 11, after plan 7. Mode **detailed**: a new top-level module, a new database, new native code, a new
cross-module flow.

## Outcome and scope
- **Outcome:**
  - `lib/features/editor/` (layers `domain/`, `presentation/`; no `data/`: it owns no data): `StoryEditorScreen(StoryId)`
    with a session controller (selection, undo and redo, unsaved changes); scenes as a strip, the selected scene's lines
    as big cards; tap a line → its text large, edit it, or record it; "Play from this scene" through the theater;
    "Save" through `stories`.
  - `stories/script/domain/script_edits.dart`: pure edit operations `setLineText`, `attachRecording`,
    `removeRecording` (addressed by `Scene.id` and the step's path), each returning a new script or an `EditRefused`
    reason; the store validates on save as always.
  - `audio/recordings/`: `audio.sqlite` (drift, schema 1: `recordings` with id, name, description, tags, transcript
    (null for now), kind hint, duration, format, trim start/end, origin, created; `recording_tags`), files in
    `<app documents>/audio/` (AAC in `.m4a`, mono), `RecordingCatalog` read port, `RecordSheet` (record, listen,
    re-record, trim with two handles, delete), the Sounds tab body (list, play, name, tags, "Used in", delete behind the
    parent gate naming its users), `ResourceKind.recording` usage through `ResourceUsage`.
  - `theater/performance` implements `TheaterClips` from `RecordingCatalog` (a `ClipRef` holds the recording id).
  - `stories`: `story_uses` indexes recordings; the Stories tab and the review get "Edit" through a `StoryEditing`
    port wired in `lib/app` (like `StoryStage`).
- **Acceptance:** integration test: Stories tab → Edit → scene 2 → tap a line → record (a fake recorder in CI; the real
  one on simulators locally) → listen → save → play the story: the recording plays at that line, every other line
  speaks; the Sounds tab lists the recording with "Used in: <story>"; deleting it asks the parent gate, names the story,
  and the line speaks again; undo and redo in the editor; leaving with unsaved changes asks.
- **Non-goals:** no dragging, sizing or swapping (plan 9); no snippets, imports, music or effects; no transcripts; no
  editor registry; the stage set editor stays in `stories`; no `.story` export of recordings (sharing plan).

## Repository and architecture
- `SayStep.recording: ClipRef?` exists since format v2 (ADR-0022); the runner's clip branch plays a clip from
  `TheaterClips` raced against the stage clock and falls back to the voice (`theater/stage/domain/timeline_runner.dart`
  after plan 2); `ResourceKind.recording` exists in `resources`; `story_uses` and `StoriesResourceUsage` in
  `stories/library`; `usage_wiring.dart` and `stage_wiring.dart` in `lib/app`; the Sounds tab is a placeholder in
  `lib/app/library_home_screen.dart`.
- C4: `_askUsed` in `stories/stage_sets/presentation/stage_set_editor_screen.dart:571-596` compares screens through the
  storage codec (`encodeScreens`); the dirty check likewise (lines 216, 239). C9: `usesOfAll`
  (`drawings/library/presentation/usage_names.dart:16-30`) and `storiesUsing`
  (`stories/stage_sets/presentation/stage_set_users.dart:10-25`) are the same loop.
- Drift databases: `build.yaml` per database, schema dumps in `drift_schemas/<database>/`, migration tests (§8).

```mermaid
%% Level 1 slice after this plan (new: editor; changed: audio gains recordings, theater reads them)
flowchart LR
  shell["app shell"] -- "Edit (StoryEditing wiring), Sounds tab" --> editor["editor (new)"]
  editor -- "load, save, edit operations, validate" --> stories
  editor -- "record sheet, recordings" --> audio
  editor -- "play from a scene" --> theater
  editor -- "figure choosers (plan 9)" --> drawings
  theater -- "recorded clips (TheaterClips)" --> audio
  audio -- "refs, tags, usage" --> resources
  audio -- "microphone" --> device[[Device platform]]
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. `editor` | Top-level module `editor: [theater, stories, drawings, audio, resources]`; owns no data; holds the session only; every rule of a valid story and the edit operations are pure functions in `stories/script`; one editor, no registry (ADR-0023) | Owner 2026-12-19 | owner |
| 2. Entry | `StoryEditing` port in `stories/library/presentation` (`edit(BuildContext, StoryId)`), `storyEditingProvider`, wired in `lib/app` (`editor_wiring.dart` or in `stage_wiring.dart`); the Stories tab's card gets "Edit", the review (plan 7) "Edit" (the draft is already stored) | `stories` must not use `editor` | ADR-0023 |
| 3. Addressing a line | `LinePath(SceneId scene, List<int> steps)` (index path into the timeline, into `TogetherStep`s and a travel's `during`); edits return a new `StoryScript`; refused edits name the reason | Steps have no ids; paths are stable within one session | isaqb |
| 4. Recorder | The `record` package if its licence is allowlisted (check first; AAC-LC in `.m4a`, mono, 44.1 kHz), else an own channel `kritzel/audio/recorder` (`AudioRecorderChannel.swift`/`.kt`, AVAudioRecorder and MediaRecorder) under the home rule; `audio/recordings/data` only; at most 60 s per recording; recording stops on leaving or a call | Licence allowlist; one internal format (FIRST_DRAFT 2026-12-08) | CLAUDE.md |
| 5. Trim | Trim start and end are stored with the recording and honoured by playback (`Clip` gains `start`/`end`); the file is never re-encoded | Re-encoding AAC needs native export code; stored points keep the original. Alternative: cut the file | isaqb |
| 6. Usage and delete | `story_uses` gains recording rows (derived from `SayStep.recording`, written with the story); `audio`'s delete asks `ResourceUsage` and names the stories behind the parent gate, then deletes; a missing clip falls back to the voice (runner, ADR-0022); "Delete all data" later asks `audio` too | ADR-0019, ADR-0020 | ADR |
| 7. Privacy | Recordings never leave the device (no AI, no network; export only in a later `.story` behind the parent gate); never logged; the microphone permission text (plan 6) names recording too | FIRST_DRAFT 2026-12-08, ADR-0019 | ADR |
| 8. C4 | `changedScreens(StageSet stored, StageSet edited, {living})` and the dirty check as pure functions in `stage_sets/domain` over value equality (`StageScreen` gets `==`/`hashCode` if needed), called by the editor widget; the story editor follows the same split from the start | Review C4 | review |
| 9. C9 helper | `usesOfAll(ResourceUsage, refs, {kinds})` in `resources`, used by `drawings`, `stories` and `audio` | Review C9; identical for three users now | review |
| 10. ADRs | ADR-0019 amendment (recordings built: database, files, catalog, trim, delete), ADR-0023 amendment (editor built), ADR-0022 note (`ClipRef` = recording id) | | |

## Owner's answers (revision 2)
- No change beyond the batch's numbering.

## Tasks
### T1 — Edit operations
- Paths: `lib/features/stories/script/domain/script_edits.dart`, the script barrel, unit tests (every operation, every
  refusal, validation after each).

### T2 — `audio/recordings`
- Paths: `lib/features/audio/recordings/**`, `build.yaml`, `drift_schemas/audio/`, generated files, `pubspec.yaml` (the
  recorder, if Decision 4 takes it), `ios/` and `android/` (permissions already from plan 6; a channel only if no
  plugin), unit and data tests (catalog, trim, delete with users), the record sheet's widget tests (phone and tablet).
- Check: `dart run build_runner build` clean; `scripts/check_licenses.sh`; data tests.
- Stop if: no allowlisted recorder exists and the own channel needs more than one file per platform.

### T3 — Theater clips and usage
- Paths: `theater/performance/**` (`TheaterClips` from `RecordingCatalog`), `stories/library/**` (`story_uses` for
  recordings, `StoriesResourceUsage`), `lib/app/usage_wiring.dart` (audio asks `stories`), tests (the runner with a
  real catalog over a temp folder: the clip plays, a missing one speaks).

### T4 — `editor`
- Paths: `lib/features/editor/{editor.dart,domain/…,presentation/…}`, `architecture-rules.json` (`editor`), the
  `StoryEditing` port and wiring, Stories tab "Edit", review "Edit", l10n, widget tests (phone and tablet,
  portrait and landscape).

### T5 — Sounds tab, C4, C9
- Paths: `audio/recordings/presentation/sounds_tab.dart`, `lib/app/library_home_screen.dart`, `stage_sets/domain`
  (Decision 8), `resources` (Decision 9) and their callers, tests.

### T6 — Integration tests
- `integration_test/record_in_place_test.dart` (the acceptance walk; the recorder faked through a provider override in
  CI, real on the local simulators), `integration_test/sounds_test.dart` (list, play, delete with users).

### T7 — Docs
- ADR-0019/0023 amendments, ADR-0022 note, ADR index; `docs/modules/editor.md` (new), `audio.md` ("Recordings (part)",
  data, level 2), `stories.md` (edit operations, `story_uses` for recordings, `StoryEditing`), `theater.md`
  (`TheaterClips` implemented), architecture §3 (microphone), §5 level-1 (`editor` solid) and rows, §8 (privacy:
  recordings; database list: `audio.sqlite`), §12 (recording, trim, story editor, edit operation);
  `CLAUDE.md` "Project specifics" (modules, dependencies, scopes `editor`); `TASKS.md`; `docs/log.md`.

### T8 — Delivery
- Batch pipeline: branch `feat/record-in-place`, `/code-review` medium, the full integration suite locally on an
  iPhone and an iPad simulator (native code or plugin), PR with the results, CI green, merge, next branch
  `feat/manual-adjustment`.

## Verification
All gates of CLAUDE.md "Build & test" (licences included); unit, data, widget and integration tests above; full
Android suite in CI; full iOS suite locally. Owner acceptance (pending, listed in the PR): record a line on the phone
and the tablet, hear it in the show, trim it, delete it from the Sounds tab.

## Authority
Repository edits as listed, including `ios/`, `android/`, `pubspec.yaml`/`pubspec.lock` (the recorder package only if
its licence is allowlisted), `architecture-rules.json`, `CLAUDE.md` "Project specifics". The new module and the
`audio` database are the owner's decisions of 2026-12-18/19. VCS writes as the batch pipeline describes. AI budget:
none. Blocking questions: none.

## Review
Revision 1 — self-review; settled with `isaqb-software-architect` (planning mode); submitted for approval with the
batch.

Approved by the owner 2026-12-19 (revision {r}): "1. ok 2.picture is okay. I approve as proposed".

## Execution notes (nonbinding)
- Start 2026-12-20: branch `feat/record-in-place` from `origin/main` a1d56c9 plus plan 7's two notes commits (kept);
  no uncommitted changes before the first edit. Adjustments to what earlier plans delivered: `story_uses` already
  indexes recordings (`storyUses`, plan story-store) and `StoriesResourceUsage` answers for them, so T3 only wires
  `audio`'s usage; `SceneId` doesn't exist, `LinePath` names the scene by `Scene.id` (a `String`) plus a `travel`
  flag for the travel's `during` steps; there is no "Delete all data" yet (nothing to wire).
- Decision 4: the `record` package (7.2.0, BSD-3-Clause like all its platform packages; `scripts/check_licenses.sh`
  passes; no Play Services, AVFoundation/MediaRecorder underneath), so no own channel.
- T1 done: `script_edits.dart` (`LinePath`, `linesWithPaths`, `lineAt`, `setLineText`, `attachRecording`,
  `removeRecording`, `scriptFromScene` for "Play from this scene"; `EditRefused` with `EditRefusal`: an edit is
  refused when it brings in a blocking rule the script kept before, so a story stored under older limits stays
  editable), 12 unit tests.
- T2 done: `audio/recordings` (`Recording` with stored trim points and `trimmed`, `RecordingCatalog` read port and
  the `RecordingLibrary` store behind it, `Recorder` port; `AudioDatabase` `audio.sqlite` schema 1 with `recordings`
  and `recording_tags`, dump in `drift_schemas/audio/`; `DriftRecordingLibrary` with files `<app documents>/audio/<id>.m4a`
  and a takes folder cleared at open; `RecordRecorder` over `record`, AAC-LC mono 44.1 kHz 64 kbit/s, ends a take the
  system interrupts; `RecordSheet`). `Clip` gained `start`/`end`/`playedLength` (Decision 5); `AudioPlayerPlayback`
  seeks to the start and stops at the end, the runner bounds a clip by its played length. Decision: the sheet works
  on takes; "Use this recording" keeps a take as a new recording (or stores the changed trim of the line's
  recording, in place: overwrite-or-copy for recordings stays later, as the spike said); "Delete recording" removes
  it from the line, the recording stays in the Sounds tab (deleting it there is behind the parent gate). The single
  schema version has no migration test (nothing to migrate; the dump is committed for the first upgrade).
- T3 done: `theater/performance/domain/recorded_clips.dart` (`RecordedClips` from `RecordingCatalog`), the Play path
  passes it with an optional `playback` (`TheaterScreen.playback`, `TheaterStoryStage(playback:)`, for tests);
  `usage_wiring.dart` wires `recordingUsageProvider` to the stories' answer. Tests: the runner with a real library
  over a temp folder (trim honoured, a deleted recording speaks).
- T4 done: `lib/features/editor/` (`EditorSession`, `StoryEditorController`, `StoryEditorScreen` with the line sheet,
  `EditorStoryEditing`), `stories`' `StoryEditing` port (`story_editing.dart`, `UnwiredStoryEditing`,
  `storyEditingOverrides`; `Story.withContent`), `lib/app/editor_wiring.dart` applied in `main.dart`; "Edit" on the
  Stories tab's readable cards (`editStory-<id>`) and in the review (`reviewEdit`; the review reloads the draft when
  the editor closes). Decisions: the editor uses `stories` and `audio` only (theater through `StoryStage.playDraft`,
  drawings with plan 9); recordings made in a session that no stored story uses are deleted when the editor closes
  (`RecordingTidier` in `audio`, asked against the stored stories), so an unsaved or undone take leaves nothing; an
  unchanged text is no edit. Tests: session unit tests, the screen at four sizes, the tab and review "Edit".
- T5 done: `SoundsTab` replaces the placeholder in `library_home_screen.dart` (string `soundsPlaceholder` removed; the
  rename dialog owns its controller, found by its test); C4 `stage_set_changes.dart` (`sameScreen`, `sameScreens`,
  `changedScreens`: structural comparison functions instead of `==`/`hashCode` on the model, which would change the
  identity semantics other code relies on) used by the stage set editor's dirty check and `_askUsed`; C9 `usesOfAll`
  in `resources` (used by `drawings`' tabs, `stories`' `storiesUsing`, `audio`'s Sounds tab). Tests for each. iOS
  microphone text (Info.plist, en/de InfoPlist.strings) names recording lines (Decision 7); Android's `RECORD_AUDIO`
  exists since plan 6.
- T6 written: `integration_test/record_in_place_test.dart` (the acceptance walk, with the Sounds tab's list, rename,
  play and delete with users folded in: decision, one walk instead of a second file `sounds_test.dart`, to spare the
  Android platform run; the recorder is a stand-in writing a file, `--dart-define=KRITZEL_REAL_RECORDER=true` uses the
  device's microphone). `library_views_test.dart` expects the `SoundsTab`.
- T7 done: ADR-0019 and ADR-0023 amendments, ADR-0022 note, ADR index; `docs/modules/editor.md` (new) and the modules
  index; `audio.md` (part `recordings`, level 2 solid), `stories.md` (edit operations, `StoryEditing`, C4),
  `theater.md` (`RecordedClips`, trimmed clips), `resources.md` (`usesOfAll`), `drawings.md`; architecture §3
  (microphone), §4, §5 level 1 (`editor` solid, `editor → stories`, `editor → audio`; `audio → resources` "refs, tags,
  usage") and rows, §8 (recordings' privacy; `audio.sqlite`), §9, §11, §12; `CLAUDE.md` "Project specifics"; `TASKS.md`;
  `docs/log.md`. Docs validator conformant (the 2 known warnings).
- T8 checks: all gates local (format, analyze, `build_runner` no diff, full `flutter test` 2753 passed / 9 skipped
  before the review fixes, boundaries and SPDX 0, docs validator conformant). `/code-review` medium on the branch:
  6 findings, all confirmed and fixed with tests: an interrupted take kept counting (the `Recorder` port gained
  `interrupted`); the review's change round was cleared when the editor closed without saving (reloads only when
  `updatedAt` changed); a changed trim wrote the shared recording at once (now a copy, `RecordingLibrary.duplicate`,
  `isNew: true`, so undo, "Discard" and other stories are safe); a second save returned while one was in flight and
  the tidier could delete a new recording before it (save waits and saves again; close waits); "Delete" after
  "Record again" removed the line's recording (it now throws the take away and shows the recording again); unwired
  usage let the tidier delete used recordings (unwired now can't answer, so it keeps). The first iOS phone run found
  the editor squeezed by the closing keyboard (`resizeToAvoidBottomInset: false`, focus dropped when the line sheet
  closes).
- `record_in_place_test.dart` passes on an iPhone 18 Pro simulator clone (iOS 27.2). Intent: push `feat/record-in-place`
  and open the PR; then the full iOS suite locally on an iPhone and an iPad simulator clone.
- PR #134 opened (head 981c0a8); `main` moved on (#131, #132), so the PR conflicted in `docs/log.md`: merged
  `origin/main` (both log entries kept; main changed only docs, `scripts/` and `tool/`). Intent: push the merge.
- Merge pushed: head e638e8b, PR #134 (https://github.com/AlSherif/kritzel-theater/pull/134) mergeable; CI 50588598796,
  Platform 50588598745 (Android, `make_story_test` included) and CLA 50588597571 green. Full iOS suite on simulator
  clones (iOS 27.2): iPad Pro 13-inch 23/23; iPhone 18 Pro 21/23, both failures also without this branch:
  `ai_scan_test` (nightly issue #68) and `make_story_test`'s "new story from this" tap (covered, "would not hit test";
  the same on `main` a1d56c9 on the same simulator, passes on Android and the iPad), filed in `TASKS.md`. PR body
  updated with these results and links at e638e8b. Clones and the comparison worktree deleted. Left: merge after the
  owner's or orchestrator's go, then the batch close to `feat/manual-adjustment`.
- Merged PR #134 with a merge commit (`369217e`, head `e638e8b`, CI, Platform and CLA green); the branch
  `feat/manual-adjustment` created from `main` with this plan's notes commit cherry-picked.
- Done: merged as PR #134 on 2026-12-20; the owner's device checks (record, trim, hear and delete a line on a phone
  and a tablet) are open. Not to be resumed.
