---
type: Decision
title: "ADR-0029: AI wishes stay on the device; test material only in developer builds"
description: Accepted - the writer's answers that name an option the app lacks are counted on the device as AI wishes (kind plus a word only when it is shaped like an id and is no word of the story's or the family's texts), in the part ai_wishes of stories with its own shared_preferences key, shown behind the parent gate and copied only by hand. Test stories are kept in the repository as text on the sample pack's ids and reach a test phone only through a developer build (the compile-time switch KRITZEL_DEV) that reads a pushed folder; three guard layers and a bundle check keep the developer code and the test material out of store builds.
tags: [adr, stories, ai_wishes, privacy, developer, test-stories, release, accepted]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-22T20:00:00Z }
---

# ADR-0029: AI wishes stay on the device; test material only in developer builds
Status: **accepted** 2026-12-22 by the owner with plan
[ai-wishes-and-test-stories](../../plans/m4-single-ai-wishes-and-test-stories.md) revision 2 ("yes, approved with Q1,
and add the beta task. make sure the stories are kept this time."; Decisions 1, 3, 9, 15–18), checked with
`isaqb-software-architect` in planning mode. Under [ADR-0026](0026-robustness-and-extensibility.md) (unknown elements
are reported, never silently dropped) and the kids' privacy rule (CLAUDE.md "Hard rules").

## Context
The writer's answers sometimes name an option the app doesn't have (a weather `aurora`, the transition colour `day`):
the mapping plays a fallback and counts the case in `needs`, which only the evals see. The owner wants to see which
options the AI keeps asking for, to add the right ones; the kids' privacy rule forbids logging prompts or story text,
and round 1 of the writer-looks check showed the AI putting story words into closed fields ("und", "Kiste",
"Zimmer"). The owner also wants the evals' stories on a test phone, played in a build that runs without the computer,
and nothing of them, nor the code that loads them, in a store build. The writer-looks stories were lost because they
lived only in `build/`.

## Decision
1. **AI wishes, the filter:** a wish is a kind (an open id, `AiWishKind`: weather, time, mood, season, variant,
   colour, wash, particles, transition, action, effect, story mood, story look) and a word, kept only when `wishOf`
   passes it: shaped like an id (`^[a-z][A-Za-z0-9]{0,31}` with at most one dotted part) and not a word (case
   ignored; each dotted part and each camel-case word too) of the family's texts the request carries
   (`StoryRequest.familyTexts`: prompt, own lines, figure facts, stage set texts, placed figures' names,
   descriptions and tags, plate facts), of a change round's change texts, or of the story's title, outline or script
   texts. Otherwise the kind alone is counted. Never `needs` strings, stage wishes or effect texts.
2. **AI wishes, the owner and the store:** the part `stories/ai_wishes` (the bottom part beside `script`, no
   dependencies; `writing → ai_wishes`) owns the model, the filter, the `AiWishLog` port, its store
   (`PreferencesAiWishLog`, `shared_preferences` key `stories.aiWishes`, version 1, at most 200 rows, read under
   ADR-0026) and `AiWishesScreen`. `WriteStory` records the distinct wishes of every write and change (the one write
   path); a failure to record never fails a story. The list is shown in the settings hub (behind the parent gate),
   copied only by hand (`Clipboard`, no share sheet), cleared after a confirmation. Nothing is sent anywhere.
3. **The developer switch:** `const bool kritzelDev = bool.fromEnvironment('KRITZEL_DEV')` in
   `lib/app/developer/developer_build.dart`, set by `--dart-define=KRITZEL_DEV=true` (`scripts/dev_build.py`) in
   debug, profile and release builds on both platforms; read once, by the settings hub's one line. Not `kDebugMode`:
   an iOS debug build doesn't start without the debugger, and the owner's test phone runs release builds unplugged.
   In the composition root, so no module grows a developer branch.
4. **Test stories are kept as text:** written once per live check on the sample pack's drawings and stage sets (every
   device has them) with `tool/test_pack/`, committed in `test/fixtures/test_stories/` (stories, one extra stage set,
   `runs.json`: model, cost, tokens, repairs, wishes); no image, no family text; a CI format test keeps them loadable
   and migrated with the story format. `build/test_pack/` is only the generated pack.
5. **The push paths, without document sharing:** Android: `adb push` to `/data/local/tmp` and a shell copy into the app's external files
   folder (read in every build mode; no `run-as`; `--run-as` as the fallback for debug and profile); iOS: the app's Documents through
   `simctl` (simulator) or `devicectl` (development-signed installs). No `UIFileSharingEnabled`, no manifest or build
   type change. "Load test stories" checks every file's size and SHA-256 before anything changes, accepts only
   `test-` ids and no drawings, replaces the stories with the `test` mark and the stage sets with `test-` ids, and
   reinstalls with a forgetful memory.
6. **Three guard layers:** nothing to ship (no asset of test material; CI's `developer_build_guard_test.dart`),
   nothing reachable without the define (the constant drops the code; the guard checks the one switch read, the one
   hub line, the developer marker and test paths only in `lib/app/developer/`), and no tracked file sets the define
   outside `scripts/dev_build.py`, `scripts/push_test_pack.py` and the guard itself (Markdown may name it).
   `scripts/check_release_bundle.py` proves it on a built APK, AAB, IPA or `Runner.app` (the developer marker in the
   AOT binary, test material in the assets), with a self-test and a real positive.
7. **Store builds** come only from `flutter build appbundle` / `flutter build ipa` without the define, each checked
   with `check_release_bundle.py`; never an Xcode archive after a developer run (`Generated.xcconfig` keeps the last
   command's `DART_DEFINES`).

## Options considered
- **Wishes:** an allowlist of plausible words (rejected: a missing option is unknown by definition); a drift table
  (rejected: a schema bump for a counter list); inside `writing` (rejected: grows the largest part); `lib/app`
  (rejected: the composition root holds no data or rules).
- **Test material:** a developer-only asset folder (rejected: Flutter has no per-build assets, it would ship); Dart
  constants (rejected: privacy would rely on tree shaking); `kDebugMode` (rejected, see 3); a runtime setting
  (rejected: ships the code); `UIFileSharingEnabled` or a debuggable release build type (rejected: easy to ship by
  mistake); an in-app download from the computer (rejected: network code in the app).

## Consequences
- The owner sees which options the AI asks for without any story text leaving the device; every live check adds a
  "What the AI asked for" table (`test/eval/ai_wishes_report.dart`).
- Test stories survive the evals; a story format change migrates them or fails CI.
- A store build that carries the developer code or test material is caught by the bundle check; running it in CI
  waits for the build-flavours plan's release APK job (a `TASKS.md` follow-up), and the beta preparation checks the
  AAB and IPA.
- Wishes from the AI scan are not counted yet (`drawings` can't depend on `stories`; a shared model is decided when
  needed).

## Amendment (2026-12-23, plan [replace-real-drawings](../../plans/m5-single-replace-real-drawings.md)): the demo pack
The real children's drawings left the repository (the owner, 2026-12-22 and 2026-12-23), so the first sample pack,
built on them, is kept only in the owner's local `samples/demo_pack/`. A developer build's second action, "Load demo
pack", installs such a pack from the pushed `demo_pack` folder (`scripts/push_test_pack.py --demo`, the same push
paths as point 5): it checks every manifest file's size and SHA-256 first, refuses a pack with `test-` ids, and
installs through the shell's sample install with a forgetful memory, so the shipped pack's memory is untouched and a
second load installs nothing twice. Unlike the test pack it carries drawings, because its stories need them; the
material stays outside the repository and outside every build. The guard layers of point 6 cover it: the action sits
in `lib/app/developer/`, and `check_release_bundle.py` counts `demo_pack` among the test-material words. The test pack
keeps its refusal of drawings.

## Note: the narrow port for test material (2026-12-23, review "Lighting & looks" F4, plan [review-fixes-lighting-looks](../../plans/m4-single-review-fixes-lighting-looks.md))
"Load test stories" no longer uses the stage set write port: `stories` withdrew `StageSetLibrary` and
`stageSetLibraryProvider` from its barrel, and the installer removes test material through
`SampleStories.removeMarked(testMark, stageSetIdPrefix: 'test-')` and counts stories that can't play with
`SampleStories.castOnDevice`. The mark and the prefix stay in `lib/app/developer/`; `removeMarked` refuses the reserved
marks and an empty prefix, and `test/architecture/test_material_guard_test.dart` keeps its callers there.
