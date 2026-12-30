---
type: Evaluation
title: "The web stage: the theater's stage in a browser"
description: "Plan web-stage-spike's result (2026-12-30, 0 USD): the theater's real stage compiled for the web as a second composition root (`webplayer/webstage`), with pictures from a bundle made on the host by the app's own pictures port, the operating system's voices through speechSynthesis (local voices only), a player page with a searchable list and `#story-<id>` addresses, and play buttons on the owner's five-way ratings page. The publish site holds 71 of the five-way page's 120 stories on six made-up drawings (the run files of writers A and G are gone): 118 files, 54.7 MiB. Headless Chrome plays every measured story at a mean frame interval of 16.7 to 17.1 ms (60 Hz, at most 0.6 % of frames over 33 ms), first frame 0.33 to 0.55 s locally, 12.5 to 17.1 MB transferred on the first load, all from its own origin; WebAssembly works too (10.1 to 12.4 MB) but the site then exceeds the artifact limit. Safari's voices: 71 local, Chrome's: 180 local plus 19 network voices (never used). What does not work on the web: the own neural voices, recordings and sounds, scanning and editing."
tags: [evaluation, theater, stage, web, flutter-web, composition-root, voices, speech-synthesis, bench, artifact, m5]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-30T05:00:00Z }
---

# The web stage: the theater's stage in a browser

Plan [web-stage-spike](../plans/m5-single-web-stage-spike.md) (revision 3, 2026-12-30, 0 USD). The first pull
request wired the stage through ports ([ADR-0040](../architecture/adr/0040-the-stage-is-wired-through-ports.md));
this page is the second one's result: the same stage, compiled for a browser, playing the stories the owner rates.
Module page: [theater](../modules/theater.md); the package: `webplayer/webstage/`.

![The player: the list grouped by input, the chosen story with Play, Detail and the computer's own voice](web-stage/1-list-chosen.jpg)

## What was built
- **The package `webplayer/webstage`** (`kritzel_web_stage`), its own Flutter package that depends on the app by
  path: a second composition root. `lib/main.dart` wires the stage's ports for a browser and is the only file that
  touches the browser (`package:web`); the rest is plain Dart and runs under `flutter test` with a fake page (22
  tests). It imports the app only through `theater_stage.dart`, the model entries and the generated strings
  (guard: `test/architecture/stage_closure_guard_test.dart`).
- **Pictures:** `FetchedBundleImages`, the stage's `TheaterImages` port answered from packs. The packs are written
  on the host by the bundle builder (`test/eval/web_stage/`), which builds the drawings' libraries the way the app
  does (the cut assist with the recorded scan answer and the cut-out model's recorded masks, the plates painted
  out, the clean-inputs stage set saved) and asks the app's own `StageTheaterImages` everything each story's stage
  will ask. So the browser shows exactly what the app would; the dry run checks the pack's answers against the
  app's in `flutter test`.
- **Voices:** `BrowserVoice`, the stage's `VoiceSource` over `speechSynthesis`, with the operating system's voices
  only (`localService`); Premium before Enhanced before Apple's standard voice before the default, novelty voices
  last; a voice picker per story and a sound switch. Sound starts after the click on Play.
- **The player page** (`player/index.html`): the stories grouped by input, a search over input, title, letter,
  language and audience, `#story-<id>` opens a story and follows the address, Play, the stage's Detail.
  `#bench-<id>` plays a story silently and measures it.
- **The ratings page** (`index.html`): the owner's five-way page with a play button beside every bundled story; it
  opens the player in a layer over the page (an iframe of `player/index.html#story-<id>`), with "open in its own
  tab" and a close button, so the picks and the scroll place stay. Blind: a story is `<input>-<letter>`, and
  neither the index, a story file, a pack nor the ratings page names a writer (the build script checks). The
  owner's page carries a hidden reveal (the writers, the judge's readings, the overall table); the published copy
  is made without it (`withoutReveal`), and only the local build with `--writers` keeps it.
- **The scripts:** `scripts/build_web_stage.py --publish|--local [--writers] [--wasm]` (`--check` for its
  self-test) and `scripts/serve_web_stage.py [--local]` (127.0.0.1 only; `POST /result` stores a bench result).

![The ratings page with a play button pressed: the player in a layer, on the story the button names](web-stage/3-ratings-layer.jpg)

## The stories (the 24 inputs read first)
The bundle takes the five-way page's stories as its key (`five-inputs.key.json`) names them. Every input was read
before trusting a result: each names one of six made-up drawings, its language, audience and wish match the page,
and every cast names that drawing's figures (for example `little-tone-funny`: Ritter Rot, Ritter Gelb, a small
knight and the dragon; `adult-prompt-07`: the tadpole family's friends and dog).

| Input | Drawing | Language | Audience | Wish | Bundled | Not bundled |
| --- | --- | --- | --- | --- | --- | --- |
| little-tone-funny | knights-and-dragon-sideways | de | little | funny | C D E | A B |
| little-tone-calm | night-camp-with-moon | en | little | calm | B C D | A E |
| little-genre-rhyme | pony-under-a-rainbow | de | little | rhyme | A B C | D E |
| little-idea-01 | boy-in-the-kitchen | en | little | lost and found | A B E | C D |
| little-idea-02 | beach-day | de | little | birthday surprise | A D E | B C |
| little-pair-dreamy-musical | tadpole-family | en | little | dreamy | C D E | A B |
| child-tone-spooky | knights-and-dragon-sideways | en | child | spooky | B C D | A E |
| child-genre-detective | night-camp-with-moon | de | child | detective | A B C | D E |
| child-prompt-01 | pony-under-a-rainbow | en | child | a prompt | A B E | C D |
| child-lines-02 | boy-in-the-kitchen | de | child | own lines | A D E | B C |
| child-pair-spooky-fairyTale | beach-day | en | child | spooky | C D E | A B |
| child-tone-unbearablyBoring | tadpole-family | de | child | unbearably boring | B C D | A E |
| teen-audience-sarcastic-teen | knights-and-dragon-sideways | de | teen | sarcastic | A B C | D E |
| teen-pair-exciting-slapstick | night-camp-with-moon | en | teen | exciting | A B E | C D |
| teen-idea-03 | pony-under-a-rainbow | de | teen | new friend | A D E | B C |
| teen-prompt-04 | boy-in-the-kitchen | en | teen | a prompt | C D E | A B |
| teen-pair-unbearablyBoring-rhyme | beach-day | de | teen | unbearably boring | B D | A C E |
| teen-idea-04 | tadpole-family | en | teen | helping hand | A B C | D E |
| adult-pair-serious-detective | knights-and-dragon-sideways | en | adult | serious | A B E | C D |
| adult-pair-sadHopeful-ballad | night-camp-with-moon | de | adult | sad but hopeful | A D E | B C |
| adult-genre-fable | pony-under-a-rainbow | en | adult | fable | C D E | A B |
| adult-prompt-07 | tadpole-family | de | adult | a prompt | B C D | A E |
| adult-pair-sarcastic-fable | beach-day | en | adult | sarcastic | A B C | D E |
| adult-tone-sarcastic | boy-in-the-kitchen | de | adult | sarcastic | A B E | C D |

**71 of 120 bundled, none refused, no picture missing.** Every missing story has one reason: **its run file is not
there.** The stories of writers A and G lived in a `build/eval/story-quality/eval-inputs` folder that no longer
exists (only the five-way page keeps their texts), and writers H2's `teen-pair-unbearablyBoring-rhyme` was never
written to its run folder. Every bundled story was valid in its run, decodes with the app's reader and passes the
script rules. Because the page cannot be made again without the A and G texts, the ratings page is the owner's
existing `five-inputs.html` with the play buttons added by the same function `fivePage(..., play:)` uses.

**Per language, one pack per drawing.** A photo's German and English scan answers differ in their boxes and
sometimes in their counts, and each story names the findings of its own language's answer, so each drawing is cut
once per language (12 packs). The cut-out model's recorded masks were made on the German boxes; an English box
takes the mask of the German finding it overlaps most (box overlap 0.5 or more). Mouths come only for the German
findings (the recorded parts answers are the German scan's).

## Measurements
The screen of this Mac was locked during the run, and a visible browser window draws no frames then. So the bench
ran in **headless Chrome 160** (its own throwaway profile; `#bench-<id>` posts its result to
`scripts/serve_web_stage.py`), each story twice, the default build (dart2js with CanvasKit), Detail full, sound
off. Headless Chrome paces its frames itself, so these numbers say the stage keeps up with 60 Hz on this computer;
they are not a visible window's numbers. **Safari's frames are the owner's pending check** (Decision 10).

| Story (why) | Run | First frame | Stage open | Show | Frames | Mean | p90 | p99 | Over 33 ms | First load |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `little-idea-01-e` (lightest: one scene, two figures, sunset) | 1 | 551 ms | 750 ms | 27.5 s | 1,605 | 17.12 ms | 16.7 | 16.8 | 0.56 % | 14.80 MB |
| | 2 | 332 ms | 527 ms | 27.5 s | 1,636 | 16.80 ms | 16.7 | 16.8 | 0.24 % | 14.80 MB |
| `little-genre-rhyme-b` (middle: two scenes, eight placements) | 1 | 328 ms | 533 ms | 46.5 s | 2,755 | 16.87 ms | 16.7 | 16.8 | 0.22 % | 17.14 MB |
| | 2 | 378 ms | 582 ms | 46.5 s | 2,774 | 16.76 ms | 16.7 | 16.8 | 0.14 % | 17.14 MB |
| `adult-pair-sadhopeful-ballad-e` (heaviest: three night scenes, clouds, lights, 14 placements) | 1 | 327 ms | 530 ms | 124.0 s | 7,372 | 16.82 ms | 16.7 | 16.8 | 0.09 % | 12.53 MB |
| | 2 | 401 ms | 611 ms | 124.0 s | 7,418 | 16.71 ms | 16.7 | 16.8 | 0.05 % | 12.53 MB |
| `little-idea-01-e`, **`--wasm`** | 1 | 659 ms | 832 ms | 27.5 s | 1,624 | 16.93 ms | 16.7 | 16.8 | 0.18 % | 12.35 MB |
| `adult-pair-sadhopeful-ballad-e`, **`--wasm`** | 1 | 370 ms | 515 ms | 124.0 s | 7,403 | 16.68 ms | 16.7 | 16.8 | 0.04 % | 10.09 MB |

- The second run of each story is within 2 % of the first on the mean frame interval (the plan's limit: 15 %).
- **First load:** 12.5 to 17.1 MB transferred, all from the page's own origin (the result's resource list):
  CanvasKit for Chrome 5.5 MB, `main.dart.js` 3.5 MB, the reading font 1.5 MB, the drawing's pack 1 to 6 MB.
- **The site:** 118 files, 54.7 MiB (the packs 35 MB, CanvasKit for Chrome and for other browsers 12.2 MB). The
  build drops what the player never loads: the app package's own assets (21 MB: voices, the cut-out model, the
  sample pack), the text-cluster CanvasKit, the WebAssembly renderers, debug symbols.
- **WebAssembly** (`--wasm`, one try inside the plan's hour): it builds, plays the same and loads less, but the build holds
  both the WebAssembly and the JavaScript program and the site grows to 126 files and 69.7 MiB, over the artifact's
  64 MiB; `flutter_tts`'s web side (pulled in by the app's plugin list, not used by the web stage) fails the
  WebAssembly dry run's lint.
- Commands: `python3 scripts/build_web_stage.py --publish`, `python3 scripts/serve_web_stage.py`, then
  `http://127.0.0.1:8642/s/webstage/player/#bench-<id>`; results in `build/web_stage/results/`.

![A night scene on its drawing: the moon, the stars, the lantern's glow and the cat, as the app plays it](web-stage/4-night-camp.jpg)

## Voices
Listed on this Mac (German system language), by a small page on 127.0.0.1:
- **Safari 27.3:** 71 voices, all local. German: Anna (two sizes); English: Samantha, Daniel, Karen, Moira, Rishi,
  Tessa and the novelty voices. Safari marks **every** voice as the default and names the novelty voices in German
  ("Glocken", "Seifenblasen", "Flüstern"); its `voiceURI` tells them apart
  (`com.apple.voice.compact.de-DE.Anna`, `com.apple.speech.synthesis.voice.Bells`).
- **Chrome 160:** 180 local voices plus 19 network voices ("Google Deutsch" and others, never used). Chrome lists
  the network voices first and the Mac's own a moment later, its `voiceURI` is the voice's name, and the names are
  German too, with the Eloquence voices as "Eddy (Deutsch (Deutschland))".
- **This Mac has no Enhanced or Premium voice installed**, so both browsers would speak with Anna and Samantha in
  their standard size. Downloading "Anna (Premium)" or "Enhanced" voices in System Settings (Accessibility, Spoken
  Content, System voice, Manage voices) makes them the first choice. Siri's voices are not offered to web pages.
- What changed in the choice because of this: it goes by `voiceURI` and by names in English and German, and the
  voice list is read again on every `voiceschanged`. How the voices sound beside the app's own is the owner's ear
  (pending).
- **The own neural voices on the web (desk check, no build):** `flutter_onnxruntime` has a web side that needs the
  `onnxruntime-web` script and its WebAssembly loaded by the page; the phonemizers are plain Dart. But the two voice
  models are 72 and 79 MB, over the artifact's 32 MiB per file and 64 MiB per call, and slow for a first load. Not
  worth it for sharing; on a website of our own perhaps, loaded only after a click.

![A sunny scene on its drawing: the sun's glow, the clouds, the rainbow and the bird](web-stage/5-pony.jpg)

## What works and what does not
Checked in headless Chrome over the DevTools protocol (the screen was locked), on the publish build:

| Stage part | On the web |
| --- | --- |
| `stage` (figures, moves, captions, transitions) | Works: the three measured stories play to their end card (eight runs), five more open and play in the screenshots; every bundled story decodes and passes the script rules on the host. |
| `lighting` (lights, glows, shadows) | Works: the sun's glow, lamps, the night with stars and lantern light, the lit speaker. |
| `weather` (clouds, rain, stars) | Works in the measured stories (clouds, clear and cloudy nights); not every weather kind was looked at. |
| `effects` and `looks` | Works: the looks definitions load from the bundled `assets/theater/looks/`, the shaders compile. |
| Voices | The voice list and the choice work; that a voice is heard after the click is the owner's check. |
| Mouths | Only in German stories of the sample photos that have recorded parts answers. |
| Recordings and sounds | Silent: the web stage plays no clips (a silent `AudioPlayback`); recorded lines play as captions. |
| Scanning, cutting, editing, writing, the family's library | Not on the web: the web stage is a player only. |

**The owner's check of story C** ("Die Fahne ganz oben", 2026-12-30) found three faults the first build had in
every story; screenshots 4 to 6 are from the build after their fixes:
- **No background (web only, fixed):** the stage sized a drawing through `ImageDescriptor.encoded`, whose width the
  web engine doesn't know, and showed paper instead; it now decodes through `instantiateImageCodecWithSize`. Every
  bundled story stands on a drawing, so all 71 played on paper.
- **A second sun (bundle only, fixed):** the bundle's screens stood on a plate that still showed the fixed cut-outs
  it also placed, so a drawn sun, lamp, star, moon or cloud played twice (painted and lit on the plate, and as its own
  layer): 18 pack drawings, all 71 stories. The app's "make a stage set" places only what its plate painted out.
- **Huge figures (the app's writer, not fixed here):** the writer's request shows a placed figure's absolute scale
  as its size while the answer's size is relative to it, and the writers copied it, so a start size is the usual
  scale squared (story C: 1.59 → 2.52, 88 % of the stage height); 348 of 495 start placements in 62 of the 71
  stories. The eval inputs also skip the app's figure balancing. The app's stage plays the same story the same
  size (checked in a widget test on the same story and pack files). Follow-ups in `TASKS.md`.

The address works as the host needs it: `#story-<id>` and `#bench-<id>` are plain names, and the player keeps
them for itself (Flutter's own URL handling is off). Nothing is stored in the browser (the stage's styles are
passed, not read from `localStorage`).

![The player at 600 pixels wide: one column, "All stories" back to the list](web-stage/2-narrow-chosen.jpg)

## Fit for a shared page
- One multi-file artifact: the ratings page as `index.html`, the player under `player/`, relative addresses only,
  `<meta name="claude:search">` in both pages, 118 files under 32 MiB each, 54.7 MiB in all (limits: 256 files,
  32 MiB, 64 MiB). `publish.json` lists every file for the publish tool.
- **The check on the private artifact** (2026-12-30; the coordinator made it, the owner played it): the host runs
  WebAssembly (CanvasKit) and the player's iframe; a play button opens the right story in the layer; after Play the
  owner's system Premium voice speaks. **"Open in its own tab" does not open a tab:** the host's sealed frame lets no
  link open a new tab, not even to the page's own files (the host's rule, not the player's). On the website the link
  works; for an artifact a "Full screen" button would serve instead (a task for the website's stage 2). The first
  build showed no backgrounds, too-big figures and a doubled sun (story C, below); after the fixes the owner's page
  was made again. The five-writer round this page belongs to was cancelled by the owner the same day (FIRST_DRAFT.md,
  "The final round replaces the five-writer round"): the player stays, for the final round and for playing every
  local story.
- **The local build** (`--local --writers`) shows the writers beside the letters and, with `KRITZEL_REAL_DRAWINGS`
  naming a local sample pack of real drawings, adds the stories of those drawings under their own heading; it stays
  in the git-ignored `build/web_stage/local/` and is served on 127.0.0.1 only. Nothing of it is committed or
  published. **Tonight it holds no real-drawing story:** the owner's local pack (`samples/demo_pack`, sample drawing
  format 1) is older than the format the app reads now (format 2, with the stored measurements; no migrations before
  the release), so nothing of it installs, and the stories that name its figures (1,760 story files read in the pack
  and in the evaluation data: 1,432 in older story formats, 328 whose figures are not in a library) are skipped and
  counted in the build's report. A pack made again from the real photos with today's sample builder would fill it.

![A kitchen on its drawing: the lamp's light falls on the boy, the cake's candle glows, a caption in the reading font](web-stage/6-kitchen.jpg)

## The door to the website (Decision 12)
Not built. A page on `website/` would need: scripts and WebAssembly allowed (a Content-Security-Policy with
`script-src 'self' 'wasm-unsafe-eval'`), budgets for the player's size in `scripts/check_website.py`, a build step in
`scripts/build_website.py` and `pages.yml`, and then a CI job that builds the web stage (today the guards stand in
for it); the stories: the six best demo stories from story-quality plan 11's T0 stories only.

## Recommendations
1. Share the ratings page with the stage as the private artifact the coordinator makes from
   `build/web_stage/publish/site/`; if the host refuses WebAssembly or the frame, the owner uses
   `python3 scripts/serve_web_stage.py` locally.
2. Before the owner listens: install a Premium or Enhanced German and English voice on the Mac.
3. Keep the default build (dart2js); `--wasm` only once the site can drop the JavaScript fallback or the limit
   allows it.
4. To compare all five writers on the stage, write writers A and G's stories again from the five-way inputs
   (their run files are gone).
