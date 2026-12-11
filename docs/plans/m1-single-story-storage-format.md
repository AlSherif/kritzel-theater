---
type: Plan
title: "M1 · Single plan · Story model and storage format v1 in stories"
description: Story with metadata and sealed StoryContent (ScriptedStory) in stories/domain, plus the versioned storage format v1 (codec, JSON Schema, good and bad fixtures) in stories/data.
tags: [plan, stories, story-model, storage-format, m1]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-08T13:00:00Z }
contract_version: 3
plan_id: story-storage-format
milestone: M1
batch: "none (single plan)"
revision: 1
mode: detailed
baseline: 7da60919040a92b9771e547e3c32b54f49cf7193
---
# M1 · Single plan · Story model and storage format v1 in stories

Ticket: none (the project uses no ticket system). TASKS.md, M1, second task: "`Story` + sealed `StoryContent`
(`ScriptedStory`) in `stories`; storage format v1 codec + JSON Schema + good/bad fixtures". Mode **detailed**: this
defines the persisted format every saved story and `.story` file will use (CLAUDE.md hard rule: later changes need a
version bump, schema, fixtures and a migration), and it adds a dev dependency.

## Outcome and scope
- **Outcome:** `stories` has the `Story` domain model (ADR-0003) and a codec for the storage format v1 that turns a
  `Story` into JSON and back, losslessly for everything the model can hold. A JSON Schema documents v1; good fixtures
  pass and bad fixtures fail both the schema and the codec.
- **Acceptance:** good fixtures round-trip as JSON values (decode → encode equals the parsed fixture); every bad
  fixture is rejected with the expected problem and JSON path; schema and codec agree on every fixture; all project
  gates pass.
- **Non-goals:** no drift database, no save/load or id generation (later task, added to TASKS.md under M4); no `.story`
  zip bundle (M5); no LLM format (M4); no UI or l10n; no change to `story_script` or any other module.

## Repository and architecture
- Module `lib/features/stories/` (empty today: barrel `stories.dart` with doc comment only, empty `domain/`, `data/`,
  `presentation/`). Allowed dependency `stories → story_script` already exists; this task uses only that one.
- Layer rules (CLAUDE.md, architecture §5): `domain/` pure Dart (no Flutter, plugins, `dart:io`, `lib/core`); it may
  import the `story_script` barrel. `data/` is private: the barrel never exports it. Tests may import
  `package:kritzel_theater/features/stories/data/...` directly (the boundary check skips `test/`).
- Script model to serialize: `lib/features/story_script/` (merged in PR #1; see `docs/modules/story_script.md`). The
  codec must cover every public type: cast, `Voice`, scenes, `SceneTransition` (`Cut`, `Fade`, `Curtain`, `Pan`),
  `Backdrop` (`ImageBackdrop`, `CanvasBackdrop`), `Fill` (`SolidFill`, `GradientFill`), `BackdropItem`, `Placement`,
  `StagePoint`, `Travel`, all `TimelineStep`s incl. `TogetherStep` and `SayStep.recording`, ids `RoleId`, `FigureRef`,
  `DrawingRef`, `MediaRef`.
- Tests use `flutter_test`; fixture files are read with `dart:io` `File` relative to the repository root (`flutter test`
  runs there). The network guard (`test/architecture/network_guard_test.dart`) scans only `lib/`, and reading files is
  not a network API.
- `pubspec.lock` is tracked. `scripts/check_licenses.sh` checks only `direct-main` and `transitive` dependencies;
  `very_good` is installed locally (`~/.pub-cache/bin`).

### Domain (`lib/features/stories/domain/story.dart`, new; binding signatures)
```dart
extension type const StoryId(String value) {}

class Story {                      // non-const: copies tags with List.unmodifiable
  Story({required this.id, required this.title, required this.language, required this.createdAt,
         required this.updatedAt, List<String> tags = const [], required this.content});
  final StoryId id;
  final String title;
  final String language;           // BCP 47 tag of the story text, e.g. "de", "en"
  final DateTime createdAt;        // the codec stores and returns UTC
  final DateTime updatedAt;
  final List<String> tags;         // for search
  final StoryContent content;
  Set<FigureRef> get figures => content.figures;   // unmodifiable
}

sealed class StoryContent { const StoryContent(); Set<FigureRef> get figures; }

final class ScriptedStory extends StoryContent {
  const ScriptedStory(this.script);
  final StoryScript script;        // raw, not ValidScript: see Decisions
  // figures: every FigureRef the script uses, in order of first appearance: cast figures in cast order, then per scene
  // the canvas items of its backdrop, then of its travel tile. Unmodifiable (e.g. Set.unmodifiable of a LinkedHashSet).
}
```
Barrel `lib/features/stories/stories.dart`: `export 'domain/story.dart' show ScriptedStory, Story, StoryContent, StoryId;`
and a doc comment update. No `data/` export.

### Storage format v1 (binding)
Envelope and story:
```json
{
  "format": "kritzel-theater.story",
  "version": 1,
  "story": {
    "id": "s-1", "title": "Der Fuchs", "language": "de",
    "createdAt": "2026-12-08T10:00:00.000Z", "updatedAt": "2026-12-08T10:05:00.000Z",
    "tags": ["fox"],
    "content": { "type": "scripted", "script": { "cast": [], "scenes": [] } }
  }
}
```
Rules:
- **Every key is always written and required on read**, including nullable ones written as `null` (`scene.travel`,
  `say.recording`). The codec never fills in model defaults: a stored story must not change when a default in code
  (e.g. `TimingDefaults`) is tuned later. **Unknown keys are rejected** (`additionalProperties: false`).
- **Structural only:** the codec checks JSON shape and types, not script rules. Values the model can hold but
  `validateScript` rejects (empty ids, x = 2.0, negative durations, nested `together`, unknown roles) are stored and
  loaded as they are.
- **Types:** ids and text are strings (may be empty); durations are integers in milliseconds, key `durationMs`
  (encoder writes `inMilliseconds`, dropping sub-millisecond parts; may be negative); counts (`times`, `turns`,
  `screens`) are integers. For durations and counts the decoder accepts a JSON integer or a number without fractional
  part (`2.0`, which `jsonDecode` returns as `double`; JSON Schema also treats it as an integer) and rejects `2.5`; the
  encoder always writes `int`s. Other numbers (`x`, `y`, `scale`, `factor`, `pitch`, `speed`) accept any JSON number and
  decode to `double`. Colors are strings `#AARRGGBB` (encoder: uppercase; decoder: either
  case). Dates are ISO 8601 strings ending in `Z` (encoder: `toUtc().toIso8601String()`); anything else is rejected.
  Enums are lowercase strings: facing and sides `"left" | "right"`.
- **Non-finite numbers:** JSON can't hold NaN or infinity; `encodeStory` throws `ArgumentError` naming the path. Such
  values never reach a save, because `validateScript` rejects them.
- **Sealed types** are objects with a `"type"` discriminator:

| Model | JSON |
| --- | --- |
| `ScriptedStory` | `{"type":"scripted","script":Script}` |
| `StoryScript` | `{"cast":[CastMember],"scenes":[Scene]}` |
| `CastMember` | `{"id","name","figure","voice":{"pitch","speed"}}` |
| `Scene` | `{"id","transition","backdrop","onStage":[Placement],"travel":Travel\|null,"timeline":[Step]}` |
| `Cut` / `Fade` / `Curtain` | `{"type":"cut"}` / `{"type":"fade","durationMs"}` / `{"type":"curtain","durationMs"}` |
| `Pan` | `{"type":"pan","toward","durationMs"}` |
| `ImageBackdrop` | `{"type":"image","drawing"}` |
| `CanvasBackdrop` | `{"type":"canvas","fill","items":[{"figure","at","scale","facing"}]}` |
| `SolidFill` / `GradientFill` | `{"type":"solid","color"}` / `{"type":"gradient","top","bottom"}` |
| `Placement` | `{"role","at","facing"}`; `StagePoint` = `{"x","y"}` |
| `Travel` | `{"tile":Backdrop,"screens","toward","durationMs","during":[Step]}` |
| `SayStep` | `{"type":"say","speaker","text","recording":string\|null}`; speaker `{"type":"narrator"}` or `{"type":"role","role"}` |
| `EnterStep` / `ExitStep` / `MoveStep` | `{"type":"enter","role","to","from","durationMs"}` / `{"type":"exit","role","toward","durationMs"}` / `{"type":"move","role","to","durationMs"}` |
| `WaitStep` | `{"type":"wait","durationMs"}` |
| `BounceStep` / `WiggleStep` / `SpinStep` / `FlipStep` / `ScaleStep` | `{"type":"bounce","role","times","durationMs"}` / `{"type":"wiggle","role","durationMs"}` / `{"type":"spin","role","turns","durationMs"}` / `{"type":"flip","role","durationMs"}` / `{"type":"scale","role","factor","durationMs"}` |
| `TogetherStep` | `{"type":"together","steps":[Step]}` (recursive) |

### Codec (`lib/features/stories/data/story_storage_codec.dart`, new; binding signatures)
```dart
const storyFormatId = 'kritzel-theater.story';
const storyFormatVersion = 1;

Map<String, Object?> encodeStory(Story story);   // a JSON value tree; callers use dart:convert jsonEncode
Story decodeStory(Object? json);                 // input as returned by jsonDecode; throws StoryFormatException

enum StoryFormatProblem { notAStory, newerVersion, invalid }

final class StoryFormatException implements Exception {
  const StoryFormatException(this.problem, this.path, this.message);
  final StoryFormatProblem problem;
  final String path;     // JSON path of the offending value, e.g. r'$.story.content.script.scenes[0].timeline[2].durationMs'
  final String message;  // English, for logs and tests; never contains story text
}
```
Decode order: root must be a JSON object, else `notAStory` at `$`; `format` must equal `storyFormatId`, else
`notAStory` at `$.format`; `version` must be an integer, else `invalid` at `$.version`; `version > storyFormatVersion`
→ `newerVersion` at `$.version`; `version < 1` → `invalid` at `$.version`. Then a private migration step that upgrades
older versions to the current one (empty for v1; v2 adds its `v1 → v2` step there); then the v1 mapping, where any shape
or type error is `invalid` at the path of the offending value (a missing key: the path of that key; an unknown key: the
path of that key). The first error found throws; no error collection. Story text never goes into `message` (privacy
rule: no logging of story text). Private helpers and file splits inside `data/` are up to the executor.

### JSON Schema (`lib/features/stories/data/schema/story.v1.schema.json`, new)
Hand-written, describing exactly the rules above: `$schema` of the newest draft the chosen validator supports (prefer
2020-12), `$id` `urn:kritzel-theater:story-format:v1`, `$defs` per model type, `required` = all keys,
`additionalProperties: false` everywhere, `"version": {"const": 1}`, `"format": {"const": "kritzel-theater.story"}`,
integers as `"type": "integer"`, colors `"pattern": "^#[0-9A-Fa-f]{8}$"`, dates `"type": "string"` with
`"pattern"` requiring a trailing `Z` (format assertions are not relied on), step and backdrop variants via `oneOf` with a
`"type"` `const` each, recursive `together` via `$ref`. No range constraints (rules belong to `validateScript`).

### Diagram
Data flow after the change (new parts green; copied without colors into the stories module page in T4):
```mermaid
flowchart LR
  json[("storage JSON v1")] -->|decodeStory| codec["stories/data story_storage_codec"]:::new
  codec -->|encodeStory| json
  schema["story.v1.schema.json"]:::new -. documents, checked in tests .- json
  codec --> story["Story + ScriptedStory (stories/domain)"]:::new
  story --> script["StoryScript (story_script)"]
  script -->|"validateScript, at save and play"| valid["ValidScript"]
  valid --> theater["theater (later task)"]
  classDef new fill:#d4f8d4,stroke:#2e7d32
```
Green = new in this task. Look at where validation sits: after loading, not inside the codec. No module, module
dependency or external system is added, so the level-1 diagram is unchanged.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| Script in a story | `ScriptedStory` holds a raw `StoryScript`; rules are checked at save (later task) and play (`ValidScript` gate) | A stored story that breaks a later, tighter limit still loads and can be repaired. Holding `ValidScript` was rejected: tightening a `ScriptLimits` value would make saved stories unloadable | owner, 2026-12-08 |
| Schema check | Real validation in tests with a schema-validation dev dependency; good fixtures pass, bad fail, both against schema and codec | Keeps schema and codec from drifting (ADR-0003: schema is the fixture reference). A hand-checked schema was rejected | owner, 2026-12-08 |
| Persistence | Not in this task; TASKS.md M4 gets "story store in `stories.sqlite` (drift), validate before save" | Keeps this task to model and format; drift adds packages and code generation | owner, 2026-12-08 |
| Delivery | Branch, commits, push, one PR (see T6) | Same as the script-model task | owner, 2026-12-08 |
| Explicit fields, no defaults | Every key written and required; no defaults on read; unknown keys rejected | Stored stories don't change when code defaults are tuned; typos in hand-written or imported files fail loudly; schema stays simple (all required) | planner |
| Structural codec | Codec checks shape and types only; `validateScript` owns rules | Faithful round trip of anything the model holds; one place for rules (ADR-0003) | planner |
| Durations | Integer milliseconds, `durationMs` | Readable, integer-safe in JSON; sub-millisecond precision has no use | planner |
| Colors | `#AARRGGBB` string | Readable and editable; ints near 2^32 are opaque | planner |
| Speaker | `{"type":"narrator"}` / `{"type":"role","role"}` | Same discriminator pattern as all sealed types; no clash with a role named "narrator" | planner |
| Errors | `StoryFormatException` with problem kind and JSON path, first error only | `newerVersion` lets the UI say "update the app"; the path makes bad files debuggable | planner |
| `Story.figures` | Derived from the content (cast, then backdrop and tile items), not stored | One source of truth; a future `StoryContent` kind defines its own | planner |
| Format id | `"format": "kritzel-theater.story"` plus integer `version` envelope | Recognizes foreign JSON early; migrations work on the whole document | planner |
| ADR | New ADR-0006 for the storage format rules (explicit fields, structural decoding, rules at save and play) | Persisted-contract decisions with long consequences; ADR-0003 left these details open. It refines ADR-0003's "validated before the editor sees it": the editor gets the story together with its validation result | planner |

## Tasks
### T1 — Story domain model
- Behavior: as in *Domain*; `tags` copied unmodifiable; `figures` as specified, unmodifiable.
- Paths: `lib/features/stories/domain/story.dart` (new, SPDX header), `lib/features/stories/stories.dart` (exports,
  doc comment).
- Check: `flutter analyze` → no issues.

### T2 — Dev dependency for schema validation
- Behavior: add a JSON Schema validator as a **dev** dependency with `flutter pub add --dev json_schema` (pub.dev),
  version as resolved; it must support draft 2020-12 or draft 7 and `$ref`/`$defs` (or `definitions`).
- Before keeping it: check the licence of the package and every package it pulls in with
  `very_good packages check licenses --dependency-type=direct-dev --allowed="MIT,BSD-2-Clause,BSD-3-Clause,Apache-2.0,MPL-2.0,Zlib,ISC"`
  and `scripts/check_licenses.sh`, both must pass; if `very_good` can't judge one, read its LICENSE in `~/.pub-cache`.
- Paths: `pubspec.yaml`, `pubspec.lock`.
- Stop if: the licence isn't on the allowlist, the package can't validate the schema features above, or resolution
  changes any existing dependency's version. Report with the alternatives (another validator package, or the
  hand-checked schema the owner rejected) instead of picking one.

### T3 — Storage codec, schema, fixtures
- Behavior: as in *Storage format v1*, *Codec* and *JSON Schema*.
- Paths: `lib/features/stories/data/story_storage_codec.dart` (new; helper files inside `lib/features/stories/data/`
  allowed), `lib/features/stories/data/schema/story.v1.schema.json` (new), fixtures under
  `test/fixtures/stories/v1/good/` and `test/fixtures/stories/v1/bad/` (new, pretty-printed JSON, 2-space indent).
  Good fixtures are written in the encoder's canonical form, so the round trip compares equal: dates with milliseconds
  (`2026-12-08T10:00:00.000Z`), uppercase colors, integer durations and counts.
- Good fixtures: `minimal.json` (one scene, cut, paper canvas, one wait step, empty cast and tags); `full.json` (every
  type and variant in the table: all transitions incl. pan, image and canvas backdrops, solid and gradient fills, items,
  placements, a travel with `during` steps, every step type, narrator and role speakers, a `recording`, a `together`
  group); `invalid_script.json` (structurally fine but fails `validateScript`: a pan on the first scene and an unknown
  role).
- Bad fixtures, one defect each, with the expected problem and path in the test: `not_an_object.json` (`[]` →
  `notAStory`, `$`), `wrong_format.json` (`notAStory`, `$.format`), `missing_version.json` (`invalid`, `$.version`),
  `newer_version.json` (version 2 → `newerVersion`, `$.version`), `unknown_content_type.json` (`"video"`),
  `unknown_step_type.json` (`"dance"`), `missing_key.json` (an enter step without `durationMs`),
  `wrong_type.json` (`"durationMs": "1500"`), `fractional_count.json` (`"times": 2.5`; the codec test also checks that
  `"times": 2.0` decodes to 2), `unknown_key.json` (extra key on
  a placement), `bad_color.json` (`"#FFF"`), `local_date.json` (`createdAt` without `Z`), `bad_enum.json`
  (`"facing": "up"`), `null_list.json` (`"timeline": null`).
- Depends on: T1 (T2 only for T4's schema test).
- Check: `flutter analyze` → no issues.

### T4 — Tests
- Paths: `test/features/stories/story_test.dart`, `test/features/stories/story_storage_codec_test.dart`,
  `test/features/stories/story_schema_test.dart` (new; a shared helper in the same folder is allowed).
- `story_test.dart`: `figures` order and deduplication across cast, backdrop items and travel tiles; `figures` and
  `tags` unmodifiable; caller's tag list changes don't leak in.
- `story_storage_codec_test.dart`: each good fixture: `encodeStory(decodeStory(json))` equals the fixture JSON;
  a story built in Dart that covers every type round-trips (`encode → jsonEncode → jsonDecode → decode → encode` equals
  the first encode); spot checks of decoded values (UTC dates, double coordinates, durations, `null` travel and
  recording, both speakers); `invalid_script.json` decodes and `validateScript` returns `InvalidScript`; every bad
  fixture throws `StoryFormatException` with the listed problem and exact path; the encoder writes every key including
  `null`s, `int` counts and durations, uppercase colors and `Z` dates; a non-finite coordinate makes `encodeStory` throw
  `ArgumentError`; exception messages contain no story text (check with the `title` and a line text of `full.json`).
- `story_schema_test.dart`: the schema itself loads; every good fixture is valid; every bad fixture is invalid; the
  encoded Dart-built story from the codec test is valid.
- Depends on: T2, T3.
- Check: `flutter test test/features/stories` → all pass.

### T5 — Docs, ADR and roadmap
- `docs/architecture/adr/0006-story-storage-format.md` (new, `type: Decision`, status accepted with the plan's
  approval): context, the options considered (explicit vs defaulted fields, structural vs validating decode,
  `StoryScript` vs `ValidScript` in `ScriptedStory`), the decision as in *Decisions*, consequences (verbose files,
  version bump for any format change, loading never rejects a story for rule reasons, validation result travels with
  the story to the editor). Add it to `docs/architecture/adr/index.md` and architecture §9.
- `docs/modules/stories.md`: public interface (`Story`, `StoryContent`, `ScriptedStory`, `StoryId` now; screens later),
  storage format v1 section (envelope, rules, link to the schema file and ADR-0006), the diagram above without colors,
  invariant "loading checks the format only; rules are checked at save and play"; update `generated`.
- `docs/architecture/architecture.md`: §5 table row for `stories` (public interface adds the `Story` model);
  `generated`.
- `docs/plans/index.md`: add this plan. `docs/log.md`: dated entry.
- `TASKS.md`: link this plan on the task line and tick it; add under M4 "Story store: save/load stories in
  `stories.sqlite` (drift) through the storage codec, `validateScript` before save".
- Check: `.venv/bin/python .claude/skills/validate/scripts/okf_validate.py docs` → conformant, no new warnings.

### T6 — Delivery
- Branch `feat/story-storage-format` from `main` (at the baseline or a later `main` that doesn't touch the planned
  paths). Before the first commit, if this plan file is still uncommitted, it goes into the first commit with
  `docs: add story-storage-format plan`.
- Commits (Conventional Commits, English, attribution line as the session requires, files staged by path, never
  blanket): `build(deps): add json_schema as dev dependency` (pubspec files), `feat(stories): add Story model and
  storage format v1` (code, schema, fixtures, tests), `docs: …` (T5).
- After all checks in *Verification* pass: push the branch to `origin`, then open one PR to `main` with
  `GH_CONFIG_DIR="$HOME/.config/gh-private" gh pr create` (check `gh api user --jq .login` prints `AlSherif` first);
  title in Conventional Commits form, description written with the `pr-summary` skill. Report the PR URL.
- Stop if: a check fails and can't be repaired within the plan, or the `gh` account isn't `AlSherif`.

## Verification
All in the repository root, with Flutter on PATH (see CLAUDE.local.md):
```bash
dart format --output=none --set-exit-if-changed lib test   # exit 0
flutter analyze                                            # No issues found
flutter test                                               # all pass, network guard included
python3 scripts/check_boundaries.py                        # 0 violations; stories uses only story_script
python3 scripts/check_spdx.py                              # 0 files without header (JSON files are not checked)
scripts/check_licenses.sh                                  # passes (shipped dependencies unchanged)
.venv/bin/python .claude/skills/validate/scripts/okf_validate.py docs   # conformant
```
Plus T2's `direct-dev` licence check. CI runs the same gates on the PR (deferred acceptance; the executor reports the
PR, it doesn't wait for or act on CI).

## Authority
Edits to the paths in T1–T5 and adjacent tests and fixtures under `test/features/stories/` and
`test/fixtures/stories/`; the checks above and their ordinary local outputs. Agreed extensions (owner, 2026-12-08):
- **Dependency:** one dev dependency for JSON Schema validation (`json_schema` from pub.dev, or stop per T2), its
  download through `flutter pub add`/`flutter pub get`, and the resulting `pubspec.yaml`/`pubspec.lock` change. No
  other dependency changes, no global installs.
- **VCS and remote:** T6 only: branch `feat/story-storage-format`, commits, push of that branch to `origin` (GitHub,
  `AlSherif/kritzel-theater`), one PR to `main`.

No merge, no push to `main`, no force push. Stop and ask before touching another module's code. Blocking questions: none.

## Review
Approved by the owner: revision 1, 2026-12-08.

Revision 1 — owner's answers (raw script in `ScriptedStory`, schema checked with a dev dependency, persistence later,
branch + PR delivery) recorded; self-reviewed; submitted for approval.

## Execution notes (nonbinding)
- Pre-existing changes at start: none (only this plan file, untracked). Branch `feat/story-storage-format` created; plan committed as `b0cf46a`.
- T1 done: `stories/domain/story.dart`, barrel export; analyze clean.
- T2 done: `json_schema ^5.2.2` (dev); adds http, http_parser, logging, quiver, rfc_6901, typed_data, uri, web (all transitive of the dev dep); no existing version changed; direct-dev and transitive licence checks and `scripts/check_licenses.sh` pass.
- T3 done: codec, schema (draft 2020-12), 3 good + 14 bad fixtures; removed the now-unneeded `.gitkeep` in `stories/domain` and `stories/data`.
- T4 done: `flutter test test/features/stories` → 55 passed.
- T5 done: ADR-0006, stories module page, architecture §5/§9, ADR and plan indexes, log, TASKS.md; okf validator conformant (only the pre-existing FIRST_DRAFT.md link warning).
- T6: commits `9ddc12c` (build deps), `e9b157d` (feat), `c7ed114` (docs). All *Verification* gates passed on the final state (106 tests). Next: push `feat/story-storage-format` to `origin` (GitHub `AlSherif/kritzel-theater`), one PR to `main`.
- Note: during T5 a temporary `git worktree` (baseline checkout in the session scratchpad) was created by mistake and removed right away; no refs were created.
- Pushed `feat/story-storage-format`; PR https://github.com/AlSherif/kritzel-theater/pull/2 to `main` (CI pending).
- Done: ready-for-review, 2026-12-08. Plan kept in `docs/plans/` per CLAUDE.md. Not to be resumed.
