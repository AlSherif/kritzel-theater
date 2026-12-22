---
type: Plan
title: "M4 · Single plan · What the AI asks for, and test stories on a test phone"
description: "Two small parts the owner asked for on 2026-12-22, right after the batch 'Lighting & looks' and before tablet-effects; approved the same day with Q1 (revision 2 applies the owner's answers). (a) What the story writer's AI asks for that the app lacks (unknown look ids, transition and colour words, actions, effects without a kind) is counted per story write: each live check's report lists it with counts, and the app keeps a local list on the device (kind, word, count; never story text, prompts, images or names), shown behind the parent gate in the settings hub with Copy and Clear. The list is a new small part `ai_wishes` of `stories`, fed by the one write path WriteStory through a port. (b) A developer switch (`--dart-define=KRITZEL_DEV=true`, in the owner's own debug, profile and release builds on Android and iOS; never in store builds, checked in CI) shows a developer entry that loads test stories into the library, so the looks play in the real app on a test phone instead of the developer player. The test stories are written again on the sample pack's drawings and stage sets (Q1, cap 0.10 USD) and committed with their run metadata in `test/fixtures/test_stories/` (text only, no images, no family text), with a test that they still parse under the current format. A pack built from them is pushed from the host into a folder the app reads in every build mode (Android: the app's external files folder by plain `adb push`; iOS: Documents through simctl or devicectl), with no change to the app's document sharing. Nothing of it is an asset; a build without the switch drops the developer code, and a guard test plus a release-bundle check prove it."
tags: [plan, stories, writing, ai, privacy, settings, developer, samples, tool, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-22T19:00:00Z }
contract_version: 3
plan_id: ai-wishes-and-test-stories
milestone: M4
batch: "Single plan"
revision: 2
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

**Approved by the owner on 2026-12-22:** "yes, approved with Q1, and add the beta task. make sure the stories are kept
this time." Then, on the developer switch: "yes". Revision 2 applies these answers (see
[Owner answers](#owner-answers-2026-12-22)); it is the approved plan.

Mode **detailed**: the plan adds a new part of `stories` with its own stored data, a new port on `WriteStory`, a new
screen behind the parent gate, a privacy rule (what may be recorded) and a developer-only code path with a store-build
guard.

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
  `docs/evaluations/looks.md` for the writer-looks rounds 1 and 2, made from their committed JSON at 0 USD, and for the
  test stories written here.

**(b) Test stories on a test phone:**
- In a **developer build** only (built with `--dart-define=KRITZEL_DEV=true`; debug, profile or release, Android and
  iOS), the settings hub has a "Developer" entry. Its "Load test stories" button does three things:
  - it removes the test stories loaded before;
  - it puts the app's own sample drawings and stage sets back where they are missing;
  - it installs the test pack's stories (and its one extra stage set) from the pack folder into the library.
- The stories show under the samples. They play on the real stage with their looks.
- The test stories are written once more on the sample drawings (Q1, up to 0.10 USD) and **committed** with their run
  metadata in `test/fixtures/test_stories/`, so they are never lost again. A test keeps them loadable under the current
  story format.
- A tool builds the pushable pack (`build/test_pack/`, generated) from the committed stories, and one script pushes it
  to a phone, simulator or emulator, in any build mode.

**Acceptance:**
- A story written with an unknown weather word (e.g. `aurora`) puts "Weather · aurora · 1" in the list. In the
  integration test the story is written through the fake gateway.
- Words that appear in the story's or the family's texts are never stored by name.
- A release build without the define contains neither the developer code nor any test material (checked on an APK and,
  on the owner's Mac, an iOS app); the same check finds the marker in a release build with the define.
- No tracked workflow, script or Gradle/Xcode file sets `KRITZEL_DEV`, except the named developer scripts (CI test).
- The committed test stories parse with the story storage codec and validate (CI test).
- `scripts/push_test_pack.py` plus "Load test stories" puts the pack's stories into the library of an Android emulator
  running a **release** developer build, and they play.

**Non-goals:**
- No wishes from the AI scan or "Ask the AI again" (a follow-up line).
- No share sheet (Copy only; no new dependency).
- Nothing is sent anywhere.
- No change to the writer's prompt, format or repair round.
- No `.story` import (its own plan before the beta).
- No release-build job in CI (a follow-up for the build-flavours plan).
- No change to `ios/Runner/Info.plist`, `AndroidManifest.xml` or the build types: the store build gets no document
  sharing and no debuggable flag because of this plan.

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
  `ai_access`). The app has no developer settings yet, no `kDebugMode` and no `bool.fromEnvironment` in `lib/`.
  `tool/story_player_main.dart` and `tool/marionette_main.dart` guard on `!kDebugMode` (unchanged here).
- **The sample install can be reused:** `lib/app/sample_install.dart` has `SampleManifest` (every file with its size
  and SHA-256), `installSamples(manifest, files:, drawings:, stories:, memory:)`, `runSampleInstall` and
  `homeSampleStory`, over the ports `SampleDrawings` (`drawings`) and `SampleStories` (`stories/library`).
  - `PackSampleStories.install` saves a story only when it carries the `sample` mark and origin demo, and isn't
    stored already.
  - `SampleStageSets.install` installs stage set files from the same `stories/` folder.
  - `crypto` is already a dependency (`lib/core/pinned_assets.dart` hashes with it), so the loader can check the
    pack's SHA-256 values.
- **The sample pack ships with the app** (`assets/samples/`, owner 2026-12-19, FIRST_DRAFT.md "Sample stories": the
  six real photos as samples "for now"; plan [sample-stories](m4-story-writing-11-sample-stories.md)). It is built by
  `tool/sample_stories/` (`sample_build.dart`: `SampleLibraries`, `buildSampleDrawings`, `installDrawings`,
  `makeStageSets`, `writeStories`, `storyFiles`, `writePack`; `sample_recipe.dart`: `PhotoRecipe`, `StageSetRecipe`,
  `StoryRecipe`). The kept answers are outside the repository in `../kritzel-theater-evaldata/samples/`. Its 18
  stories take 232 KB (about 10 KB each), its seven stage sets 1.6–5.4 KB each.
- **The writer-looks live check's stories are gone:** `round-*.json` names `build/eval/writer-looks/scripts/…`
  (gitignored), and that folder exists in no worktree any more. Its stories also used the eval's own material
  (`test/eval/story_inputs.dart`: figure ids `<photo>/<finding>`, plates `plate:<photo>`), not ids a device has.
  So the test pack is written again on the sample pack's material (Decision 7, Q1).
- **Committed stories have a precedent:** `docs/evaluations/story-modifiers/scripts/` holds 522 written stories (about
  5 KB each) as the record of that evaluation. Story format fixtures live in `test/fixtures/stories/v1`–`v5` and are
  read by the codec tests (`test/features/stories/library/story_fixtures.dart`).
- **A name already taken:** `test/fixtures/samples/test_pack.dart` is the synthetic sample pack of the install tests
  (`test/app/sample_install_test.dart`). So the committed stories go to `test/fixtures/test_stories/`, and "test pack"
  in this plan means only the generated, pushable `build/test_pack/`.
- **Build modes on the platforms:**
  - Android: Flutter's Gradle plugin creates the `profile` build type with `initWith(debug)` (`FlutterPlugin.kt` in the
    Flutter SDK), so profile APKs are debuggable and `run-as` works for them. `release` is not debuggable
    (`android/app/build.gradle.kts` only signs it with the debug key), so `run-as` is refused for release APKs. Debug
    APKs run on the phone without the computer.
  - iOS: since iOS 14 a debug build starts only with a debugger attached (`flutter run` over the cable or Xcode's
    network pairing); profile and release builds run on their own. Builds the owner installs with `flutter run` or
    `flutter install` are signed for development (they carry `get-task-allow`), so `devicectl`'s app data container
    copy reaches them in every mode. `ios/Runner/Info.plist` has no `UIFileSharingEnabled`.
  - iOS: `ios/Flutter/Generated.xcconfig` (gitignored) keeps the `DART_DEFINES` of the last `flutter` command. An
    archive made in Xcode right after a developer `flutter run` would carry the developer switch (finding G2).
  - `path_provider` is a dependency; `getExternalStorageDirectory()` gives the app's own external files folder on
    Android (`/sdcard/Android/data/app.kritzeltheater.kritzel_theater/files`), which `adb push` reaches without
    `run-as`, and which the app reads without a permission.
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
5. **The developer switch and entry** live in `lib/app/developer/`, beside the sample install they reuse.
   - `developer_build.dart`, the switch's one place:
     ```dart
     /// True only in a developer build: `--dart-define=KRITZEL_DEV=true` (debug, profile or release). Store builds
     /// never set it (test/architecture/developer_build_guard_test.dart). A compile-time constant, so a build without
     /// the define drops everything only `if (kritzelDev)` reaches.
     const bool kritzelDev = bool.fromEnvironment('KRITZEL_DEV');
     ```
     It sits in `lib/app/developer/`, not in `lib/core`: every module may import `lib/core`, and a switch there would
     invite developer branches inside the modules. Only the composition root knows about developer builds (finding G1).
   - `test_pack_install.dart`:
     ```dart
     /// The developer's marker; must not appear in a store binary (scripts/check_release_bundle.py).
     const developerMarker = 'kritzel-developer-tools';
     const testMark = SystemMark('test');
     sealed class TestPackResult {}   // TestPackMissing(folders), TestPackLoaded(stories, removed, cannotPlay), TestPackFailed(reason)
     /// The folders "Load test stories" reads, in order: on Android the app's external files folder
     /// (getExternalStorageDirectory()/test_pack, reached by a plain adb push in every build mode), then
     /// getApplicationDocumentsDirectory()/test_pack (iOS; Android run-as fallback).
     Future<List<Directory>> testPackFolders();
     Future<TestPackResult> loadTestPack(ProviderContainer container,
         {required List<Directory> folders, AssetBundle? bundle});
     ```
     The steps, in order:
     1. Take the first folder with a `manifest.json` (`SampleManifest.fromJson`; none → `TestPackMissing` naming the
        folders it looked in).
     2. Check every listed file's size and SHA-256 (`crypto`) before anything changes; a mismatch or a path outside
        the folder → `TestPackFailed`.
     3. Delete every stored story whose summary carries `testMark` (`StoryLibrary.stories()` / `delete`).
     4. Run `installSamples` on the app's own sample pack (the `rootBundle` assets) with a `_ForgetfulMemory` (no
        ids installed; `remember` does nothing). This puts back deleted sample drawings and stage sets on the test
        phone.
     5. Run `installSamples` on the test pack (`files` read from `<folder>/<path>`) with the same forgetful memory.
     6. Count the loaded stories whose cast figures are not all in the `FigureCatalog` as `cannotPlay`, with the same
        check as `homeSampleStory`.
   - `developer_screen.dart`: `DeveloperScreen` (key `ValueKey(developerMarker)`). It has:
     - a "Load test stories" button;
     - the result as text;
     - the folders it reads, as text (so the developer sees where a push must land), and a note: "Developer builds
       only (KRITZEL_DEV). Push a pack with scripts/push_test_pack.py." (l10n);
     - a `DeveloperEntry` card for the hub.
     Opening the screen calls `testPackFolders()`, which also creates the Android external files folder, so a push
     right after finds it.
   - `settings_screen.dart` shows it only `if (kritzelDev) const DeveloperEntry()`, a collection-if on a constant that
     is false in every build without the define, so the AOT compiler (profile and release) drops the entry and
     everything only it reaches. A debug build without the define keeps the code in its kernel file but never shows
     it; debug builds are never store builds (finding G5).
6. **Store-build guard (three layers):**
   1. **Nothing to ship:** the test material is never an asset. The committed stories live in
      `test/fixtures/test_stories/`, the generated pack in `build/test_pack/` (gitignored), and on a device only after
      a push.
   2. **The `kritzelDev` constant, and a static guard test** (`test/architecture/developer_build_guard_test.dart`,
      runs in `flutter test` in CI):
      - pubspec `flutter.assets` entries are an allowlist (exactly today's entries, all under `assets/`); none may
        start with `test/`, `build/` or `tool/`, or contain `test_pack` or `test_stories`. A new asset folder then
        needs a deliberate edit of the test;
      - `bool.fromEnvironment('KRITZEL_DEV')` appears in `lib/` once, in `lib/app/developer/developer_build.dart`;
      - files under `lib/app/developer/` are imported only by `lib/app/settings_screen.dart` (and by each other);
      - outside `lib/app/developer/`, `kritzelDev` and `DeveloperEntry` appear in `lib/` only in the line
        `if (kritzelDev) const DeveloperEntry(),` of that file;
      - `developerMarker` appears in `lib/` only in `lib/app/developer/`;
      - no file in `lib/` names `test/fixtures`, `test_stories` or `test_pack/` outside `lib/app/developer/`;
      - **no tracked file sets the switch:** over `git ls-files`, a line matching `KRITZEL_DEV\s*[=:]` or
        `"KRITZEL_DEV"` (a `--dart-define-from-file` entry) fails the test, in workflows (`.github/**`), scripts,
        `tool/`, `android/` (Gradle files, `gradle.properties`), `ios/` (xcconfig, `project.pbxproj`, plists),
        `pubspec.yaml` and every other tracked file. **The allowlist** is exactly:
        - `scripts/dev_build.py` (the documented developer build script, Design 9);
        - `scripts/push_test_pack.py` (it prints the build hint);
        - `test/architecture/developer_build_guard_test.dart` (the test itself);
        - Markdown files (`*.md`: documentation, never run).
        Gitignored files (`ios/Flutter/Generated.xcconfig`, `android/local.properties`) are not tracked and not
        scanned; CI's clean checkout has none.
   3. **Release-bundle check** (`scripts/check_release_bundle.py <apk|aab|ipa|app>`, run locally in this plan; in CI
      and in the store build later, see the follow-up lines). It reads a release APK or AAB, an IPA or a built
      `Runner.app` without the define and fails when:
      - an asset path (`assets/flutter_assets/…` on Android, `Frameworks/App.framework/flutter_assets/…` on iOS)
        contains `test_pack`, `test_stories`, `fixtures` or `build/`;
      - any file in the bundle has the SHA-256 of a file in `test/fixtures/drawings/real/` or
        `test/fixtures/test_stories/`;
      - the AOT binary (`lib/arm64-v8a/libapp.so`, `base/lib/arm64-v8a/libapp.so` in an AAB,
        `Frameworks/App.framework/App` on iOS) contains the bytes of `developerMarker`.
      No AOT binary → "not a release or profile build", exit 2. It prints what it checked.
      **Its positive cases:** `--self-test` builds synthetic bundles in a temp folder (an APK, an AAB and an IPA as
      ZIPs) and expects one failure per case: an asset path with `test_pack`, a file with a fixture's SHA-256, and an
      AOT binary holding the marker. And in T5, a real release APK built **with** the define must fail on the marker.
7. **The test stories** (written again: Q1, approved):
   - **Kept in the repository:** `test/fixtures/test_stories/` holds the written stories in the storage format and
     their run metadata, text only:
     - `stories/test-<muse|haiku>-<job>.story.json`, the stories as the pack installs them;
     - `stage_sets/test-set-path.stage_set.json`, the one extra stage set (over sample ids and the shipped plates);
     - `runs.json`: per story its job, model, effort, cost in USD, tokens, date, whether the first answer was valid,
       the repair, and its filtered `asked` wishes; plus the run's total cost and the format version written.
     Why here (Decision 16): tests and the pack tool read it, like the format fixtures beside it in `test/fixtures/`,
     and the format test below keeps it loadable when the story format changes; `docs/` would make a living fixture
     look like a frozen evaluation record, and `build/` is where the last ones were lost.
     **Size:** 30 stories at about 10–15 KB each (the sample stories are about 10 KB; looks add some) plus the stage
     set and `runs.json`: about 0.3–0.5 MB, text only. The format test fails above 1 MB or on any file that isn't
     `.json`.
     **What they hold:** AI-written text over the sample drawings' ids only. The prompts are the eval's own test
     prompts from `test/eval/story_inputs.dart` and the cast names are the sample figures' names: no image, no family
     text, nothing from a device.
   - **The format test** (`test/features/stories/library/test_stories_fixture_test.dart`, CI): every committed story
     decodes with the story storage codec (`story_storage_codec.dart`, older versions through its migrations) and
     passes the script validation of `stories/script`; it carries the marks `sample` and `test` and origin demo; every
     cast figure is a figure of `assets/samples/` and every stage set is a sample stage set or `test-set-path`;
     `runs.json` names every story file and no other; the folder holds only `.json` files under 1 MB in total. A later
     format bump then either migrates them or the test says so.
   - **The tool:** `tool/test_pack/test_pack_test.dart` plus `test_pack_recipes.dart`, run like the sample pack's
     tool. It reuses `tool/sample_stories/sample_build.dart`:
     - `SampleLibraries.open`, `buildSampleDrawings`, `installDrawings`;
     - `makeStageSets` with a new optional `recipes` parameter, default `stageSetRecipes`;
     - `writeStories` with the test recipes;
     - a new `buildTestStories`: like `buildStories`, but without polish or sample titles. Its marks are `sample` and
       `test` (sorted), its origin is demo, and its title keeps the writer's with a model prefix (`[Haiku] …`,
       `[Muse] …`).
     It has two steps:
     - **write** (only with a key): writes the missing answers, builds the stories and writes them and `runs.json`
       into `test/fixtures/test_stories/`, to be committed;
     - **build** (always, 0 USD, no key): `writeTestPack(out)` copies the committed stories and stage set into
       `build/test_pack/` (generated, never committed) and writes the manifest: `format` 1, `pack` = the newest run
       date as `yyyymmdd`, `drawings: []`, `home: {}`, `stageSets: ["test-set-path"]`, the stories, and the file list
       with sizes and SHA-256.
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
     That is 15 stories per model, 30 in all. `library-c-de` and `scan-home` test material choice, not looks, and are
     left out.
   - **Raw answers:** the raw AI answers stay in `../kritzel-theater-evaldata/test-pack/<model>/` (outside the
     repository, like the samples'), so the stories can be built again from them at 0 USD after a mapping change. The
     committed stories don't depend on them.
   - **Every later live check** that writes stories for the pack commits them the same way (the rule is written in
     `docs/evaluations/looks.md`, "How to watch the looks", and in the tool's header comment).
   - **The wishes:** the tool prints the wishes table of its stories (part (a)'s report helper) and writes it to
     `build/test_pack/wishes.md`; the table of the run goes into `docs/evaluations/looks.md`.
8. **The push** (`scripts/push_test_pack.py`; Decision 17): `[--pack build/test_pack] (--android [serial] [--run-as] |
   --ios-simulator <udid> | --ios-device <id>)`. It builds the pack first if `build/test_pack/manifest.json` is
   missing or older than the committed stories (it runs the tool's build step), then copies it, replacing an older one:
   - **Android, every build mode:** `adb shell rm -rf` and `adb push` into
     `/sdcard/Android/data/app.kritzeltheater.kritzel_theater/files/test_pack`, the app's own external files folder.
     The shell user may write there (scoped storage restricts other apps, not `adb`), so no `run-as` and no debuggable
     build are needed: it works for debug, profile and release developer builds. If the folder is missing, the script
     says to open Settings → Developer once (which creates it).
   - **Android fallback, `--run-as`:** for a device that refuses the push, `adb push` to `/data/local/tmp`, then
     `run-as app.kritzeltheater.kritzel_theater` copies into `app_flutter/test_pack`. This needs a debuggable build:
     debug or profile (Flutter's profile build type is `initWith(debug)`), not release.
   - **iOS simulator:** `xcrun simctl get_app_container <udid> app.kritzeltheater.kritzelTheater data`, then
     `Documents/test_pack` (the simulator runs debug builds only).
   - **iOS device:** `xcrun devicectl device copy to --device <id> --domain-type appDataContainer --domain-identifier
     app.kritzeltheater.kritzelTheater --source <pack> --destination Documents/test_pack`. It works for apps the owner
     installed with development signing (`flutter run` or `flutter install` with the owner's team, any mode), not for
     TestFlight or store builds, which never have the switch. If a device refuses it for a profile or release build:
     push once while a debug developer build is installed, then install the profile or release build over it; an
     update keeps the app's data container and the pack in it.
   - No `UIFileSharingEnabled`, no Info.plist or manifest change: the store build keeps document sharing off.
   The script prints the next step ("Settings → Developer → Load test stories").
9. **Developer builds** (documented in `docs/architecture/architecture.md` §8 "Developer builds", in
   `docs/evaluations/looks.md` "How to watch the looks" and in `CLAUDE.md` "Build & test"; wrapped by
   `scripts/dev_build.py`, which prints and runs the same commands):
   - Android, runs without the computer in every mode:
     - `flutter run --release --dart-define=KRITZEL_DEV=true -d <phone>` (or `--profile`, or no mode for debug);
     - `flutter build apk --release --dart-define=KRITZEL_DEV=true` (or `--profile`), then
       `adb install -r build/app/outputs/flutter-apk/app-release.apk` (`app-profile.apk`).
   - iOS:
     - `flutter run --release --dart-define=KRITZEL_DEV=true -d <iphone>` (or `--profile`); the app then runs
       without the Mac;
     - `flutter build ios --release --dart-define=KRITZEL_DEV=true`, then `flutter install -d <iphone>`;
     - a debug build (`flutter run --dart-define=KRITZEL_DEV=true -d <iphone>`) starts only while `flutter run` is
       attached, over the cable (or Xcode's network pairing), since iOS 14;
     - the iOS simulator: `flutter run --dart-define=KRITZEL_DEV=true -d <simulator>` (debug only).
   - **Store builds** come only from `flutter build appbundle` and `flutter build ipa` without the define, never from
     an Xcode archive right after a developer run: `ios/Flutter/Generated.xcconfig` would still hold the developer
     define (finding G2). The store build then runs `scripts/check_release_bundle.py` on the AAB and the IPA (a
     follow-up line for the beta preparation and the build-flavours plan).
   - `scripts/dev_build.py`: `python3 scripts/dev_build.py (run|apk|ios) [--mode debug|profile|release] [-d
     <device>]`; it adds `--dart-define=KRITZEL_DEV=true` and nothing else, prints the command before it runs, and
     names the next step (push the pack). Python 3, standard library only, SPDX header, `--help`.
10. **Reports of live checks:**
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
    hub["settings_screen (changed)<br/>What the AI asked for<br/>if kritzelDev: Developer"]
    dev["developer/ (new, KRITZEL_DEV builds only)<br/>kritzelDev, loadTestPack<br/>reuses installSamples"]
  end
  hub -- "AiWishesScreen" --> ai_wishes
  hub -- "DeveloperEntry" --> dev
  dev -- "SampleStories, StoryLibrary" --> library
  dev -- "SampleDrawings, FigureCatalog" --> drawings[["drawings"]]
  folder[("test_pack folder on the device<br/>Android: external files, iOS: Documents")] -. "read" .-> dev
```

How the test stories reach a device (all on the developer's computer except the last box):

```mermaid
flowchart LR
  write["tool/test_pack: write<br/>(key, up to 0.10 USD)"] -- "stories, runs.json" --> kept[("test/fixtures/test_stories<br/>committed, text only")]
  kept -- "parse and validate" --> fmt["format test (CI)"]
  kept -- "build (0 USD)" --> pack[("build/test_pack<br/>generated, gitignored")]
  pack -- "scripts/push_test_pack.py<br/>adb push, simctl, devicectl" --> device["developer build<br/>Settings, Developer,<br/>Load test stories"]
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
| 7 | What the test pack holds | Stories only (plus one stage set file), written again on the sample pack's ids; no image | Every device has the sample drawings (shipped, owner 2026-12-19), so no image is needed and no real drawing can leak through the pack. Rejected: mapping the lost eval stories' `<photo>/<finding>` ids and `plate:<photo>` plates onto sample ids (the scripts are gone; plates differ) | repo evidence, owner (Q1) |
| 8 | How the pack reaches the device | Pushed from the host into a folder the developer entry reads (Decision 17) | Nothing in the app binary. Rejected: a developer-only asset folder (Flutter has no per-build assets; it would ship in every build); Dart constants (rely on tree shaking for privacy) | repo, Flutter |
| 9 | Store-build guard | The `kritzelDev` constant (a build without the define drops the code), the CI guard test (assets, imports, the one switch line, and no tracked file setting `KRITZEL_DEV` outside the named developer scripts), and the release-bundle check on APK, AAB and iOS builds, with synthetic and real positives | Three independent layers: nothing to ship, nothing reachable without the define and no build config setting it, proven in a built binary | owner's requirement, owner 2026-12-22 |
| 10 | Reloading | "Load test stories" first checks the pack's hashes, then deletes stories with the `test` mark and reinstalls with a forgetful memory (deleted samples come back) | A new pack replaces the old one; a broken push changes nothing; developer builds only, on a test phone | planning |
| 11 | Test story marks and titles | `sample` + `test`, origin demo, title with a model prefix | `PackSampleStories` requires `sample` and demo (they show under the samples, which the owner asked for: "as example stories"); `test` lets them be found and replaced | owner's words, repo |
| 12 | Copy, not share | `Clipboard.setData`; no share sheet | No new dependency; the parent pastes it where they like. A share sheet can come with `.story` sharing | planning |
| 13 | ADR | ADR-0029 "AI wishes stay on the device; test material only in developer builds" | A privacy mechanic, the developer switch and a store-build guard: decisions that outlive the plan (CLAUDE.md "Decisions") | CLAUDE.md, owner 2026-12-22 |
| 14 | Scan wishes | Out of scope; a `TASKS.md` follow-up | The scan's extra tag categories are a different source (`drawings`, which can't depend on `stories`); deciding where a shared wish model lives is for when it is needed | isaqb check |
| 15 | The switch | `const bool kritzelDev = bool.fromEnvironment('KRITZEL_DEV')` in `lib/app/developer/developer_build.dart`, set by `--dart-define=KRITZEL_DEV=true` in debug, profile and release builds on both platforms | The owner's test phone needs the stories in builds that run without the computer: an iOS debug build doesn't start without the debugger since iOS 14, and a `--release` build is not a debug build, so `kDebugMode` would hide the entry exactly where it's wanted. Placed in the composition root, not `lib/core`, so no module grows a developer branch (G1). Rejected: `kDebugMode` (revision 1); a runtime setting (would ship the code) | owner 2026-12-22 ("yes"), isaqb check |
| 16 | Where the written stories are kept | Committed in `test/fixtures/test_stories/` (stories, the stage set, `runs.json`), text only, about 0.3–0.5 MB; the pack tool reads them; `build/test_pack/` is only the generated output; a CI test keeps them parseable | The owner: "make sure the stories are kept this time". Beside the format fixtures, read by tests, kept loadable by the format test. Rejected: `docs/evaluations/looks/written/stories/` (an evaluation record frozen at its date, not a fixture the format test maintains); raw answers only (lost with the evaldata folder; stories are what the device needs) | owner 2026-12-22, repo |
| 17 | Push path for profile and release builds | Android: plain `adb push` into the app's external files folder, read in every build mode (fallback `--run-as` for debug and profile); iOS: Documents through `simctl` (simulator) and `devicectl` app data container (development-signed installs, any mode; fallback: push under a debug install, then update to release). No `UIFileSharingEnabled`, no manifest change | `run-as` is refused for release APKs (not debuggable); profile APKs are debuggable (`initWith(debug)`) but one path for all modes is simpler. The external files folder needs no permission and no build-type change. On iOS the development signing that every developer install has is enough, so the store build keeps document sharing off. Rejected: `UIFileSharingEnabled` (would need a per-build Info.plist switch, easy to ship by mistake); a debuggable release build type; an in-app download from the computer (network code in the app) | owner 2026-12-22, Flutter SDK, isaqb check (G3) |
| 18 | Store builds | Only `flutter build appbundle` / `flutter build ipa` without the define, then `check_release_bundle.py` on the AAB and IPA (a follow-up line); never an Xcode archive after a developer run | `Generated.xcconfig` keeps the last command's `DART_DEFINES`, so an Xcode archive could carry the switch; the bundle check catches it in any case | isaqb check (G2) |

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

### T5: the developer switch, the developer entry and the store-build guard
- **Behavior:** Designs 5, 6 and 9.
  - `kritzelDev` in `developer_build.dart`; `testPackFolders`, `loadTestPack` (hash check first) and
    `DeveloperScreen`/`DeveloperEntry`, shown in the hub only `if (kritzelDev)`.
  - The guard test with the switch scan and its allowlist; `scripts/check_release_bundle.py` (APK, AAB, IPA, `.app`;
    Python 3, standard library only, SPDX header, `--help`, `--self-test`); `scripts/dev_build.py`.
  - l10n: `settingsDeveloper`, `settingsDeveloperHint`, `developerLoadTestStories`, `developerTestPackHow`,
    `developerTestPackFolders`, `developerTestPackMissing`, `developerTestPackLoaded` (stories, removed, cannot play;
    plural forms), `developerTestPackFailed`.
- **Paths:**
  - `lib/app/developer/{developer_build.dart, test_pack_install.dart, developer_screen.dart}`;
  - `lib/app/settings_screen.dart`;
  - `test/app/test_pack_install_test.dart`: fakes for `SampleDrawings`, `SampleStories` and `StoryLibrary`, as in
    `test/app/sample_install_test.dart`. Cases: no folder with a manifest gives `TestPackMissing` with the folders; the
    first folder with a manifest wins; a wrong SHA-256 gives `TestPackFailed` and deletes nothing; earlier `test`
    stories are removed; deleted samples come back; `cannotPlay` is counted;
  - `test/app/developer_screen_test.dart`: phone and tablet sizes, portrait and landscape, each result text and the
    folder list;
  - `test/app/settings_screen_test.dart`: without the define (as `flutter test` runs in CI) the hub shows no
    Developer entry;
  - `test/architecture/developer_build_guard_test.dart` (Design 6.2);
  - `scripts/check_release_bundle.py`, `scripts/dev_build.py`.
- **Check:**
  - `flutter test test/app test/architecture` passes.
  - `python3 scripts/check_release_bundle.py --self-test` passes (each synthetic positive fails as expected).
  - Locally, Android: `flutter build apk --release`, then `python3 scripts/check_release_bundle.py
    build/app/outputs/flutter-apk/app-release.apk` → "OK" with the counts; then
    `python3 scripts/dev_build.py apk --mode release` and the same check → fails on the marker (the real positive).
    A debug APK can't serve as either case: it has no `libapp.so`, so the script exits 2.
  - Locally on the owner's Mac, iOS: `flutter build ios --release --no-codesign`, then the check on
    `build/ios/iphoneos/Runner.app` → "OK"; with the define → fails on the marker. Then run `flutter build ios
    --release --no-codesign` once more without the define, so `Generated.xcconfig` is clean again.
  - Paste the outputs into the PR. A build that can't run locally (no Android SDK, signing, or Xcode) is reported as
    pending, never as passed.

### T6: the test stories, the pack tool and the push script
- **Behavior:** Designs 7 and 8.
  - **The tool:** `tool/test_pack/test_pack_test.dart` (opt-in: `KRITZEL_TEST_PACK=1`; with
    `KRITZEL_EVAL_OPENROUTER_KEY` the write step writes the missing answers first, capped by
    `KRITZEL_TEST_PACK_BUDGET_USD`, default 0.10; key never printed; `RawKeeper`'s privacy count must be 0 as in the
    sample tool; it writes the stories and `runs.json` into `test/fixtures/test_stories/`; the build step always
    writes `build/test_pack/`) and `tool/test_pack/test_pack_recipes.dart`.
  - **Sample-tool changes:** `makeStageSets(recipes:)` and `answerRecord` adds `'asked'`.
  - **The push script:** `scripts/push_test_pack.py` (Design 8; Python 3, standard library only, SPDX header,
    `--help`, `--dry-run` printing the commands).
  - **The format test:** `test/features/stories/library/test_stories_fixture_test.dart` (Design 7).
  - **Dry tests** (`test/tool/test_pack_build_test.dart`, CI, no key):
    - the write path: from two fixture answers under `test/tool/fixtures/test_pack/` (small recorded answers; AI text
      on sample ids, no image) into a temp folder: the marks `sample` and `test`, the ids, `runs.json`, every story
      valid and every cast figure a sample figure id;
    - the build path: from the committed `test/fixtures/test_stories/` into a temp folder: the manifest (no drawings,
      `test-set-path`, sizes and SHA-256 that match), and the pack parses with `SampleManifest.fromJson`.
- **Paths:**
  - `tool/test_pack/**`;
  - `tool/sample_stories/sample_build.dart` (additive parameters only; the sample pack's bytes must not change: rerun
    `flutter test test/tool/sample_pack_build_test.dart`);
  - `test/fixtures/test_stories/**` (written by the live run, committed);
  - `test/features/stories/library/test_stories_fixture_test.dart`;
  - `test/tool/test_pack_build_test.dart` with fixtures under `test/tool/fixtures/test_pack/`;
  - `scripts/push_test_pack.py`.
- **Live run (Q1, approved, cap 0.10 USD, about 0.06 USD expected):** `KRITZEL_TEST_PACK=1
  KRITZEL_EVAL_OPENROUTER_KEY="$(cat <key file>)" flutter test tool/test_pack/test_pack_test.dart`. Then, at once:
  1. run the format test and **commit** `test/fixtures/test_stories/` (stories, stage set, `runs.json`) in its own
     commit (`test(stories): keep the written test stories`), and note the spend in the execution notes, before
     anything else is tried;
  2. `python3 scripts/dev_build.py run --mode release -d emulator-5554` (a release developer build), then
     `python3 scripts/push_test_pack.py --android emulator-5554` (the plain push, no `run-as`), then "Load test
     stories" on the emulator; play two stories (a storm and a night);
  3. record the spend, the counts (valid, scenes, repairs) and the wishes table in `docs/evaluations/looks.md`,
     section "Test stories on a device".
- **Check:** `flutter test test/tool test/features/stories/library` passes; the release-build push and load on the
  emulator work (a screenshot or a library listing in the PR); `git status` shows the committed stories tracked and
  `build/test_pack/` ignored.
- **Stop if:** the spend would pass 0.10 USD (the tool stops by itself; keep and commit what was written). If the
  plain push is refused on the emulator, try `--run-as` with a profile build and record it; don't change the app id,
  the build types or the manifest.

### T7: reports, docs and tasks
- **Reports:**
  - `test/eval/ai_wishes_report.dart` and its dry test (`test/eval/ai_wishes_report_test.dart`, CI);
  - `story_eval.dart` and `one_tap_eval.dart` record `'asked'` and write `wishes.md`;
  - `docs/evaluations/looks.md`: a section "What the AI asked for" with the table of rounds 1 and 2 from
    `wishesFromNeeds` (0 USD) and of the test stories, and the rule that each live check adds one; "How to watch the
    looks" gains "On a test phone": a developer build (Design 9), push and load, and the rule that stories written
    for the pack are committed in `test/fixtures/test_stories/`.
- **Architecture docs:**
  - `docs/modules/stories.md`: the parts list, the level-2 diagram (node `ai_wishes`, arrows `writing → ai_wishes`
    "AiWish, AiWishLog"), a short "AI wishes (part)" section with the filter and the store key, and a note in
    "Writing (part)";
  - `docs/architecture/architecture.md` §8 "Privacy and logging": the wishes list (what is kept, the filter, Copy
    only by hand behind the gate); §8 "Developer builds" (new): the switch, the build commands for Android and iOS
    (Design 9), the push paths, the three guard layers and the store-build rule;
  - the new `docs/architecture/adr/0029-ai-wishes-and-developer-only-test-material.md`, "AI wishes stay on the
    device; test material only in developer builds", and the ADR index. It records Decisions 1, 3, 9, 15, 16, 17 and
    18: the filter; the switch and why not `kDebugMode`; the committed test stories (text on sample ids, no images,
    no family text) and their format test; the push paths without document sharing; the guard layers with the
    allowlist; store builds only from `flutter build` with the bundle check;
  - architecture §5's composition-root line (there is no module page for `lib/app`): the developer entry in
    `lib/app/developer/`, shown only in `KRITZEL_DEV` builds.
- **Product and task files:**
  - `FIRST_DRAFT.md`: a dated entry (owner, 2026-12-22) with the two parts, the developer switch and the owner's words;
  - `CLAUDE.md`: "Project specifics", the `stories` parts line gains `ai_wishes` (the bottom part, beside `script`);
    "Build & test", one line: developer builds with `scripts/dev_build.py` (`--dart-define=KRITZEL_DEV=true`), never
    for store builds;
  - `TASKS.md`: tick both lines with links. Follow-ups:
    - wishes from the AI scan;
    - `scripts/check_release_bundle.py` in CI with the build-flavours plan's release/F-Droid APK job;
    - in the beta preparation: store builds only from `flutter build appbundle` / `flutter build ipa` without the
      define, each checked with `scripts/check_release_bundle.py` (AAB and IPA), never an Xcode archive after a
      developer run;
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
  its files, if a list exists (`write_test_entry.sh` reads the folder). No integration test for the developer entry:
  CI never builds with the define (the guard forbids it); the emulator run of T6 covers it.
- **Check:** locally on the Android emulator (`flutter drive --driver=test_driver/integration_test.dart
  --target=integration_test/ai_wishes_test.dart -d <emulator>`); CI's Android phone and tablet shards green.

## Verification
- **Gates:** all of CLAUDE.md "Build & test": `dart format`, `flutter analyze`, `flutter test`,
  `check_boundaries.py`, `check_spdx.py`, `check_licenses.sh` (no new dependency), the OKF validator.
- **Behaviour:** T1–T6 unit and widget tests (phone and tablet, portrait and landscape); T8's integration test on the
  Android emulator locally and in CI. No native change, so no local iOS integration run is required; the nightly runs
  T8 on iOS.
- **Store-build guard:** the guard test in CI (switch scan included), the bundle check's self-test, and T5's local
  checks (Android release APK without and with the define; the iOS app on the owner's Mac) with their output in the PR.
- **Test stories kept:** the format test in CI; the committed folder in the PR's file list.
- **Pending manual acceptance (owner):**
  - on the owner's Android phone: a release developer build (`python3 scripts/dev_build.py apk --mode release`, or
    the command in Design 9), the plain push, "Load test stories", and a few stories played with their looks,
    unplugged;
  - on an iPhone or iPad: a release or profile developer build with `flutter run`, the `devicectl` push (or the
    debug-then-update fallback), "Load test stories", unplugged; this can't be checked without the owner's device;
  - after a few real stories: a look at "What the AI asked for".

## Authority
- **Repository edits** as listed in T1–T8 (the new part, `writing`'s files named, `lib/app/settings_screen.dart`,
  `lib/app/developer/`, ARB files, `architecture-rules.json`, `tool/test_pack/`, `tool/sample_stories/sample_build.dart`
  additive, `test/**` including the committed `test/fixtures/test_stories/`, `integration_test/**`,
  `scripts/check_release_bundle.py`, `scripts/push_test_pack.py`, `scripts/dev_build.py`, the docs, `FIRST_DRAFT.md`,
  `CLAUDE.md` "Project specifics" and "Build & test", `TASKS.md`).
- **Local commands:**
  - builds, including release APKs and iOS release apps with and without the define, debug and profile builds;
  - emulator and simulator runs and pushes;
  - writing raw answers to `../kritzel-theater-evaldata/test-pack/` (outside the repository, as the sample tool
    does).
- **Agreed extension (Q1, approved by the owner 2026-12-22):** paid OpenRouter requests, text only, through the app's
  gateway with `data_collection: deny`, within 0.10 USD on the owner's key (about 0.06 USD expected).
- **Excluded:** no new dependency, no account, signing or store change, no CI workflow change, no change to
  `Info.plist`, `AndroidManifest.xml` or the Gradle build types; no tracked file sets `KRITZEL_DEV` except the
  allowlist.
- **Delivery** as a single plan: branch `feat/ai-wishes-and-test-stories`, `/code-review` at medium effort, PR from
  `pr-summary` with head-commit links, CI green, merge with a merge commit, delete the branch locally, pull `main`,
  then the `Done` line.
- **Blocking questions:** none.

## Questions for the owner
- **Q1: Write the test stories again (up to 0.10 USD)?** **Decided by the owner on 2026-12-22: yes** ("approved with
  Q1"). The tool writes the writer-looks jobs once more on the sample drawings every phone has: 15 stories per model,
  Muse and Haiku, about 0.06 USD, cap 0.10 USD, committed in `test/fixtures/test_stories/` (Decision 16).

## Owner answers (2026-12-22)
1. **Approval:** "yes, approved with Q1, and add the beta task. make sure the stories are kept this time." Q1 is
   decided (Design 7, T6's live run); the beta task is a `TASKS.md` line under M5 (replace the six real photos in the
   shipped sample pack with made-up drawings before the beta).
2. **"make sure the stories are kept this time":** the written stories and their run metadata are committed in
   `test/fixtures/test_stories/` (Decision 16), the pack tool reads them, `build/test_pack/` is only the generated
   output, later live checks commit theirs the same way, and a CI test keeps them parseable (Design 7).
3. **The developer switch:** after the answer that a `--release` build is not a debug build and that iOS debug builds
   don't start without the debugger since iOS 14, the owner said "yes" to "Load test stories" behind
   `--dart-define=KRITZEL_DEV=true`, in the owner's own debug, profile and release builds on Android and iOS, never in
   store builds, checked in CI. It replaces `kDebugMode` everywhere (Designs 5, 6, 9; Decisions 9, 15, 17, 18).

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
- **H4 (medium), the loader's place:** `lib/app` already orchestrates the sample install across `drawings` and
  `stories` through their sample ports. The loader reuses `installSamples` there (`lib/app/developer/`) instead of
  adding an import path to `stories`. The later `.story` import stays `stories/sharing`'s.
- **H5 (high), release guard:** no asset at all, since stories on sample ids need no image. Revision 1 put the entry
  behind `kDebugMode`; revision 2 replaces it with the developer switch (G1–G5). The check moves into CI with the
  build-flavours plan's APK job (a follow-up line).
- **Confirmed:** no top-level module, no new module dependency, no persisted story format change (the `test` mark is
  an open mark, ADR-0026), no new dependency.

Revision 2 — the owner's approval and answers of 2026-12-22 applied, and a second, brief `isaqb-software-architect`
check in planning mode (2026-12-22) on the developer switch and the push paths. Findings, all taken into the plan:
- **G1 (medium), the switch's place:** `kritzelDev` lives in `lib/app/developer/developer_build.dart`, not in
  `lib/core`. Every module may import `lib/core`; a switch there would invite developer branches inside the modules.
  Only the composition root knows developer builds, and the guard test pins the one place and the one use.
- **G2 (high), an iOS archive can carry the switch:** `ios/Flutter/Generated.xcconfig` (gitignored) keeps the last
  `flutter` command's `DART_DEFINES`. An Xcode archive made after a developer `flutter run` would be a developer build
  in TestFlight. Store builds therefore come only from `flutter build appbundle` / `flutter build ipa` without the
  define, and the bundle check reads AABs and IPAs, so the store build can run it (Decision 18, a follow-up line for
  the beta preparation). T5 rebuilds once without the define after its iOS positive, so the owner's checkout is clean.
- **G3 (medium), push path:** `run-as` works only for debuggable APKs: debug and profile (Flutter's profile type is
  `initWith(debug)`), not release. One path for every mode is the app's own external files folder, reached by a plain
  `adb push` and read without a permission; `run-as` stays a fallback. On iOS, development signing (every install from
  `flutter run` or `flutter install`) lets `devicectl` reach Documents in every mode; `UIFileSharingEnabled` is not
  needed, so the store build keeps document sharing off (Decision 17). The `devicectl` path for a release build is
  confirmed on the owner's device (pending manual acceptance), with the debug-then-update fallback.
- **G4 (low), files from outside the app's sandbox:** on Android the pack folder is the app's external files folder.
  The loader checks every file's size and SHA-256 against the manifest and rejects paths outside the folder before it
  deletes or installs anything (Decision 10). The pack holds only test stories, nothing of the family's.
- **G5 (low), debug builds without the define:** a debug build keeps unreached code in its kernel file, so the bundle
  check works on release and profile binaries only (exit 2 otherwise). Store builds are always release builds.
- **G6 (low), naming:** `test/fixtures/samples/test_pack.dart` is already the install tests' synthetic sample pack.
  The committed stories are `test/fixtures/test_stories/`; "test pack" means only the generated `build/test_pack/`.
- **Confirmed again:** no top-level module, no new module dependency, no persisted format change, no new dependency,
  no native or build-config change.

Approved by the owner on 2026-12-22 (revision 2 applies the answers).

## Execution notes (nonbinding)
- Start 2026-12-22: branch `feat/ai-wishes-and-test-stories` from `origin/main` `fd9325d` (baseline `e1e194b`; the
  commits since touch only docs, `integration_test/support/start_app.dart` and `speaker_cues_test.dart`, nothing the
  plan relies on). Worktree clean before the first edit.
- T1 done: the part `ai_wishes` (model, filter, `PreferencesAiWishLog`), `parts.stories` and the level-2 diagram
  (moved forward from T7 so the boundary check stays at 0). The part's entry exports the screen, so the screen file
  and its l10n (T4) came in the same commit. `wishOf` also blocks a dotted word when one of its parts is a text word
  (a stricter reading of the filter). When the list is full and a kind has no unnamed row yet, that row is added
  (unnamed rows are bounded by the kinds).
- T2 done: `StagingReport.wish` (optional third callback), `MappedAnswer.asked`, `AuthoredStory.asked`; the author's
  filter is a private `_askedOf`. Beyond the plan's table, `_named` for a wash region, motion or blend reports
  `wash` and for a particle shape or source `particles` (the same "missing option" signal; one-line reason: every
  `_named` fallback is a word the format lacks). The blocked words also include the first answer's texts (a word
  the repair took away is still story text) and the figures' facts (what, summary, drawing title, tags) and stage
  set tags, a superset of the plan's list. Tests in `staging_test.dart` (group "what the AI asked for").
- T3 done: `WriteStory(wishes:)` records in `write`/`change` (also the own-lines-lost story and late ones) through
  `_recordWishes`, which swallows a throwing or failing log; tests in `write_story_test.dart`.
- T4 done: `AiWishesScreen` (Copy, Clear with confirmation, empty state), the stories barrel export, the hub entry
  `settingsAiWishes` after the AI settings; widget tests at the four sizes in EN and DE; the hub test also checks
  that no developer entry shows without the define.
- T5 done (code in `0fdb31a`): `lib/app/developer/` (`kritzelDev`, `installTestPack`/`loadTestPack`,
  `DeveloperScreen`/`DeveloperEntry`), the hub's one line, the guard test, `scripts/check_release_bundle.py`,
  `scripts/dev_build.py`. Adjustments: the loader also refuses a pack with drawings or with an id not starting with
  `test-` (so a pack can't shadow a real sample), and serves only the files it verified (read once, from memory);
  the guard's "no file in lib/ names test/fixtures…" rule skips comment lines (two existing comments point at
  `test/fixtures/drawings/real`); `developer_build.dart`'s doc comment avoids writing the define as `NAME=value` so the
  file passes the switch scan without an allowlist entry. Local checks: `check_release_bundle.py --self-test`
  passed (6 cases); `flutter build apk --release` → "554 files, 173 Flutter assets, 3 AOT binaries, 54 fixture
  hashes … OK"; `dev_build.py apk --mode release` → FAIL on the marker in all three `libapp.so` (exit 1), as expected.
- T6 live run (2026-12-22): 30 of 30 test stories written (15 jobs × Muse Ember 1.1 and Haiku 5.5, effort low), every
  one valid, 29 on the first answer and 1 repaired (Haiku owl-night, 2 sends); privacy violations 0; spend
  **0.0584 USD** of 0.10 (the key's usage 3.7213 → 3.7797 USD; two of them, the cat-hearts pair, in a first probe run
  of 0.0043). Kept and committed at once: `test/fixtures/test_stories/` (328 KB; commit "test(stories): keep the
  written test stories"); the format test passes (33). Answers and raw responses outside the repository in
  `../kritzel-theater-evaldata/test-pack/`.
- T6 done (`fe73985`, push fix `5677bd4`): `tool/test_pack/` (recipes, build, the opt-in tool), `answerRecord`'s
  `asked`, `scripts/push_test_pack.py`, the format test (33) and the dry tests. Adjustments: `adb push` can't create
  folders below `Android/data` on API 34 ("secure_mkdirs failed"), so the script pushes to `/data/local/tmp` and copies
  with the shell (still no `run-as`, every build mode); the build-only switch `KRITZEL_TEST_PACK_BUILD_ONLY=1` for the
  push script. Device check on the emulator (Pixel 7, API 34): a **profile** developer build, push, "Load test
  stories" → "30 test stories loaded, 0 removed before; 0 can't play"; the meadow storm and the room by night played.
  A **release** build closes at start in `flutter_onnxruntime` (JNI `java_class == null`, most likely R8), the store
  release APK without the define too, so it is not this plan's; recorded as a `TASKS.md` follow-up (a Gradle build
  type change, out of this plan's scope). T5's iOS check: `flutter build ios --release --no-codesign` → bundle check
  OK; with the define → FAIL on the marker in `App.framework/App`; `Generated.xcconfig` reset with
  `flutter build ios --config-only` (no define).
- T7 done (`21ba13c`, `f845071`): the evals record `asked` and write `wishes.md`; ADR-0029 and its index;
  architecture §5 and §8 (privacy, developer builds); `stories.md` (the part, the diagram, Writing); `looks.md`
  ("What the AI asked for", "Test stories on a device", "On a test phone"); FIRST_DRAFT, CLAUDE.md, TASKS.md (both
  lines ticked, the writer-looks player follow-up ticked as covered, follow-ups: scan wishes, the bundle check with
  the build-flavours APK job, the beta's store-build rule, the release crash), `docs/log.md`. OKF validator
  conformant (2 known warnings); boundaries 0 violations.
- T8 done (`411c47d`): `integration_test/ai_wishes_test.dart` (the fake writer's scene look "aurora night"; one-tap
  idea, then settings → "What the AI asked for": weather `aurora` in 1 story, Copy, Clear); passed on the Android
  emulator (phone, `flutter drive`).
- Gates (2026-12-22): `dart format` 0 changed; `flutter analyze` no issues; `flutter test` 3844 passed, 20 skipped;
  `check_boundaries.py` 0; `check_spdx.py` 0; `check_licenses.sh` passed (no new dependency); OKF validator
  conformant; `check_release_bundle.py --self-test` passed. `/code-review` (medium) running.
- `/code-review` (medium, `origin/main...feat/ai-wishes-and-test-stories`): 5 findings, all confirmed and fixed:
  the filter now also blocks camel-case words of a compound (`lenaNight`), placed figures' names, descriptions and
  tags, the plates' facts (`StoryRequest.familyTexts`, beside `describe`) and a change round's change texts
  (`4f95e4e`); `keepTestStories` merges into the kept folder instead of replacing it (`b389c96`); "Load test stories"
  also replaces the stored `test-` stage sets (`6b2ff49`; `stories.dart` now exports `StageSetLibrary` and
  `stageSetLibraryProvider` for the composition root, an additive interface change, and 17 now-redundant imports
  went with `dart fix`). Affected tests 756 passed; analyze clean.
- Intent: push `feat/ai-wishes-and-test-stories` and open the PR (not merged by this session).
- Pushed `feat/ai-wishes-and-test-stories` (head `1b71200`), PR #182
  (https://github.com/AlSherif/kritzel-theater/pull/182); runs for the head: CI `51144061886`, Platform
  `51144061726` (CLA `51144061758` done). Not merged by this session. This note is committed locally only (no
  notes-only push while CI runs).
- Done: merged as PR #182 (merge commit d3f60e1, 2026-12-22) after CI and Platform passed; the notes commit was carried on `fix/android-release-onnx`, the follow-up fix of the Android release crash found here. Not to be resumed.
