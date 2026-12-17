---
type: Decision
title: "ADR-0008: OpenCV built from source with a module subset"
description: opencv_dart's dartcv4 build hook compiles OpenCV from source for every target with only core, imgproc, imgcodecs and photo, instead of linking prebuilt binaries; the native build output is cached in CI.
tags: [adr, drawings, opencv, build, f-droid, app-size]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-08T18:00:00Z }
---

# ADR-0008: OpenCV built from source with a module subset
Status: accepted (approved by the owner with the plan [drawing-capture](../../plans/m2-capture-extract-4-drawing-capture.md), 2026-12-08).

## Context
`drawings` needs computer vision on the device: finding the paper sheet in a photo and straightening it (M2
drawing-capture), segmenting figures and inpainting actor-free backdrops (later M2 plans). The given stack names
`opencv_dart` (ADR-0001). Its native part, `dartcv4`, is a Dart build hook (native assets) that can either download
prebuilt OpenCV libraries or compile OpenCV from source with CMake.

Forces: the default build must be F-Droid-friendly (F-Droid builds apps from source and rejects prebuilt binaries
it cannot reproduce); the app must stay small enough for families' phones; CI time on the free runners is limited
(each platform job has step limits, paid runners are out of scope); the native build must work for Android (four
ABIs in a release, x86_64 for the emulator), iOS device and simulator, and the macOS/Linux hosts that run
`flutter test`.

## Options
1. **Prebuilt binaries** (`opencv_dir` or dartcv's download path): fastest builds, but the binaries come from a
   third-party release page, which F-Droid does not accept, and they include more modules than needed.
2. **Build from source with a module subset** (dartcv ≥ 2.2 default): the hook fetches the pinned upstream OpenCV
   source tag (and, on arm64, ARM's KleidiCV) and compiles only the chosen modules. Reproducible from source and
   smaller, at the cost of build time on every clean build.
3. **Another library** (pure-Dart `image`, platform APIs such as Apple Vision or ML Kit): no native build, but no
   perspective warp, contour and inpaint toolkit of the same depth; ML Kit breaks the F-Droid rule, platform APIs
   double the work per platform.

## Decision
Option 2. `pubspec.yaml` sets `hooks: user_defines: dartcv4: include_modules: [imgproc, imgcodecs, photo]` (`core`
is always included; `photo` brings inpaint for backdrops-and-preview). No `opencv_dir` or download path is used. All
OpenCV access stays in `drawings/data` behind domain ports (`PaperScanner`, later `Segmenter`). (Since plan
[drawings-inner-parts](../../plans/m4-story-spike-1-drawings-inner-parts.md), 2026-12-17: in the `data/` folders of
`drawings`' parts, `lib/features/drawings/<part>/data/imaging/`; the contact sheet of `stories` moved there, and the
OpenCV memory guard fails on an OpenCV import anywhere else.)

CI caches the hook output (`.dart_tool/hooks_runner`) per platform and dependency set (`pubspec.lock`, `pubspec.yaml`)
with `actions/cache`, saved right after the first successful build, so only the first run after a dependency change
compiles OpenCV. Step limits were raised for that first run. Local builds need CMake on the `PATH` (or in the
Android SDK); the hook finds Xcode, the NDK or the host compiler itself.

## Consequences
- Measured in the PR of [drawing-capture](../../plans/m2-capture-extract-4-drawing-capture.md) (2026-12-08): see architecture §11.
- A clean build compiles OpenCV once per target configuration: the debug APK job builds it for three ABIs (arm, arm64,
  x86_64), the emulator jobs for x86_64 only. CI cost is bounded by the cache; a cache miss costs the first run its build time.
- The build downloads source archives (OpenCV, KleidiCV) during the build, from their upstream hosts. An F-Droid
  recipe will likely have to pre-fetch these sources (as srclibs) instead, the same as for the
  `sqlite3` package, whose build hook downloads a hash-checked prebuilt SQLite today (both are M5 follow-ups in
  `TASKS.md`).
- Adding an OpenCV module is a one-line change in `pubspec.yaml` plus a longer first build; removing one shrinks the
  app. The module list is reviewed with every plan that adds OpenCV code.
- Licences: `opencv_dart`, `dartcv4`, OpenCV and KleidiCV are Apache-2.0, inside the allowlist.
