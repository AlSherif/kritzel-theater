---
type: Plan
title: "M4 · Single plan · What the AI asks for, and test stories on a test phone"
description: "Two small parts the owner asked for on 2026-12-22, right after the batch 'Lighting & looks' and before tablet-effects. (a) What the story writer's AI asks for that the app lacks (unknown look ids, transition and colour words, actions, effects without a kind) is counted per story write: each live check's report lists it with counts, and the app keeps a local list on the device (kind, word, count; never story text, prompts, images or names), shown behind the parent gate in the settings hub with Copy and Clear. The list is a new small part `ai_wishes` of `stories`, fed by the one write path WriteStory through a port. (b) A debug-build-only developer entry loads a test pack of writer stories into the library, so the looks play in the real app on a test phone instead of the developer player. The pack holds stories only: they are written on the sample pack's drawings and stage sets, which every device already has, so no image is in the pack. The pack is pushed from the host into the app's documents folder by a script. Nothing of it is an asset; the developer entry is compiled out of release builds, and a guard test plus a release-APK check prove it. 0 USD, or up to 0.10 USD to write the test stories again if the owner says yes (Q1)."
tags: [plan, stories, writing, ai, privacy, settings, debug, samples, tool, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-22T16:00:00Z }
contract_version: 3
plan_id: ai-wishes-and-test-stories
milestone: M4
batch: "Single plan"
revision: 1
mode: detailed
baseline: e1e194b
---
# M4 · Single plan · What the AI asks for, and test stories on a test phone

Ticket: none. `TASKS.md`, M4, the two lines "Small single plan right after the batch "Lighting & looks", before
tablet-effects", parts (a) and (b). The owner, 2026-12-22:
- "let'S log the looks and other missing things that the ai requests, that could be a hint for additional options are
  worth adding."
- "Also will the stories be added on the phone as example stories? that would be better than using the demo player."
- On the proposed approach: "yes plan as recommended".

Mode **detailed**: the plan adds a new part of `stories` with its own stored data, a new port on `WriteStory`, a new
screen behind the parent gate, a privacy rule (what may be recorded) and a debug-only code path with a release guard.

**When and where:** right after the batch "Lighting & looks" (closed 2026-12-22), before
[tablet-effects](m4-single-tablet-effects.md). Worktree `../kritzel-theater-next`, branch
`feat/ai-wishes-and-test-stories` from `origin/main`. The baseline is `e1e194b`; if `main` moved, the session adapts
paths to what is there and records each adjustment in the execution notes.

## Outcome and scope
**(a) What the AI asks for** ("AI wishes"):
- Every story the writer returns carries the list of things its AI asked for that the app doesn't have. In the
  language of the code, these are `AiWish` values: a kind and, where safe, a word.
- The app counts them on the device. Each story write counts a (kind, word) pair at most once, so the count means
  "asked for in N stories".
- Settings hub → "What the AI asked for" shows the list (kind, word, count, since when), with **Copy** (plain text to
  the clipboard) and **Clear** (after a confirmation).
- Each writer live check's report lists the same pairs with counts. This plan adds the table to
  `docs/evaluations/looks.md` for the writer-looks rounds 1 and 2, made from their committed JSON at 0 USD.

**(b) Test stories on a test phone:**
- In a **debug build** only, the settings hub has a "Developer" entry. Its "Load test stories" button does three
  things:
  - it removes the test stories loaded before;
  - it puts the app's own sample drawings and stage sets back where they are missing;
  - it installs the test pack's stories (and its one extra stage set) from the app's documents folder into the
    library.
- The stories show under the samples. They play on the real stage with their looks.
- The pack is built offline by a tool from kept writer answers and pushed to a phone, simulator or emulator by one
  script.

**Acceptance:**
- A story written with an unknown weather word (e.g. `aurora`) puts "Weather · aurora · 1" in the list. In the
  integration test the story is written through the fake gateway.
- Words that appear in the story's or the family's texts are never stored by name.
- A release build contains neither the developer code nor any test pack.
- `scripts/push_test_pack.py` plus "Load test stories" puts the pack's stories into the library of an Android
  emulator, and they play.

**Non-goals:**
- No wishes from the AI scan or "Ask the AI again" (a follow-up line).
- No share sheet (Copy only; no new dependency).
- Nothing is sent anywhere.
- No change to the writer's prompt, format or repair round.
- No `.story` import (its own plan before the beta).
- No release-build job in CI (a follow-up for the build-flavours plan).

## Repository and architecture
Evidence (at `e1e194b`):
- **The writer counts today, but by sentence:** `OpenRouterScriptAuthor._author` puts counts into
  `AuthoredStory.needs` (`Map<String, int>`). This happens in `lib/features/stories/writing/data/openrouter_script_author.dart`:
  - `'an unknown look id (kept)'`, from `unknownLookIds` in `stories/script` (`look_choices.dart`, `UnknownLookId`);
  - `'a staging hint left after the repair'`;
  - the format needs of the mapping, through `StagingReport.need` in `data/llm/staging_mapping.dart` (`_named`,
    `changeOf`, `lookIdOf`) and `need` in `data/llm/story_llm_mapping.dart`. Examples: `a transition word "$word"`,
    `an unknown mood`, `an unknown action "…"`, `a stage effect the stage has no kind for`.
- **The needs are not safe to store:** they are free sentences, and some carry the AI's raw words. Round 1 of the
  writer-looks live check counted `a transition word "und"`, `"Kiste"` and `"Zimmer"`: story words Muse wrote into
  the opening and closing (see `docs/evaluations/looks/written/round-1.json`). So the app needs a structured record
  with a privacy filter, not the `needs` strings.
- **The app never reads `needs`:** only the evals do (`test/eval/story_eval.dart` writes `'needs'` per job).
- **One write path:** every app write and change round goes through `WriteStory`
  (`writing/domain/write_story_use_case.dart`):
  - the maker (`story_maker_controller.dart`: `write`, `change`, `keep`, `applyChange`);
  - both one-tap ways (`one_tap/domain/one_tap_story_use_case.dart` uses `WriteStory`);
  - "Change this story" (the change round, `WriteStory.change`).
  `keep` and `applyChange` take an `AuthoredStory` that `write`/`change` already received. Translation
  (`TranslateStory`) produces no looks. The sample build (`tool/sample_stories/`) and the evals call
  `OpenRouterScriptAuthor` directly; they don't touch the device list.
- **Small device data uses `shared_preferences`:** `writing/data/create_story_choices.dart` (key
  `stories.createStory.*`) and `lib/app/sample_install.dart` (`PreferencesSampleMemory`).
- **The settings hub** is `lib/app/settings_screen.dart`. It sits behind the parent gate (`_openSettings` in
  `lib/app/app.dart`) and links module screens (`StageSettingsScreen` from `theater`, `AiSettingsScreen` from
  `ai_access`). The app has no developer settings yet, and no `kDebugMode` in `lib/`. `tool/story_player_main.dart`
  and `tool/marionette_main.dart` guard on `!kDebugMode`.
- **The sample install can be reused:** `lib/app/sample_install.dart` has `SampleManifest`, `installSamples(manifest,
  files:, drawings:, stories:, memory:)`, `runSampleInstall` and `homeSampleStory`, over the ports `SampleDrawings`
  (`drawings`) and `SampleStories` (`stories/library`).
  - `PackSampleStories.install` saves a story only when it carries the `sample` mark and origin demo, and isn't
    stored already.
  - `SampleStageSets.install` installs stage set files from the same `stories/` folder.
- **The sample pack ships with the app** (`assets/samples/`, owner 2026-12-19, FIRST_DRAFT.md "Sample stories": the
  six real photos as samples "for now"). It is built by `tool/sample_stories/` (`sample_build.dart`:
  `SampleLibraries`, `buildSampleDrawings`, `installDrawings`, `makeStageSets`, `writeStories`, `storyFiles`,
  `writePack`; `sample_recipe.dart`: `PhotoRecipe`, `StageSetRecipe`, `StoryRecipe`). The kept answers are outside
  the repository in `../kritzel-theater-evaldata/samples/`.
- **The writer-looks live check's stories are gone:** `round-*.json` names `build/eval/writer-looks/scripts/…`
  (gitignored), and that folder exists in no worktree any more. Its stories also used the eval's own material
  (`test/eval/story_inputs.dart`: figure ids `<photo>/<finding>`, plates `plate:<photo>`), not ids a device has.
  So the test pack is written on the sample pack's material (Decision 7). This needs a new writing run (Q1).
- **System marks are open words** (`resources/domain/system_marks.dart`, ADR-0026). A `test` mark is kept and
  ignored by the app.
- **The parts map** is in `architecture-rules.json`, `parts.stories`, with the level-2 diagram in
  `docs/modules/stories.md`. `writing` has 9,763 lines, past D9's mark (TASKS, the architecture review).

**Design (settled):**

1. **The part `ai_wishes`** (new, `lib/features/stories/ai_wishes/`), the bottom of the parts map next to `script`.
   It uses no other part. It owns the wishes model, the port, the store and the screen.
   - `domain/ai_wish.dart` (pure):
     ```dart
     /// Open like SystemMark (ADR-0026): unknown kinds read from storage are kept and shown by their word.
     extension type const AiWishKind(String name) {
       static const weather = AiWishKind('weather'), time = AiWishKind('time'),
           mood = AiWishKind('mood'), season = AiWishKind('season'),
           variant = AiWishKind('variant'), colour = AiWishKind('colour'),
           wash = AiWishKind('wash'), particles = AiWishKind('particles'),
           transition = AiWishKind('transition'), action = AiWishKind('action'),
           effect = AiWishKind('effect'), storyMood = AiWishKind('storyMood'),
           storyLook = AiWishKind('storyLook');
       static const known = [/* the 13 above, in this order */];
     }
     /// One thing the AI asked for: [word] null = asked for, but not recorded by name (privacy filter or free text).
     final class AiWish { const AiWish(this.kind, this.word); final AiWishKind kind; final String? word; /* ==, hashCode */ }
     /// The privacy filter (ADR-0029): [word] by name only when it is shaped like an id
     /// (^[a-z][A-Za-z0-9]{0,31}(\.[a-z][A-Za-z0-9]{0,31})?$) and, compared case-insensitively, is none of the words
     /// of [blocked] (every word of the story's and the family's texts); otherwise kind only.
     AiWish wishOf(AiWishKind kind, String? word, {required Set<String> blocked});
     /// The words of [texts], lower-cased, split on everything that isn't a letter or digit.
     Set<String> wordsOf(Iterable<String> texts);
     final class AiWishCount { kind; word; count; }       // one row of the list
     final class AiWishes { List<AiWishCount> rows; DateTime? since; }  // rows by count desc, then kind, then word
     abstract interface class AiWishLog {
       /// Counts each distinct wish of one story write once. Never throws.
       Future<void> record(Iterable<AiWish> asked);
       Future<AiWishes> read();
       Future<void> clear();
       static const AiWishLog none = _NoWishLog();          // the default: records nothing
     }
     ```
   - `data/preferences_ai_wish_log.dart`: `PreferencesAiWishLog implements AiWishLog` on `shared_preferences`, key
     `stories.aiWishes`, JSON `{"version":1,"since":"2026-12-22","rows":[{"kind":"weather","word":"aurora","count":3},{"kind":"effect","count":2}]}`
     (`since`: the UTC date of the first record after a clear, date only).
     - At most **200 rows**: when full, a new named wish counts in its kind's unnamed row.
     - Reads never fail: unreadable JSON reads as empty, unknown keys and kinds are kept on rewrite (ADR-0026), and a
       newer `version` is read and never rewritten (records then go nowhere).
     - Writes fail quietly.
   - `presentation/ai_wishes_screen.dart`: `AiWishesScreen` and `aiWishLogProvider`
     (`Provider<AiWishLog>((_) => PreferencesAiWishLog())`). The screen has:
     - an intro: "Words the AI used that the app doesn't know yet. Only these words and counts are kept, on this
       device.";
     - the rows: kind label, word (or "without a name"), count;
     - "since <date>";
     - **Copy**: plain text, one row per line (`<kind label>: <word> (<count>)`), with a first line naming the app
       and the date;
     - **Clear**: a confirmation dialog;
     - an empty state.
     Touch targets of at least 56 dp. A centred column with a maximum width of 720, like the hub.
   - `ai_wishes/ai_wishes.dart` (the part's entry) and `ai_wishes/ai_wishes_model.dart` (the model entry for
     `writing/domain`, which must not reach the screen).
2. **The words come from the writer's data layer** (`writing/data`, where the vocabulary is known):
   - `StagingReport` gets a third callback, `wish(AiWishKind kind, String? word)`.
   - `MappedAnswer` gets `asked` (a list of `(AiWishKind, String?)` before filtering).
   - Mapping sources:

     | Where | Kind and word |
     | --- | --- |
     | `_named` for a change, pace, colour or edge | `transition` with the word |
     | `_named` for a time strength | `time` with the word |
     | `changeOf`'s `t.unknown` | `transition` with the word |
     | the older transition word (`a transition "$word"`) | `transition` with the word |
     | `an unknown mood` | `storyMood` with `story.mood` |
     | `no look` with a non-empty `story.look` | `storyLook` with that word |
     | `an unknown action` | `action` with `step.action` |
     | both "no kind" effect needs | `effect`, with no word (the effect text is free story text) |
     | each `UnknownLookId` | `colour` for a colour, else its axis's kind, with `id.id` |

   - `OpenRouterScriptAuthor` collects the asked pairs of the first answer and of the answer it keeps, distinct. It
     applies `wishOf` with `blocked` = `wordsOf` of:
     - the kept script's texts (`scriptTexts`: names, lines, stage wishes) and the title and outline summaries;
     - the request's prompt and own lines;
     - every figure name and stage set title and setting in the request.
   - It sets `AuthoredStory.asked` (`List<AiWish>`, default empty), also on the story inside `AuthorOwnLinesLost`.
     `needs` stays unchanged for the evals.
3. **`WriteStory` records:**
   - New optional constructor parameter `AiWishLog wishes = AiWishLog.none`.
   - `write` and `change` call `unawaited(_wishes.record(authored.asked))` as soon as an `AuthoredStory` arrives: a
     returned one, or `AuthorOwnLinesLost.story`. This happens before the `waiting` check, so a late story counts too.
     `keep`, `applyChange`, `changedStory` and `newVersion` don't record.
   - `writeStoryProvider` passes `ref.watch(aiWishLogProvider)`, inside `stories`, so no app override is needed.
4. **The stories barrel** exports `AiWishesScreen` (show). `lib/app/settings_screen.dart` adds the entry
   "What the AI asked for" (icon `Icons.lightbulb_outline`, key `settingsAiWishes`) after the AI settings entry.
5. **The developer entry (debug only)** lives in `lib/app/developer/`, beside the sample install it reuses.
   - `test_pack_install.dart`:
     ```dart
     /// The developer's marker; must not appear in a release binary (scripts/check_release_bundle.py).
     const developerMarker = 'kritzel-developer-tools';
     const testMark = SystemMark('test');
     sealed class TestPackResult {}   // TestPackMissing, TestPackLoaded(stories, removed, cannotPlay), TestPackFailed
     Future<TestPackResult> loadTestPack(ProviderContainer container,
         {required Directory folder, AssetBundle? bundle});
     ```
     The steps, in order:
     1. Read `<folder>/manifest.json` (`SampleManifest.fromJson`; missing → `TestPackMissing`).
     2. Delete every stored story whose summary carries `testMark` (`StoryLibrary.stories()` / `delete`).
     3. Run `installSamples` on the app's own sample pack (the `rootBundle` assets) with a `_ForgetfulMemory` (no
        ids installed; `remember` does nothing). This puts back deleted sample drawings and stage sets on the test
        phone.
     4. Run `installSamples` on the test pack (`files` read from `<folder>/<path>`) with the same forgetful memory.
     5. Count the loaded stories whose cast figures are not all in the `FigureCatalog` as `cannotPlay`, with the same
        check as `homeSampleStory`.
   - `developer_screen.dart`: `DeveloperScreen` (key `ValueKey(developerMarker)`). It has:
     - a "Load test stories" button;
     - the result as text;
     - a note: "Debug builds only. Push a pack with scripts/push_test_pack.py." (l10n);
     - a `DeveloperEntry` card for the hub.
   - The folder is `getApplicationDocumentsDirectory()/test_pack`.
   - `settings_screen.dart` shows it only `if (kDebugMode) const DeveloperEntry()`, a collection-if on a constant
     that is false in profile and release builds, so the AOT compiler drops the entry and everything only it
     reaches.
6. **Release guard (three layers):**
   1. **Nothing to ship:** the test pack is never an asset. It lives in `build/test_pack/` (gitignored) and on a
      device only after a push. A release build can't receive a push: `run-as` and app-container copies need a
      debuggable build.
   2. **Static guard test** (`test/architecture/debug_only_guard_test.dart`, runs in `flutter test` in CI):
      - pubspec `flutter.assets` entries are an allowlist (exactly today's entries, all under `assets/`); none may
        start with `test/`, `build/` or `tool/`, or contain `test_pack`. A new asset folder then needs a deliberate
        edit of the test;
      - files under `lib/app/developer/` are imported only by `lib/app/settings_screen.dart`;
      - in that file the only use of `DeveloperEntry` is the line `if (kDebugMode) const DeveloperEntry(),`;
      - `developerMarker` appears in `lib/` only in `lib/app/developer/`;
      - no file in `lib/` names `test/fixtures` or `test_pack/` outside `lib/app/developer/`.
   3. **Release binary check** (`scripts/check_release_bundle.py <apk>`, run locally in this plan; in CI later, see
      the follow-up line). It unzips a release APK and fails when:
      - an entry under `assets/flutter_assets/` contains `test_pack`, `fixtures` or `build/`;
      - any file in the APK has the SHA-256 of a file in `test/fixtures/drawings/real/`;
      - `lib/arm64-v8a/libapp.so` contains the bytes of `developerMarker`.
      It prints what it checked.
7. **The test pack:**
   - **The tool:** `tool/test_pack/test_pack_test.dart` plus `test_pack_recipes.dart`, run like the sample pack's
     tool. It reuses `tool/sample_stories/sample_build.dart`:
     - `SampleLibraries.open`, `buildSampleDrawings`, `installDrawings`;
     - `makeStageSets` with a new optional `recipes` parameter, default `stageSetRecipes`;
     - `writeStories` with the test recipes;
     - a new `buildTestStories`: like `buildStories`, but without polish or sample titles. Its marks are `sample` and
       `test` (sorted), its origin is demo, and its title keeps the writer's with a model prefix (`[Haiku] …`,
       `[Muse] …`).
   - **The output:** a `writeTestPack(out, sets, stories)` writes the manifest:
     - `format` 1, `pack` = the run's date as `yyyymmdd`;
     - `drawings: []` and `home: {}`;
     - `stageSets: ["test-set-path"]` and the stories;
     - the file list with sizes and SHA-256.
   - **The recipes** mirror the writer-looks live check's write jobs that run on one place, per model (Muse Ember
     1.1 and Haiku 5.5, effort low; ids `test-<muse|haiku>-<prompt>`), with the prompt texts taken from
     `test/eval/story_inputs.dart` by id:
     - `animals-party` on `sample-set-animals`;
     - `cat-hearts` on `sample-set-cat`;
     - `meadow-storm` on `sample-set-meadow`;
     - `owl-night` on `sample-set-owl`;
     - `princess-heart` on `sample-set-princesses`;
     - `room-box` on `sample-set-room`;
     - `path-invite` on `test-set-path`, a new stage set recipe over `sample-animals`, `sample-cat` and `sample-owl`
       with `alsoOut: {}`, so it uses the shipped plates;
     - `room-box-blank` in each of the eight tones, without a prompt, on `sample-set-room`.
     That is 15 stories per model. `library-c-de` and `scan-home` test material choice, not looks, and are left out.
   - **Kept answers:** `../kritzel-theater-evaldata/test-pack/<model>/` (outside the repository, like the samples).
     Without a key the tool rebuilds the pack from them at 0 USD.
   - **The wishes:** the tool prints the wishes table of its stories (part (a)'s report helper) and writes it to
     `build/test_pack/wishes.md`.
   - **The push:** `scripts/push_test_pack.py [--pack build/test_pack] (--android [serial] | --ios-simulator <udid> |
     --ios-device <id>)` copies the pack into the app's documents `test_pack/`, replacing an older one:
     - Android: `adb push` to `/data/local/tmp/kritzel_test_pack`, then `adb shell run-as
       app.kritzeltheater.kritzel_theater sh -c 'rm -rf app_flutter/test_pack && cp -r /data/local/tmp/kritzel_test_pack app_flutter/test_pack'`;
     - iOS simulator: `xcrun simctl get_app_container <udid> app.kritzeltheater.kritzelTheater data`, then
       `Documents/test_pack`;
     - iOS device: `xcrun devicectl device copy to --device <id> --domain-type appDataContainer --domain-identifier
       app.kritzeltheater.kritzelTheater --source <pack> --destination Documents/test_pack`.
     The script prints the next step ("Settings → Developer → Load test stories").
8. **Reports of live checks:**
   - `test/eval/ai_wishes_report.dart` has two functions:
     - `wishesTable(Map<String job, List<AiWish>>)`: Markdown with the columns kind, word, stories, models (unnamed
       rows as "(no name)");
     - `wishesFromNeeds(Map<String, Object?> roundJson)`: the same table from the `needs` keys of older round files.
       It recognizes `a transition word "x"`, `a change|pace|colour|edge "x"`, `an unknown action "x"` and the
       unnamed needs. These eval files are local docs about the eval's own test prompts, so the eval report may name
       words the app's filter would block. It says so in a column note.
   - `story_eval.dart` adds `'asked'` (a list of `{kind, word}`) to each job record and writes
     `<writerOut>/wishes.md` after a run; `one_tap_eval.dart` does the same.
   - Every later live check's evaluation section has a "What the AI asked for" table. This is recorded in
     `docs/evaluations/looks.md` "How to watch the looks" and in the story eval's header comment.

```mermaid
flowchart LR
  subgraph stories
    one_tap["one_tap<br/>OneTapStory"] -- "WriteStory" --> writing
    writing["writing (changed)<br/>WriteStory records asked wishes<br/>data/: mapping reports wishes,<br/>OpenRouterScriptAuthor filters them"] -- "AiWish, AiWishLog (model entry)" --> ai_wishes
    ai_wishes["ai_wishes (new)<br/>AiWish, wishOf filter, AiWishLog port<br/>PreferencesAiWishLog (stories.aiWishes)<br/>AiWishesScreen"]
    library["library<br/>PackSampleStories, StoryLibrary"]
  end
  subgraph app["lib/app (composition root)"]
    hub["settings_screen (changed)<br/>What the AI asked for<br/>if kDebugMode: Developer"]
    dev["developer/ (new, debug only)<br/>loadTestPack reuses installSamples"]
  end
  hub -- "AiWishesScreen" --> ai_wishes
  hub -- "DeveloperEntry" --> dev
  dev -- "SampleStories, StoryLibrary" --> library
  dev -- "SampleDrawings, FigureCatalog" --> drawings[["drawings"]]
  docs[("documents/test_pack<br/>pushed by scripts/push_test_pack.py")] -. "read" .-> dev
```

## Decisions
| # | Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- | --- |
| 1 | What is recorded | Kind plus word, and the word only when it passes `wishOf`: shaped like an id and not a word of the story's or the family's texts, names, titles or settings; otherwise kind only. Never `needs` strings, stage wishes or effect texts | Round 1 shows the AI puts story words into closed fields ("und", "Kiste", "Zimmer"). Blocking every word the story or family wrote makes "never story text" a testable invariant. Rejected: an allowlist of plausible words, which would defeat the purpose (a missing word is unknown by definition) | owner's rule, repo evidence |
| 2 | Count unit | Distinct (kind, word) per story write (first and kept answer together); shown as "in N stories" | Repairs and repeated scenes don't inflate a wish; N stories is what says an option is worth adding | planning |
| 3 | Owner of the data | A new part `stories/ai_wishes` (bottom part, no dependencies; `writing → ai_wishes`) with its own `shared_preferences` key | It is the writer's vocabulary gap, so it belongs to `stories`. A part of its own keeps it out of `writing`, which is past D9's mark, and gives the store, model and screen one home. Rejected: inside `writing` (grows it); `lib/app` (the composition root holds no data or rules); `resources` (only for rules identical across resource kinds; revisit if the scan records wishes too) | isaqb check |
| 4 | Store | `shared_preferences`, a 200-row cap, read under ADR-0026 | A few hundred bytes; the same mechanism as the other device choices. Rejected: a drift table in `stories.sqlite` (a schema bump and migration for a counter list) | repo pattern |
| 5 | Hook | The `AiWishLog` port on `WriteStory`, recorded when an `AuthoredStory` arrives in `write`/`change` | The one write path covers the maker, both one-tap ways and the change round, without touching callers. Rejected: in `OpenRouterScriptAuthor` (an adapter writing to a store; the evals and sample tool would pollute nothing but would need a no-op) | repo, isaqb check |
| 6 | Where the list is shown | `AiWishesScreen` in `stories/ai_wishes/presentation`, linked from the settings hub (gated) | The hub composes module screens (stage, AI); the screen stays with its data. Copy and Clear are inside the gated hub, with Clear also confirmed, like the other hub actions (the hub has no second gate) | repo pattern, CLAUDE.md "parent gate" |
| 7 | What the test pack holds | Stories only (plus one stage set file), written on the sample pack's ids; no image | Every device has the sample drawings (shipped, owner 2026-12-19), so no image is needed and no real drawing can leak through the pack. Rejected: mapping the lost eval stories' `<photo>/<finding>` ids and `plate:<photo>` plates onto sample ids (the scripts are gone; plates differ) | repo evidence |
| 8 | How the pack reaches the device | Pushed from the host into `<documents>/test_pack/`; the debug entry reads it there | Nothing in the app binary. Rejected: a debug-only asset folder (Flutter has no per-build-mode assets; it would ship in release); Dart constants (would need committing and rely on tree shaking for privacy) | repo, Flutter |
| 9 | Release guard | `kDebugMode` collection-if, the static guard test in CI, and the local release-APK check of assets, fixture hashes and the marker string | Three independent layers: nothing to ship, nothing reachable, proven in a built binary | owner's requirement |
| 10 | Reloading | "Load test stories" first deletes stories with the `test` mark, then reinstalls with a forgetful memory (deleted samples come back) | A new pack replaces the old one; debug only, on a test phone | planning |
| 11 | Test story marks and titles | `sample` + `test`, origin demo, title with a model prefix | `PackSampleStories` requires `sample` and demo (they show under the samples, which the owner asked for: "as example stories"); `test` lets them be found and replaced | owner's words, repo |
| 12 | Copy, not share | `Clipboard.setData`; no share sheet | No new dependency; the parent pastes it where they like. A share sheet can come with `.story` sharing | planning |
| 13 | ADR | ADR-0029 "AI wishes stay on the device; test material only in debug builds" | A privacy mechanic plus a release guard: decisions that outlive the plan (CLAUDE.md "Decisions") | CLAUDE.md |
| 14 | Scan wishes | Out of scope; a `TASKS.md` follow-up | The scan's extra tag categories are a different source (`drawings`, which can't depend on `stories`); deciding where a shared wish model lives is for when it is needed | isaqb check |

## Tasks
### T1: the part `ai_wishes` (model, filter, store)
- **Behavior:** Design 1 (domain and data).
  - `wishOf` blocks words case-insensitively.
  - `wordsOf` splits on non-letters and non-digits (Unicode letters count, so "Zimmer" and "Kätzchen" split right).
  - The store counts, caps at 200 rows, clears, and keeps unknown kinds and keys. A newer version is read and never
    written. Broken JSON reads as empty.
- **Paths:**
  - `lib/features/stories/ai_wishes/{ai_wishes.dart, ai_wishes_model.dart, domain/ai_wish.dart, data/preferences_ai_wish_log.dart}`;
  - `architecture-rules.json` (`parts.stories`: `"ai_wishes": []`, `"writing"` and `"one_tap"` unchanged except
    `writing` gains `ai_wishes`);
  - tests `test/features/stories/ai_wishes/ai_wish_test.dart` and `preferences_ai_wish_log_test.dart`
    (`SharedPreferences.setMockInitialValues`).
- **Check:** `flutter test test/features/stories/ai_wishes` passes; `python3 scripts/check_boundaries.py` reports 0
  violations (after T7's diagram update, or temporarily with the diagram mismatch noted).

### T2: the writer reports wishes
- **Behavior:** Design 2.
  - `StagingReport.wish` and `MappedAnswer.asked` (all mapping sources as listed).
  - `OpenRouterScriptAuthor` merges the first and the kept answer's pairs and filters them with `wishOf`.
  - `AuthoredStory.asked` (in `writing/domain/script_author.dart`, imports `ai_wishes/ai_wishes_model.dart`), also on
    `AuthorOwnLinesLost.story`.
  - `needs` and the repair behaviour stay as they are.
- **Paths:**
  - `lib/features/stories/writing/data/llm/staging_mapping.dart`, `story_llm_mapping.dart`;
  - `lib/features/stories/writing/data/openrouter_script_author.dart`;
  - `lib/features/stories/writing/domain/script_author.dart`;
  - tests in `test/features/stories/writing/` (extend `staging_test.dart` and the author's tests with recorded
    answers).
- **Test cases:**
  - an unknown weather `aurora` gives `(weather, aurora)`;
  - a transition word `day` gives `(transition, day)`;
  - `und`, when the story's lines contain "und", gives `(transition, null)`;
  - a cast name used as a look word gives a null word;
  - an effect without a kind gives `(effect, null)`;
  - an id repaired away still counts once (first answer);
  - no `needs` change.
- **Check:** `flutter test test/features/stories/writing` passes.

### T3: `WriteStory` records
- **Behavior:** Design 3.
  - The `wishes` parameter, recording in `write` and `change` (including the own-lines-lost story and late stories).
  - A throwing log never fails a write.
  - `writeStoryProvider` wires `aiWishLogProvider`.
- **Paths:**
  - `lib/features/stories/writing/domain/write_story_use_case.dart`;
  - `lib/features/stories/writing/presentation/writing_providers.dart`;
  - `test/features/stories/writing/write_story_use_case_test.dart` (or the existing `WriteStory` test file).
- **Test cases:** one record per write; one per change round; none for `keep`/`applyChange`; a recording fake that
  throws still yields `Written`.
- **Check:** `flutter test test/features/stories` passes.

### T4: the screen and the hub entry
- **Behavior:** Design 1 (presentation) and 4.
  - `AiWishesScreen` with its rows, since, Copy (with a snackbar "Copied"), Clear (confirmation, then the empty
    state) and the empty state.
  - The stories barrel export; the hub entry.
  - l10n (DE and EN) in `lib/core/l10n/app_en.arb` and `app_de.arb`:
    - the hub entry: `settingsAiWishes`, `settingsAiWishesHint`;
    - the screen: `aiWishesTitle`, `aiWishesIntro`, `aiWishesEmpty`, `aiWishesSince` (date), `aiWishesNoName`;
    - Copy and Clear: `aiWishesCopy`, `aiWishesCopied`, `aiWishesCopyHeader` (date), `aiWishesClear`,
      `aiWishesClearQuestion`, `aiWishesClearYes`;
    - the kinds: `aiWishKind<Kind>` for the 13 kinds, plus `aiWishKindOther` (word shown).
- **Paths:**
  - `lib/features/stories/ai_wishes/presentation/ai_wishes_screen.dart`;
  - `lib/features/stories/stories.dart`;
  - `lib/app/settings_screen.dart`;
  - ARB files;
  - `test/features/stories/ai_wishes/ai_wishes_screen_test.dart`;
  - `test/app/settings_screen_test.dart`.
- **Test cases:** widget tests at phone and tablet sizes, portrait and landscape (the four sizes
  `test/app/settings_screen_test.dart` uses). They cover rows sorted, unnamed rows, copy text (no extra text beyond rows
  and header), clear with confirm and cancel, the empty state, and German labels. The hub test finds the new entry.
- **Check:** `flutter test test/features/stories/ai_wishes test/app` passes.

### T5: the developer entry and the release guard
- **Behavior:** Designs 5 and 6.
  - `loadTestPack` and `DeveloperScreen`/`DeveloperEntry`, shown in the hub only `if (kDebugMode)`.
  - The guard test; `scripts/check_release_bundle.py` (Python 3, standard library only, SPDX header, `--help`).
  - l10n: `settingsDeveloper`, `settingsDeveloperHint`, `developerLoadTestStories`, `developerTestPackHow`,
    `developerTestPackMissing`, `developerTestPackLoaded` (stories, removed, cannot play; plural forms),
    `developerTestPackFailed`.
- **Paths:**
  - `lib/app/developer/{test_pack_install.dart, developer_screen.dart}`;
  - `lib/app/settings_screen.dart`;
  - `test/app/test_pack_install_test.dart`: fakes for `SampleDrawings`, `SampleStories` and `StoryLibrary`, as in
    `test/app/sample_install_test.dart`. Cases: a missing folder gives `TestPackMissing`; earlier `test` stories are
    removed; deleted samples come back; `cannotPlay` is counted;
  - `test/app/developer_screen_test.dart`: phone and tablet sizes, each result text;
  - `test/architecture/debug_only_guard_test.dart` (Design 6.2);
  - `scripts/check_release_bundle.py`.
- **Check:**
  - `flutter test test/app test/architecture` passes.
  - Locally: `flutter build apk --release`, then `python3 scripts/check_release_bundle.py
    build/app/outputs/flutter-apk/app-release.apk` → "OK" with the counts.
  - The script's own negative check: `python3 scripts/check_release_bundle.py --self-test` builds fake APKs in a temp
    folder and expects one failure for each case: an asset path with `test_pack`, a file with a fixture's SHA-256, and
    a `libapp.so` holding the marker. A debug APK can't serve as the negative case: it has no `libapp.so`, so the
    script reports "no AOT binary: not a release build" and exits 2.
  - Paste both outputs into the PR. If the release build can't run locally (no Android SDK or signing), report it as
    pending; never as passed.

### T6: the test pack tool and the push script
- **Behavior:** Design 7.
  - **The tool:** `tool/test_pack/test_pack_test.dart` (opt-in: `KRITZEL_TEST_PACK=1`; with
    `KRITZEL_EVAL_OPENROUTER_KEY` it writes missing answers first, capped by `KRITZEL_TEST_PACK_BUDGET_USD`, default
    0.10; key never printed; `RawKeeper`'s privacy count must be 0 as in the sample tool) and
    `tool/test_pack/test_pack_recipes.dart`.
  - **Sample-tool changes:** `makeStageSets(recipes:)` and `answerRecord` adds `'asked'`.
  - **The push script:** `scripts/push_test_pack.py`.
  - **A dry test:** `test/tool/test_pack_build_test.dart` runs in CI without a key. It builds a pack from two
    fixture answers in a temp folder and checks:
    - the manifest (no drawings, `test-set-path`);
    - the marks `sample` and `test`;
    - the ids;
    - that every story validates and every cast figure is a sample figure id.
- **Paths:**
  - `tool/test_pack/**`;
  - `tool/sample_stories/sample_build.dart` (additive parameters only; the sample pack's bytes must not change: rerun
    `flutter test test/tool/sample_pack_build_test.dart`);
  - `test/tool/test_pack_build_test.dart` with fixtures under `test/tool/fixtures/test_pack/` (two small recorded
    answers in the storage format; AI text on sample ids, no image);
  - `scripts/push_test_pack.py`.
- **Live run (only with Q1 = yes):** `KRITZEL_TEST_PACK=1 KRITZEL_EVAL_OPENROUTER_KEY="$(cat <key file>)" flutter
  test tool/test_pack/test_pack_test.dart`, then `python3 scripts/push_test_pack.py --android emulator-5554`, then
  "Load test stories" on the emulator; play two stories (a storm and a night). Record the spend, the counts (valid,
  scenes) and `wishes.md` in `docs/evaluations/looks.md`, section "Test stories on a device".
  - With Q1 = no: skip the live run; the dry test and a push of the dry pack to the emulator cover the path.
- **Check:** `flutter test test/tool` passes; the push and load on the emulator work (screenshot or a library
  listing in the PR).
- **Stop if:** the spend would pass 0.10 USD (the tool stops by itself), or `run-as` is refused on the emulator.
  Report it; don't change the app id or the build's debuggable flag.

### T7: reports, docs and tasks
- **Reports:**
  - `test/eval/ai_wishes_report.dart` and its dry test (`test/eval/ai_wishes_report_test.dart`, CI);
  - `story_eval.dart` and `one_tap_eval.dart` record `'asked'` and write `wishes.md`;
  - `docs/evaluations/looks.md`: a section "What the AI asked for" with the table of rounds 1 and 2 from
    `wishesFromNeeds` (0 USD), and the rule that each live check adds one; "How to watch the looks" gains "On a test
    phone": push and load.
- **Architecture docs:**
  - `docs/modules/stories.md`: the parts list, the level-2 diagram (node `ai_wishes`, arrows `writing → ai_wishes`
    "AiWish, AiWishLog"), a short "AI wishes (part)" section with the filter and the store key, and a note in
    "Writing (part)";
  - `docs/architecture/architecture.md` §8 "Privacy and logging": the wishes list (what is kept, the filter, Copy
    only by hand behind the gate), and §8 or §7: debug-only developer tools and the release guard;
  - the new `docs/architecture/adr/0029-ai-wishes-and-debug-only-test-material.md` and the ADR index;
  - architecture §5's composition-root line (there is no module page for `lib/app`): the debug-only developer entry
    in `lib/app/developer/`.
- **Product and task files:**
  - `FIRST_DRAFT.md`: a dated entry (owner, 2026-12-22) with the two parts and the owner's words;
  - `CLAUDE.md` "Project specifics": the `stories` parts line gains `ai_wishes` (the bottom part, beside `script`);
  - `TASKS.md`: tick both lines with links. Follow-ups:
    - wishes from the AI scan;
    - `scripts/check_release_bundle.py` in CI with the build-flavours plan's release/F-Droid APK job;
    - tick or annotate the writer-looks follow-up "the developer player can't play written stories on stage sets"
      (covered by the app's own library on a test phone);
  - `docs/log.md`.
- **Checks:** the OKF validator (2 known warnings); `python3 scripts/check_boundaries.py` reports 0 violations (the
  level-2 diagram matches `parts.stories`).

### T8: integration test
- **Behavior:** `integration_test/ai_wishes_test.dart`:
  1. Start the app with `start_app.dart`'s overrides and the fake gateway of `integration_test/support/library_story.dart`.
     Its story answer gains a scene look word `aurora`: extend the fake answer or add a variant; LLM format 2,
     `"aurora night"`.
  2. Write one story through "Create a story" (the way `make_story_test.dart` or `one_tap_story_test.dart` does).
  3. Open settings (parent gate), then "What the AI asked for", and expect the weather `aurora` with count 1.
  4. Copy and expect the snackbar.
  5. Clear, confirm, and expect the empty state.
  The suite runs it on the Android phone and tablet in the PR and on iOS nightly. Register it where the suite lists
  its files, if a list exists (`write_test_entry.sh` reads the folder).
- **Check:** locally on the Android emulator (`flutter drive --driver=test_driver/integration_test.dart
  --target=integration_test/ai_wishes_test.dart -d <emulator>`); CI's Android phone and tablet shards green.

## Verification
- **Gates:** all of CLAUDE.md "Build & test": `dart format`, `flutter analyze`, `flutter test`,
  `check_boundaries.py`, `check_spdx.py`, `check_licenses.sh` (no new dependency), the OKF validator.
- **Behaviour:** T1–T5 unit and widget tests (phone and tablet, portrait and landscape); T8's integration test on the
  Android emulator locally and in CI. No native change, so no local iOS run is required; the nightly runs T8 on iOS.
- **Release guard:** the guard test in CI, and T5's local release-APK check with its output in the PR.
- **Pending manual acceptance (owner):**
  - on the owner's phone (debug build from `flutter run` or the PR's debug APK): push the pack, "Load test stories",
    and play a few with their looks;
  - on an iPhone or iPad: the `devicectl` push, which can't be checked without the owner's device;
  - after a few real stories: a look at "What the AI asked for".

## Authority
- **Repository edits** as listed in T1–T8 (the new part, `writing`'s files named, `lib/app/settings_screen.dart`,
  `lib/app/developer/`, ARB files, `architecture-rules.json`, `tool/test_pack/`, `tool/sample_stories/sample_build.dart`
  additive, `test/**`, `integration_test/**`, `scripts/check_release_bundle.py`, `scripts/push_test_pack.py`, the
  docs, `FIRST_DRAFT.md`, `CLAUDE.md` "Project specifics", `TASKS.md`).
- **Local commands:**
  - builds, including one local release APK and a debug APK;
  - emulator and simulator runs and pushes;
  - writing kept answers to `../kritzel-theater-evaldata/test-pack/` (outside the repository, as the sample tool
    does).
- **Agreed extension, only with Q1 = yes:** paid OpenRouter requests, text only, through the app's gateway with
  `data_collection: deny`, within 0.10 USD on the owner's key.
- **Excluded:** no new dependency, no account, signing or store change, no CI workflow change.
- **Delivery** as a single plan: branch `feat/ai-wishes-and-test-stories`, `/code-review` at medium effort, PR from
  `pr-summary` with head-commit links, CI green, merge with a merge commit, delete the branch locally, pull `main`,
  then the `Done` line.
- **Blocking questions:** none; Q1 decides only whether T6's live run happens.

## Questions for the owner
- **Q1: Write the test stories again (up to 0.10 USD)?** The writer-looks live check's 72 stories were not kept. They
  were in the batch worktree's `build/` folder, which is gone. They also used the eval's own material, which no phone
  has.
  - **Recommendation: yes.** The tool writes the same jobs once more on the sample drawings that every phone has: 15
    stories per model, Muse and Haiku, about 0.06 USD, cap 0.10 USD. They are on your phone the day this plan
    merges.
  - **Alternative (0 USD):** build only the tool now. The first test pack then comes with the next writer live check,
    the sample stories written again with looks after the architecture review.

## Review
Revision 1 — self-review (2026-12-22) and an `isaqb-software-architect` check in planning mode (2026-12-22) on where
the wishes list lives and on the debug loader. Findings, all taken into the plan:
- **H1 (medium), data ownership:** the list is `stories`' data: the writer's vocabulary gap. A new bottom part
  `ai_wishes` (no dependencies; `writing → ai_wishes`) owns the model, the port, the store and the screen.
  - Placing it in `writing` would grow a part already past D9's mark (9,763 lines). `lib/app` must hold no data or
    rules.
  - `resources` admits only rules identical for two kinds of resources. Revisit it if the AI scan ever records wishes
    (Decision 14).
  - No new module dependency and no cycle. The parts map and the level-2 diagram change together (T1, T7).
- **H2 (medium), one write path:** recording through an `AiWishLog` port on `WriteStory` covers the maker, both
  one-tap ways and the change round with no caller change. The words are produced in `writing/data`, where the
  vocabulary and the mapping are; the domain gets typed `AiWish` values through the model entry, never the screen.
- **H3 (high), privacy:** the writer's `needs` sentences carry raw AI words, and round 1 shows story words among
  them. A structured record with a filter that blocks every word of the story's and the family's texts makes "never
  story text" checkable, and an ADR records it (Decisions 1, 13).
- **H4 (medium), the debug loader's place:** `lib/app` already orchestrates the sample install across `drawings` and
  `stories` through their sample ports. The loader reuses `installSamples` there (`lib/app/developer/`) instead of
  adding an import path to `stories`. The later `.story` import stays `stories/sharing`'s.
- **H5 (high), release guard:** no asset at all, since stories on sample ids need no image. The entry sits behind a
  `kDebugMode` constant, so release AOT drops it. A CI guard test pins the import and asset rules, and a local
  release-APK check looks for fixture hashes and the marker. The check moves into CI with the build-flavours plan's
  APK job (a follow-up line).
- **Confirmed:** no top-level module, no new module dependency, no persisted story format change (the `test` mark is
  an open mark, ADR-0026), no new dependency.

Submitted for the owner's approval, with Q1.
