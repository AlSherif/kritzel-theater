---
type: Module
title: audio
description: The family's sounds and voices - plays clips and speaks lines with the app's own voices or the device's (ADR-0019); parts playback and voices, later recordings and dictation.
tags: [module, generic, audio, voices]
status: draft
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-19T23:00:00Z }
---

# audio
**Responsibility:** the family's sounds and voices: plays a sound file as it is and speaks a line with the app's own
voices or the device's text-to-speech. Knows no stories, scripts, theater or AI.

## Structure (level 2)
Refines the `audio` block of the level-1 view ([architecture §5](../architecture/architecture.md#5-building-block-view)).
Each part is a folder `lib/features/audio/<part>/` with its own layers and an entry `<part>/<part>.dart`; `audio.dart`
exports from the parts' files directly. `python3 scripts/check_boundaries.py` enforces the parts (config `parts.audio`
in `architecture-rules.json`, `recordings` and `dictation` included before their folders exist).

```mermaid
%% arch:level-2 audio
flowchart LR
  subgraph audio_["audio (level-1 block; public entry audio.dart)"]
    playback["playback<br/>AudioPlayback, Clip, DevicePlayback"]
    voices["voices<br/>the voice engine (moved from theater)"]
    recordings["recordings (later)"]
    dictation["dictation (later)"]
  end
  voices -- "play clips" --> playback
  recordings -.-> playback
```
Dashed: parts that don't exist yet, with their allowed dependencies.
