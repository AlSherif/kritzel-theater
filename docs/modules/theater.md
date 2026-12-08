---
type: Module
title: theater
description: Performs a story script as a paper-puppet show on a Flame stage, with captions and voices kept in sync.
tags: [module, core, player]
status: draft
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-08T23:00:00Z }
---

# theater
**Responsibility:** Performs a story script as a paper-puppet show on a Flame stage, with captions and voices kept in sync.
**Owns data:** none (voice settings travel inside the script's cast).
**Public interface:** `lib/features/theater/theater.dart`: `TheaterScreen(script: ValidScript, language: BCP 47 tag of the story text, images: TheaterImages, voice: VoiceSource?)` (null voice = device text-to-speech); `TheaterImages` (port: `figure(FigureRef)` sprite PNG bytes, `drawing(DrawingRef)` whole cropped drawing, null = not found); `VoiceSource` and `VoiceUnavailable`.
**Depends on:** `story_script`; voices through its own `VoiceSource` port (device text-to-speech now, recorded lines as a later voice source).
**Invariants:** a missing or undecodable sprite shows a placeholder instead of failing, a missing drawing plain paper; the next timeline step starts only when the current line has been spoken; a voice failure falls back to timed captions (the line's estimated length on the stage clock) for the rest of the show; the stage clock (Flame game clock) drives all timing; the stage is a fixed 16:9 box of 1600 × 900 units ([ADR-0007](../architecture/adr/0007-theater-stage.md)).
**Internal layout:** `domain/` `TimelineRunner` (pure: plays a `ValidScript` through two ports), `StagePort` (all visuals and stage-clock waits, `Caption`), `VoiceSource` (speaking a line, `VoiceUnavailable`), `TheaterImages`; `data/` `FlutterTtsVoice`, the `flutter_tts` adapter of `VoiceSource`; `presentation/` `TheaterScreen`, `TheaterGame` (Flame, implements `StagePort`), `FigureComponent`, `PlaceholderSprite`, `BackdropComponent`, `CurtainComponent`, `StageTween` (a visual's progress on the game clock), `CaptionOverlay`, `StageGeometry`.

## Playing a script
`TimelineRunner.play(validScript)` plays the scenes in order. Per scene: `StagePort.beginScene` performs the transition
into the scene; if the scene has a travel, its scroll (`StagePort.scroll`) and its `during` steps start together and
the travel ends when both have ended; then the timeline steps play one after another. A `TogetherStep` starts all its
children and ends when the last one has ended. A line shows its caption (`speakerName` null for the narrator, else the
cast name), is spoken by the `VoiceSource` with the speaker's voice (narrator: `Voice.standard`) and the show language,
and only then is the caption cleared and the next step started. `WaitStep` waits on the stage clock
(`StagePort.wait`); enter, exit, move and gesture steps go to `StagePort.animate`. The domain has no timers: every wait
completes on the stage clock.

If the voice throws (no engine, language not available), the runner waits the line's estimated length on the stage
clock instead (words at `ScriptLimits.wordsPerMinute` × voice speed, the formula of `estimateLength`) and does so for
every further line of the run. `cancel()` stops the voice; the runner then makes no further port calls and `play`
completes at once without error. A runner plays once; errors of the stage propagate out of `play`. `SayStep.recording`
is ignored until recorded lines arrive as a voice source; there is no pause yet.

`FlutterTtsVoice` sets language, pitch and rate per line (rate = 0.5 × speed, the plugin's normal rate on both
platforms) and completes a line itself on stop and on engine errors, because the plugin doesn't on every platform (a stop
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

## The stage
`TheaterScreen` lays out the largest 16:9 box that fits the screen, centered on a dark letterbox, with the
`GameWidget` and the caption overlay inside and a close button (top-left, at least 48 dp) on top. While it is open the
app is landscape-only and immersive; on close both return to the app defaults (Flutter can't read the previous
preference). It creates a `TheaterGame` and a `TimelineRunner(stage: game, voice: voice ?? FlutterTtsVoice(),
language)`, starts `play` once the game has loaded, shows a replay button when `play` completes (a new runner from
scene 0) and cancels the runner on close and on dispose.

`TheaterGame` is a `FlameGame` with a fixed-resolution camera (1600 × 900, origin top-left). On load it decodes every
image of the show from `TheaterImages`: the cast sprites, the sprites of backdrop items and the backdrop drawings
(scaled down to at most 2048 pixels on the longer side); a missing or broken sprite gets a `PlaceholderSprite` (a
paper cut-out silhouette in a color hashed from the figure id, labelled with the role name; backdrop items unlabelled).
Its `StagePort` behaviour:
- `beginScene` performs the scene's transition and `scroll` the travel, as described under "Scenes" below.
- `animate`: enter starts just outside the stage on `from` and walks to `to`; exit walks off toward `toward` and
  removes the figure; move walks to `to`, facing the direction of travel; walking bobs the figure. Bounce jumps `times`
  times 10 % of the stage height; wiggle swings ±8°; spin turns about the figure's center; flip runs the mirror
  through 0; scale changes the size factor and keeps it until the next scale step of the role in the scene. Each
  Future completes when its effect ends (Flame effects; the exact end state is set on completion).
- `wait` is a `TimerComponent` on the game clock; `showCaption` / `clearCaption` set a `ValueNotifier` the overlay
  listens to.

`FigureComponent` sits at the foot point; its scale is the size factor (base height 315 units, 35 % of the stage), so
scaling keeps the feet on the line. Inside, a hop layer lifts the figure (bob, bounce) and a turn layer at the figure's
center rotates and mirrors it. `CaptionOverlay` draws the bottom band in paper color with a font of 5 % of the stage
box height, at most three lines: a role's name in bold before its line, the narrator in italics without a name.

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
The world has four layers, back to front: the scenery (one `BackdropComponent` per stage-sized view; several while a pan
or a travel moves them), the roles, the curtain (`CurtainComponent`) and the paper veil of a fade. The behaviour follows
the `story_script` documentation of `Backdrop`, `SceneTransition` and `Travel` (plan
[player-scenery](../plans/player-scenery.md)):
- **Backdrops.** `ImageBackdrop`: the drawing scaled to fit inside the stage (contain), centered on paper color; a
  missing or undecodable drawing shows plain paper. `CanvasBackdrop`: the fill (solid, or a vertical gradient top →
  bottom) plus its items as static figures (placeholder if the sprite is missing) on their foot point, `scale` × the
  base height, mirrored when facing left, painted in list order back to front. Items never animate.
- **Opening view.** A scene opens on its travel's tile if it has a travel, else on its backdrop.
- **Cut:** the new view and the `onStage` roles appear at once.
- **Fade (d):** the paper veil covers the view in d/2, the scene switches behind it, the veil clears in d/2.
- **Curtain (d):** two red cloth halves close from the sides in d/2 (ease in-out), the scene switches behind them, they
  open in d/2. The curtain is drawn above the roles.
- **Pan (toward s, d):** the old view slides out to the side opposite s while the new view slides in from s, both over
  d (ease in-out). Roles on stage at the end of the old scene that are also in the new `onStage` stay visible and glide
  from their old screen position to their new placement (facing switched at the start, size factor back to 1); other
  old roles leave with the old view, other new roles arrive with the new view.
- **Travel (screens n, toward s, d):** `scroll` moves a strip of n tile repeats followed by the scene's backdrop at
  constant speed, so the roles appear to move toward s (the scenery moves the other way), and stops with the backdrop
  exactly in view. Roles keep their screen positions; the runner plays the `during` steps meanwhile.
- Every Future completes when its visual ends, on the game clock (`StageTween`). `activity`, `activityProgress` and
  `sceneIndex` tell tests where the stage is; `pauseWhen` freezes the engine at a moment for screenshots.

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

The start screen's sample show (`lib/app/demo/`) is a hand-written three-scene story in German and English that uses
every step kind and every kind of scenery; it is content of the composition root, not of the theater. Its figures and
the meadow are crayon-style drawings painted in code (`demo_art.dart`, `crayon.dart`), which `DemoImages` renders to
PNG once per ref.

Level 1 and the dependency rules: [architecture §5](../architecture/architecture.md#5-building-block-view).
