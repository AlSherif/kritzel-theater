---
type: Module
title: theater
description: Performs a story script as a paper-puppet show on a Flame stage, with captions and voices kept in sync.
tags: [module, core, player]
status: draft
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-08T20:00:00Z }
---

# theater
**Responsibility:** Performs a story script as a paper-puppet show on a Flame stage, with captions and voices kept in sync.
**Owns data:** the family's theater settings in `shared_preferences` (keys prefixed `theater.`: preferred voice per language, narrator voice per language, tempo, speaker cue style `theater.cue`, caption style `theater.caption`); the per-role voice settings travel inside the script's cast; the own voices' packs (bundled assets `assets/voices/<pack>/`; on Android unpacked once into `<app support>/theater/voice-packs/<pack>-v<version>/`) and the rendered clips (`<app cache>/theater/voice-clips/`, at most 50 MB) ([ADR-0021](../architecture/adr/0021-spoken-lines-clips-voice-packs.md)).
**Public interface:** `lib/features/theater/theater.dart`: `TheaterScreen(script: ValidScript, language: BCP 47 tag of the story text, images: TheaterImages, voice: VoiceSource?, cueStyle: SpeakerCueStyle?, captionStyle: CaptionStyle?, clips: TheaterClips?)` (null clips = no recorded lines; null voice = `RoutingVoice.device()`: the own voice or the device's text-to-speech as the family chose; null styles = the stage settings), and for tests only `onProbe` / `TheaterScreen.probeOf(context)` giving a `TheaterProbe` (`@visibleForTesting`: `sceneIndex`, `activity` (`StageActivity`), `activityProgress`, `curtainClosed`, `veilOpacity`, `speakerCue`, `pauseWhen`, `resume`); `TheaterImages` (port: `figure(FigureRef)` → `FigureImage` (sprite PNG bytes + `SpriteOrientation`: `SpriteView` side/top/front/none and heading, [ADR-0012](../architecture/adr/0012-figure-orientation.md)), `drawing(DrawingRef)` whole cropped drawing, null = not found; `palette(DrawingRef)` the drawing's main colours as ARGB for the effects, null = none); `TheaterClips` (port: `clip(ClipRef)` → `Clip?`, a recorded line, [ADR-0022](../architecture/adr/0022-story-script-format-v2.md)); `VoiceSource` (`prepare`, `speak(SpokenLine)`, `stop`), `SpokenLine` with `LineSpeaker` (`NarratorSpeaker`, `RoleLineSpeaker`) and `VoiceUnavailable`; `registerVoiceLicences()` (the own voices' credits on the licence page); `VoiceSettingsScreen()` (the "Theater settings": stage styles with a live preview, voice picker, preview and tempo; for tests only `catalog`, `preferences`, `preview`, `stagePreferences`, `personalVoice`, `voicePacks` and `livePreview`).
**Depends on:** `story_script`; voices through its own `VoiceSource` port (the own voices and device text-to-speech now, recorded lines later); `flutter_onnxruntime` and `audioplayers` in `data/` (ADR-0021).
**Invariants:** a missing or undecodable sprite shows a placeholder instead of failing, a missing drawing plain paper; at most two scenes' scenery images are decoded at a time; the first scene's images are decoded before the show starts (as part of loading), every later scene waits at most 1.5 s (game time) for its images; the next timeline step starts only when the current line has been spoken; a voice failure falls back to timed captions (the line's estimated length on the stage clock) for the rest of the show; the stage clock (Flame game clock) drives all timing; the stage is a fixed 16:9 box of 1600 × 900 units ([ADR-0007](../architecture/adr/0007-theater-stage.md)); a voice that needs the network or isn't installed is never chosen or listed ([ADR-0009](../architecture/adr/0009-on-device-voices-only.md)); a speaker cue lives exactly as long as its caption and always leaves the figure at rest; a show doesn't change its styles mid-run.
**Internal layout:** `domain/` `TimelineRunner` (pure: plays a `ValidScript` through two ports), `StagePort` (all visuals and stage-clock waits, `Caption` with the speaking `role`; `effect` for stage effects), `theater_clips.dart` (`TheaterClips`), `stage_style.dart` (`SpeakerCueStyle`, `CaptionStyle`), `VoiceSource` (preparing and speaking a `SpokenLine`, `VoiceUnavailable`), `spoken_line.dart`, `role_voices.dart` (`roleVoices`, `defaultRoleVoices`), `audio_playback.dart` (`Clip`, `ClipFormat`, `AudioPlayback`, `PlaybackUnavailable`), `voice_packs.dart` (`VoicePack`, `VoicePackFiles`, `VoicePacks`), `TheaterImages` with `FigureImage` and `SpriteOrientation`, `sprite_turn.dart` (the display rule `spritePose`, `enterFacing`, `moveRotationDeg`, `turnDuration`, `bobsWhenWalking`), `voice_choice.dart` (`VoiceOption`, `VoiceQuality`, `Tempo`, `applyTempo`, `localVoicesFor`, `chooseVoice`, `chooseLineVoice`, `preferredVoiceFor`), `personal_voice.dart` (`PersonalVoicePort`, `PersonalVoiceAccess`, `NoPersonalVoice`); `data/` `RoutingVoice` (the theater's `VoiceSource`), `NeuralVoice` (the own voices), `neural/` (normalizers, G2P, Piper config and ids, PCM and WAV, `OnnxVoice` over `flutter_onnxruntime`), `BundledVoicePacks`, `ClipCache`, `AudioPlayerPlayback`, `FlutterTtsVoice`, the `flutter_tts` adapter of `VoiceSource`, `VoiceCatalog` (the device's voices from `getVoices` plus the Personal Voices), `PersonalVoiceChannel` (the iOS runner's method channel, `devicePersonalVoice()`), `VoicePreferences` and `StagePreferences` (`shared_preferences`); `presentation/` `TheaterScreen`, `VoiceSettingsScreen` with `StageSettingsSection` and its `PersonalVoiceCard` (with `TheaterProbe` in its part file `theater_probe.dart`), `TheaterGame` (Flame, implements `StagePort`), `SceneDrawings` (the per-scene image cache), `FigureComponent` (with the speaker cue layer and glow), `StageVignette` (the narrator's cue), `PlaceholderSprite`, `BackdropComponent`, `CurtainComponent`, `StageTween` (a visual's progress on the game clock), `CaptionOverlay` (band or `SpeechBubble`), `StagePreview` (the settings' live stage), `StageGeometry`. `presentation/effects/` holds the effect prototypes (see "Effects (prototypes)"), not exported and not used by the show yet.

## Playing a script
`TimelineRunner.play(validScript)` plays the scenes in order. Per scene: `StagePort.beginScene` performs the transition
into the scene; if the scene has a travel, its scroll (`StagePort.scroll`) and its `during` steps start together and
the travel ends when both have ended; then the timeline steps play one after another. A `TogetherStep` starts all its
children and ends when the last one has ended. A line shows its caption (`speakerName` null for the narrator, else the
cast name), is spoken by the `VoiceSource` with the speaker's voice (narrator: `Voice.standard`, marked `narrator: true`
so the family's narrator voice can speak it) and the show language,
and only then is the caption cleared and the next step started. `WaitStep` waits on the stage clock
(`StagePort.wait`); enter, exit, move and gesture steps (figure effects and transformations included) go to
`StagePort.animate`; `StageEffectStep` and `StageEffectEnd` go to `StagePort.effect`, which completes after the
step's own time (a lasting kind's 1 s fade-in, a sparkle's burst, an end at once) while a lasting effect plays on.
A figure effect's duration is exact (the mood's pace doesn't stretch it). The domain has no timers: every wait
completes on the stage clock.

If the voice throws (no engine, language not available), the runner waits the line's estimated length on the stage
clock instead (words at `ScriptLimits.wordsPerMinute` × voice speed, the formula of `estimateLength`) and does so for
every further line of the run. `cancel()` stops the voice; the runner then makes no further port calls and `play`
completes at once without error. A runner plays once; errors of the stage propagate out of `play`. A line with a `recording` asks
`TheaterClips.clip`; when a clip resolves, `AudioPlayback.play` plays it raced against the stage clock (its duration
plus 1 s, then it is stopped); no clips port, no clip, no playback or an error: the voice speaks the line. There is no
pause yet.

`FlutterTtsVoice` sets language, voice, pitch and rate per line (rate = 0.5 × speed × tempo, the plugin's normal rate
on both platforms; see "Voices" below) and completes a line itself on stop and on engine errors, because the plugin doesn't on every platform (a stop
during the line's setup ends it at once); an unavailable language, a failed line or an engine that doesn't answer
within 10 s throws `VoiceUnavailable`, and the next line tries the engine setup again. On iOS it
sets the playback audio category (audible with the silent switch on); the Android manifest declares the `TTS_SERVICE`
query (Android 11+).

```mermaid
sequenceDiagram
  participant R as TimelineRunner
  participant S as StagePort
  participant V as VoiceSource
  Note over V: FlutterTtsVoice in theater/data
  R->>S: beginScene(i, scene)
  S-->>R: transition done
  par travel
    R->>S: scroll(travel)
  and during steps
    R->>S: animate / showCaption
    R->>V: speak(line)
  end
  R->>S: showCaption(name, text)
  R->>V: speak(text, language, pitch, speed)
  V-->>R: spoken (or throws, then S.wait(estimate))
  R->>S: clearCaption()
  R->>S: animate(step) for enter, exit, move, gestures
```

## Voices
**Spoken lines** ([ADR-0021](../architecture/adr/0021-spoken-lines-clips-voice-packs.md)). The runner builds a
`SpokenLine` per `SayStep` (text, language, `NarratorSpeaker` or `RoleLineSpeaker` with the role's effective voice) and
gives the voice all of a show's lines in order at the start (`prepare`). **Role voices** (owner, 2026-12-18):
`roleVoices` (`domain/role_voices.dart`) gives each role whose script voice is the standard (1.0/1.0) a distinct
default from a fixed table in cast order (pitch 1.0, 1.2, 0.85, 1.3, 0.78, 1.1; speeds 0.9–1.1); a script voice of its
own wins; the narrator stays standard. Every synthesized voice gets these values: the system voices and the Personal
Voice through `setPitch`/`setSpeechRate`, the own voice by its length scale and resampling. Whether iOS applies pitch to
a Personal Voice is unverified (it renders no buffer for Personal Voices, so there is no other way): an owner device
check. A clip (a rendered line, later a recording) plays unchanged.

**Routing.** `RoutingVoice` (`data/`) sends each line to the own voice (`NeuralVoice`) or to `FlutterTtsVoice`, as
`chooseLineVoice` decides over the app voices (`VoiceOption.app`, id `app:<pack id>`) and, only when the family picked a
system voice or "Narrator only", the device's voices. App voices are listed first in their language and chosen
automatically while their pack is present. After an own-voice failure the rest of the show speaks with the system
voice; the runner's timed captions remain the last fallback. `RoutingVoice.onRoute` reports which voice spoke (tests).

**The own voices.** `BundledVoicePacks` (`VoicePacks` port) knows two packs: German `de-thorsten-medium` ("Thorsten":
rhasspy Piper Thorsten medium with apptor-g2p-de) and English `en-hifi-tts-92-medium` ("Cori": Piper hi-fi TTS 92 with
CMUdict and the northlight G2P). Their files are fetched at build time by `scripts/fetch_voices.py` (pinned revisions and
SHA-256 in `assets/voices/voices.lock.json`; not in git); a build without them has no packs and speaks with the system
voice. ONNX Runtime opens models by path: on iOS they are used where they lie in the app bundle, on Android copied
once per pack version, checked against the lock, older versions deleted. `NeuralVoice` loads a pack on the first line
of its language (models stay loaded while the app runs, `NeuralVoice.shared`) and renders lines one after another in
the order `prepare` got them: `normalizeGerman`/`normalizeEnglish` (numbers, times, ordinals, abbreviations),
`textPieces` (words and the pauses `, . ! ? ; :`), G2P per word (German: apptor's exception and English lists, compound
suffixes, the CTC model; English: CMUdict, northlight for unknown words, the US convention map), Piper ids, the VITS model
(`OnnxVoice` over `flutter_onnxruntime`), PCM resampled by the pitch (clamped 0.75–1.35) after rendering at the
compensated length scale (`pcm.dart`), a 16-bit WAV in the `ClipCache` (named by a hash of pack, version, phonemes,
length scale and pitch). No word is ever dropped: a word the model reads as nothing is spelled letter by letter.
`AudioPlayerPlayback` (`audioplayers`) plays the clip and completes at its end (or at the latest 2 s after its length).
Credits: each pack's `credits.txt` and licence texts go on Flutter's licence page (`registerVoiceLicences`, the
settings hub's "Licences"), the voice list shows one credit line per app voice.

**System voices.** Per line `FlutterTtsVoice` sets the language, then the voice `chooseLineVoice` picks for that language from the device's
voices (`VoiceCatalog`, read once per adapter, and once more when the family's choice isn't in that list, e.g. a
Personal Voice allowed meanwhile) and the family's preferred voice (`VoicePreferences`, read per line). A narrator line
takes the family's narrator voice while it is there ("Narrator only", see "Personal Voice" below); otherwise every line
follows `chooseVoice`:
1. the preferred voice for the line's language, if it is still installed and local;
2. otherwise the best local voice for the exact locale (`de-DE`), then for the same language (`de-*`), by quality
   premium > enhanced > normal > compact, ties by name; character voices (iOS novelty and Eloquence voices) and
   Personal Voices are never picked automatically;
3. otherwise none: only the language is set and the platform's default voice speaks.

The voice is set after the language (iOS `setLanguage` clears it), by name and locale plus the iOS identifier; if the
engine refuses it, the default voice speaks. Network voices and voices whose data isn't installed are never chosen or
listed ([ADR-0009](../architecture/adr/0009-on-device-voices-only.md)). The family tempo (slower 0.8, normal 1.0,
faster 1.2) multiplies the role's speed, kept within `ScriptLimits.minVoice`..`maxVoice` (`applyTempo`).

`VoiceCatalog` maps the plugin's string values: iOS quality `default` → normal, `enhanced`, `premium`; Android `very
high` → premium, `high` → enhanced, `normal`/`unknown` → normal, `low`/`very low` → compact; Android `network_required`
or the `networkTts` feature mark a network voice, the `notInstalled` feature a voice still to download.
`VoicePreferences` stores `theater.voice.<language code>` (absent = automatic), `theater.narratorVoice.<language code>`
(absent = the narrator speaks with the voice of every part) and `theater.tempo`; reads fall back to the defaults when
the store is unavailable.

`VoiceSettingsScreen` (titled "Theater settings"; opened from the gear button on the start screen, behind the parent
gate) shows the "Stage" section on top (see "Speaker cues" below), then the tempo choice, an always-shown one-line hint
that premium and enhanced system voices are free ("How?" expands the platform's install steps) and, per app language with the app's own first, the local voices: "Automatic: best voice" (with the
voice it picks now) and every voice with its quality label and locale. A choice is saved at once; "Listen" speaks a
sample sentence in that language with the saved choice (through `RoutingVoice`, so the app voice speaks when chosen).
The app voices come first in their language, labelled "App voice, offline" with their credit line; "Automatic" names
the voice it picks (the app voice while its pack is present). When the automatic pick is below "enhanced" or there is none,
the full hint card explains how to install better free voices (iOS: Spoken Content voices; Android: the engine's voice data).
The screen builds one `FlutterTts` for the list and the preview, because each `FlutterTts` takes over the plugin's
callbacks.

### Personal Voice (iOS 17+)
The parent's own Apple Personal Voice can speak in the theater on their devices; it is never shipped or sent (it stays
on the device, where iOS keeps it) and speaks through the same local `flutter_tts` path as every voice (ADR-0009).
`PersonalVoicePort` (`theater/domain`) answers the access (`unsupported`, `notDetermined`, `denied`, `authorized`),
asks for it and lists the Personal Voices; `PersonalVoiceChannel` (`theater/data`) implements it over the method
channel `kritzel/theater/personal_voice` that `ios/Runner/TheaterPersonalVoiceChannel.swift` registers (native code
home rule, ADR-0021) (`status`, `request`, `voices`: the
voices of `AVSpeechSynthesisVoice.speechVoices()` with `voiceTraits.isPersonalVoice`, only once authorized); Android,
other platforms and tests get `NoPersonalVoice`. `VoiceCatalog` marks a voice of `getVoices` the port lists
(`VoiceOption.personal`) and adds one `getVoices` misses; `localVoicesFor` lists Personal Voices first in their
language. Speaking sets the voice by its identifier (flutter_tts: `AVSpeechSynthesisVoice(identifier:)`).

In `VoiceSettingsScreen` the `PersonalVoiceCard` shows, below the voice hint: nothing when unsupported; "Use my
Personal Voice" when not asked yet (asks iOS only when tapped, the system's own one-time prompt); how to allow it in
the iOS Settings when denied; "No Personal Voice on this device" with how to create one; or a note that it is listed.
The screen checks the access again when the app returns to the foreground (e.g. from the iOS Settings). A Personal
Voice is listed first in its language, labelled "Personal Voice". Chosen in the list it speaks every part (pitch and
speed per role still apply); the switch "Narrator only" (with its own preview) makes it speak only the narrator, and
the figures keep the voice chosen in the list. The two exclude each other: turning "Narrator only" on while the
Personal Voice is chosen for every part sets every part back to "Automatic", and choosing it for every part turns
"Narrator only" off. The simulator can't create a Personal Voice: widget tests use a fake port, the integration test
checks that the runner's channel answers, and the real voice is checked on the owner's device.

```mermaid
flowchart LR
  app["lib/app start screen: settings button"] --> screen["VoiceSettingsScreen"]
  screen --> prefs["VoicePreferences (shared_preferences)"]
  screen --> stage["StagePreferences (shared_preferences)"]
  screen --> preview["StagePreview (TheaterGame demo)"]
  screen --> catalog["VoiceCatalog (flutter_tts getVoices)"]
  screen --> personal["PersonalVoicePort (domain)"]
  catalog --> personal
  personal --> channel["PersonalVoiceChannel: ios/Runner method channel kritzel/theater/personal_voice"]
  screen --> route["RoutingVoice (preview)"]
  runner["TimelineRunner: prepare, speak(SpokenLine)"] --> route
  route --> choose["chooseLineVoice (domain)"]
  route --> neural["NeuralVoice: G2P, ONNX Runtime, ClipCache"]
  route --> tts["FlutterTtsVoice"]
  neural --> packs["BundledVoicePacks (VoicePacks port)"]
  neural --> playback["AudioPlayerPlayback (AudioPlayback port)"]
  tts --> prefs
  tts --> catalog
```

## The stage
`TheaterScreen` lays out the largest 16:9 box that fits the screen, centered on a dark letterbox, with the
`GameWidget` and the caption overlay inside and a close button (top-left, at least 48 dp) on top. While it is open the
app is landscape-only and immersive; on close both return to the app defaults (Flutter can't read the previous
preference). An iPad with multitasking ignores the landscape lock, so in portrait the band below the stage says "Turn
the device for a big stage." (`turnDevice`, usability review U15); requiring full screen in `Info.plist` would lock it
but turns off Split View for the whole app, so it stays a hint. It creates a `TheaterGame` and a `TimelineRunner(stage: game, voice: voice ?? FlutterTtsVoice(),
language)`, starts `play` once the game has loaded, shows a replay button when `play` completes (a new runner from
scene 0) and cancels the runner on close and on dispose.

`TheaterGame` is a `FlameGame` with a fixed-resolution camera (1600 × 900, origin top-left). It decodes the images from
`TheaterImages` as described under "Image lifecycle" (drawings scaled down to at most 2048 pixels on the longer side); a
missing or broken sprite gets a `PlaceholderSprite` (a paper cut-out silhouette in a color hashed from the figure id,
labelled with the role name; backdrop items unlabelled). Its `StagePort` behaviour:
- `beginScene` performs the scene's transition and `scroll` the travel, as described under "Scenes" below.
- `animate`: enter starts just outside the stage on `from` and walks to `to`; exit walks off toward `toward` and
  removes the figure; move walks to `to`. How a figure turns depends on how its sprite is drawn (see "Orientation").
  Bounce jumps `times` times 10 % of the stage height; wiggle swings ±8°; spin turns about the figure's center; flip
  runs the mirror through 0 (for every view); scale changes the size factor and keeps it until the next scale step of the role in the scene. A
  figure effect plays on the figure's `FigureEffectLayer` (about the feet; a kept pose until `rest`, the next figure
  effect or the scene end); a transformation swaps the role's figure for this scene with its look (a sparkle around
  it, a spin, or at once), keeping position, facing, size, a kept pose and a walk in place. Each Future completes when its effect ends (Flame
  effects; the exact end state is set on completion).
- `effect`: a stage effect on `StageEffects` (back layer behind the figures: clouds, moon, sun, stars; front layer
  over them: light tints, rain, snow, wind, sparkles), with its colours from the scene drawing's palette (asked once per drawing while loading), the story's
  mood and style (`TheaterGame(mood:, style:)` from the script); a sparkle with a target plays around that figure; an
  end fades the named kind (or all) out. Effects end with their scene.
- `wait` is a `TimerComponent` on the game clock; `showCaption` / `clearCaption` set a `ValueNotifier` the overlay
  listens to and start / end the speaker cue (see "Speaker cues").

`FigureComponent` sits at the foot point; its scale is the size factor (base height 315 units, 35 % of the stage),
starting at the placement's `scale` and kept while the role enters, exits, pans and travels in the scene, so scaling
keeps the feet on the line. A placement's `figure` plays the role in this scene instead of the cast figure. Inside, back to front `this → hop → cue → heading → turn → art`: a hop layer lifts
the figure (bob, bounce), a cue layer at the foot point carries the speaker cue, a heading layer at the figure's center
holds the rotation of a sprite drawn from above, and a turn layer inside it rotates the figure (wiggle, spin; both
reset only this layer, so the heading stays) and mirrors it, and holds the glow behind the art.

**Orientation** ([ADR-0012](../architecture/adr/0012-figure-orientation.md)). The script's `Facing` is the look on
stage; the sprite's `SpriteOrientation` from `TheaterImages` says how it is drawn (a placeholder or a figure without
information: side, looking right). The display rule `spritePose` (the same case table as `drawings`' `displayPose`)
shows a wanted look: side views are mirrored iff the drawn look differs; top views are rotated by (wanted angle −
heading), 0° for right and 180° for left; front and undirected figures are mirrored iff the wanted look is left. It
applies to placements, the pan carry-over and backdrop items. `Facing.asDrawn` shows the sprite as drawn until the
figure first moves (`drawnFacing` names the look it has then, for flips and sides). On moves: a side view turns to look along x and bobs; a
top view turns the shortest way to point along the move (start to target, y up) over min(250 ms, a quarter of the
move), keeps that rotation and glides without a bob; front and undirected figures never turn (they also enter as
drawn) and bob. `CaptionOverlay` draws the bottom band in paper color with a
font of 5 % of the stage box height, at most three lines: a role's name in bold before its line, the narrator in
italics without a name; or the speech bubble (see "Speaker cues").

## Effects
The effects spike ([evaluation](../evaluations/effects.md), plan effects-spike) built stage and figure effects as Flame
components in `presentation/effects/`; the M4 script format change
([script-format-change](../plans/m4-story-foundations-4-script-format-change.md), [ADR-0022](../architecture/adr/0022-story-script-format-v2.md))
wires them in: `TheaterGame` holds `StageEffects.back` (behind the figures) and `.front` (above them), every
`FigureComponent` a `FigureEffectLayer`; `StagePort.effect` and `animate` drive them from the script's steps.
- `effect_look.dart` and `effect_palette.dart` (pure Dart): `EffectKind` (stage: sparkle, night, day, light, rain,
  wind, clouds, snow; figure: bow, stretch, squash, tilt, shake, wobble, hop, fall over, grow, shrink, spin),
  `EffectMood` (speed, overshoot, darkening), `EffectStyle` (paper, crayon), `EffectLook` (kind, intensity, palette,
  mood, style, duration, direction, point), and `effectPalette`: the effect's colours from the drawing's main colours
  (`TheaterImages.palette`, from `drawings`' measurement) by one rule per kind, with crayon fallback colours. The
  script's `StoryMood` and `StoryStyle` map to `EffectMood` and `EffectStyle`.
- `paper_shapes.dart` (`PaperAtlas`: cut-out shapes drawn once into one atlas image, paper with a crayon edge and a
  shadow, or crayon strokes), `paper_particles.dart` (`PaperParticles`: one `drawRawAtlas` per field, stop-motion
  steps of 1/12 s for paper, bursts and streams, `ParticleBudget`: 150 per effect, 300 per stage), `stage_light.dart`
  (`StageLight`: multiply and screen tints, a lamp's light pool, the crayon hatching of `shaders/paper_light.frag`;
  `SkyCutouts`: moon, stars, sun), `stage_effects.dart` (`StageEffects`: one light at a time, one of each weather
  kind, stacking sparkles) and `figure_effects.dart` (`FigureEffectLayer`: a layer between the foot point and the art
  that turns and scales about the feet; lasting poses until a new effect or `reset`).
- Reduced motion: particle fields become a few still cut-outs that fade; figure one-shots don't move; lasting poses are
  taken in 0.2 s.
- The developer story player (`tool/story_player_main.dart`, debug-only) has an effects lab and plays the story
  spike's answers mapped to format v2 (see the evaluation, "How to watch the effects").

## Speaker cues
While a line plays, the stage shows who speaks (plan [speaker-cues](../plans/m2.5-figure-model-library-1-speaker-cues.md)). The runner puts the
speaking role into `Caption.role` (null for the narrator); `TheaterGame.showCaption` starts the cue, `clearCaption`
ends it (it fades out over 200 ms; the cue layer then rests at angle 0, scale 1, no offset). All cues run on the game
clock in `FigureComponent.update`, independent of the step effects, so they compose with any gesture or move of a
`together` group. Styles (`SpeakerCueStyle`, app setting `theater.cue`, default `glow`):
- *glow:* the art's silhouette, widened, blurred and tinted warm gold `#FFC94D`, drawn twice behind the art inside
  the turn layer: a soft halo reaching 7 % of the art height (`FigureComponent.glowReach`) and a tight rim at a third
  of that; alpha pulses 0.7 ↔ 1.0 at 1.2 Hz (owner's phone check 2026-12-14: the 3 % halo was barely visible).
- *wiggle:* the cue layer rocks ±3° about the foot point at 2.5 Hz.
- *spotlight:* every other figure on stage dims to 70 % brightness over 250 ms (a colour matrix on its turn layer);
  a figure entering during the line is dimmed too.
- *breathe:* the cue layer's scale pulses 1.0 ↔ 1.04 at 1.2 Hz about the foot point.
- *hop:* one hop of 4 % of the stage height over 300 ms when the line starts.
- *none:* nothing.

The narrator gets `StageVignette` (edges darkened up to 25 % alpha, pulsing at 0.6 Hz, above the roles and below the
curtain) for glow and spotlight and nothing for the moving styles. A role that is not on stage gets no cue; a speaker
entering during its own line gets it (and its spotlight) when it appears, a hop only once it has arrived; a speaker
leaving mid-line ends the cue (the others brighten again); a figure removed mid-cue is reset at once. When the platform
asks for reduced motion (`MediaQuery.disableAnimationsOf`), wiggle, breathe and hop show as glow.

Captions (`CaptionStyle`, app setting `theater.caption`, default `band`): *band* as above; *bubble* is a paper
`SpeechBubble` (same font rules, at most three lines, at most 45 % of the stage wide) above the speaker's head with its
tail on the head point (`TheaterGame.speakerHead`: the top centre of the figure's current bounds, updated every frame;
a change that comes while widgets build, as when Flame's `GameWidget` runs `update(0)` in its layout, is written after
the frame, so the bubble is never notified during a build),
clamped sideways inside the stage box and below the head when there is no room above; no name. A line that doesn't fit into the bubble's three lines uses the band. The narrator, an
off-stage speaker and a speaker that just left use the band. `TheaterScreen` reads both settings once when it opens
(`StagePreferences`, reads never fail); the constructor's `cueStyle` / `captionStyle` override them.

The "Stage" section of the settings shows six cue tiles and two caption tiles (saved at once; their labels are
`TileLabel`s from `lib/core/widgets/tile_label.dart`: a single word shrinks to one line instead of breaking, usability
review U14) and `StagePreview`, a
small 16:9 `TheaterGame` with two placeholder figures that take turns speaking a localized line every 2.5 s with the
chosen styles (no voice); a change applies at once (`TheaterGame.cueStyle` is settable). Phone portrait: one column;
wider: tiles and preview side by side. Because the preview animates continuously, tests of the settings never
`pumpAndSettle` while it runs (widget tests pass `livePreview: false`).

```mermaid
flowchart LR
  start["_StartScreen (lib/app)"] -->|"Navigator.push"| screen["TheaterScreen"]
  demo["sampleShow + DemoImages (lib/app/demo)"] --> start
  screen --> box["16:9 stage box + letterbox"]
  box --> game["TheaterGame implements StagePort"]
  box --> captions["caption overlay"]
  screen --> runner["TimelineRunner"]
  runner --> game
  runner --> voice["VoiceSource: FlutterTtsVoice"]
  game --> figures["FigureComponent + placeholder"]
```

## Scenes
The world's layers, back to front: the scenery (one `BackdropComponent` per stage-sized view; several while a pan
or a travel moves them), the stage effects behind the figures, the roles, the stage effects in front, the narrator's
vignette, the curtain (`CurtainComponent`) and the paper veil of a fade. The behaviour follows
the `story_script` documentation of `Backdrop`, `SceneTransition` and `Travel` (plan
[player-scenery](../plans/m1-script-player-4-player-scenery.md)):
- **Backdrops.** A `ScreenBackdrop` that reaches the theater unresolved plays paper (`stories` resolves screens
  first). `ImageBackdrop`: the drawing scaled to fit inside the stage (contain), centered on paper color; a
  missing or undecodable drawing shows plain paper. `CanvasBackdrop`: the fill (solid, or a vertical gradient top →
  bottom) plus its items as static figures (placeholder if the sprite is missing) on their foot point, `scale` × the
  base height, turned to their `facing` by the display rule (a sprite drawn from above rotates about its centre, which
  stays above the foot point), painted in list order back to front. Items never animate.
- **Opening view.** A scene opens on its travel's tile if it has a travel, else on its backdrop.
- **Cut:** the new view and the `onStage` roles appear at once.
- **Fade (d):** the paper veil covers the view in d/2, the scene switches behind it, the veil clears in d/2.
- **Curtain (d):** two red cloth halves close from the sides in d/2 (ease in-out), the scene switches behind them, they
  open in d/2. The curtain is drawn above the roles.
- **Pan (toward s, d):** the old view slides out opposite s while the new view slides in from s (left, right, up or
  down: along x or y), both over d (ease in-out). Roles on stage at the end of the old scene that are also in the new
  `onStage` stay visible and glide from their old screen position to their new placement (facing switched at the start
  by the display rule, size factor gliding to the new placement's scale, a kept pose back to rest; a role played by
  another figure in the new scene glides across as that figure); other
  old roles leave with the old view, other new roles arrive with the new view.
- **Travel (screens n, toward s, d):** `scroll` moves a strip of n tile repeats followed by the scene's backdrop at
  constant speed (along x or y), so the travellers appear to move toward s (the scenery moves the other way), and
  stops with the backdrop exactly in view. The travellers stay at their places and walk in place; the scene's other
  placements arrive with the backdrop; the runner plays the `during` steps meanwhile.
  Only the strip views in sight plus the next one are built and mounted; a view that has scrolled out is unmounted.
- Every Future completes when its visual ends, on the game clock (`StageTween`). `activity`, `activityProgress` and
  `sceneIndex` tell tests where the stage is; `pauseWhen` freezes the engine at a moment for screenshots. Tests outside
  the module reach them only through `TheaterProbe`; Flame unit tests in `test/features/theater/` use the game directly.

```mermaid
stateDiagram-v2
  [*] --> Transition: beginScene(i, scene)
  state Transition {
    [*] --> Cut
    [*] --> Fade: fade out d/2, switch, fade in d/2
    [*] --> Curtain: close d/2, switch, open d/2
    [*] --> Pan: views slide over d, shared roles glide
  }
  Transition --> Travel: scene.travel != null, view shows tile
  Transition --> Timeline: no travel, view shows backdrop
  Travel --> Timeline: scroll ends on backdrop, during steps ended
  Timeline --> [*]: next beginScene or end
```

## Image lifecycle
Family drawings are up to 2048 px each, so the stage doesn't hold every drawing of a show (plan
[theater-hardening](../plans/m2-capture-extract-3-theater-hardening.md)):
- **Role sprites** (the cast figures, the placements' own figures and the transformations' figures) are decoded in
  `onLoad` and kept until the stage is removed; so are the scene drawings' palettes.
- **Scenery images** of a scene are the drawing of an image backdrop and the sprites of canvas items whose figure is not
  a cast figure, for the backdrop and the travel tile. `SceneDrawings` holds them for the current scene and the next
  (after the last scene the next is the first, so a replay starts prefetched). `onLoad` decodes scene 1 and then starts
  scene 2.
- `beginScene(i)` plays at once when scene i's images are ready; otherwise it waits at most 1.5 s of game time and then
  plays with paper (or a placeholder) for what is still missing, so the show never stalls; such a scene stays on paper
  even if the image arrives later (its views are built when the scene starts). After the transition, every
  image outside scenes i and i + 1 is released and scene i + 1 is requested.
- A released image is disposed on the next frame, after the removed views have left the Flame tree, so no view draws a
  disposed image; a decode that ends after its image was released is disposed at once. Removing the stage disposes all.

```mermaid
sequenceDiagram
  participant R as TimelineRunner
  participant G as TheaterGame
  participant C as SceneDrawings
  G->>C: onLoad: decode scene 1, prefetch scene 2
  R->>G: beginScene(1)
  G->>C: wait for scene 1 (≤ 1.5 s)
  G->>C: prefetch scene 2, release unused
  R->>G: beginScene(2)
  G->>C: wait for scene 2, prefetch scene 3, release scene 1 drawings
```

The start screen's sample show (`lib/app/demo/`) is a hand-written three-scene story in German and English that uses
every step kind and every kind of scenery; it is content of the composition root, not of the theater. Its figures and
the meadow are crayon-style drawings painted in code (`demo_art.dart` with the `Crayon` toolkit from `lib/core/crayon.dart`, which the effects use too), which `DemoImages` renders to
PNG once per ref.

Level 1 and the dependency rules: [architecture §5](../architecture/architecture.md#5-building-block-view).
