---
type: Module
title: theater
description: Performs a story script as a paper-puppet show on a Flame stage, with captions and voices kept in sync.
tags: [module, core, player]
status: draft
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-08T18:00:00Z }
---

# theater
**Responsibility:** Performs a story script as a paper-puppet show on a Flame stage, with captions and voices kept in sync.
**Owns data:** none (voice settings travel inside the script's cast).
**Public interface:** `lib/features/theater/theater.dart`: theater screen that takes a `ValidScript` and an image loader for `FigureRef` (sprite PNG bytes) and `DrawingRef` (whole cropped drawings, for image backdrops), from M1.
**Depends on:** `story_script`; voices through its own `VoiceSource` port (device text-to-speech now, recorded lines as a later voice source).
**Invariants:** a missing sprite shows a placeholder instead of failing; the next timeline step starts only when the current line has been spoken; a voice failure falls back to timed captions (the line's estimated length on the stage clock) for the rest of the show.
**Internal layout:** `domain/` `TimelineRunner` (pure: plays a `ValidScript` through two ports), `StagePort` (all visuals and stage-clock waits, `Caption`), `VoiceSource` (speaking a line, `VoiceUnavailable`); `data/` `FlutterTtsVoice`, the `flutter_tts` adapter of `VoiceSource`; `presentation/` Flame game, stage scaling with letterbox, captions (from the Flame player).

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

Level 1 and the dependency rules: [architecture §5](../architecture/architecture.md#5-building-block-view).
