---
type: Decision
title: "ADR-0019: The family's sounds and voices live in audio"
description: Accepted - a top-level module audio owns sound and voice - playback of clips, the voices (own Piper voices with their voice packs and clip cache, system voices, Personal Voice), the family's voice choices and the Voices settings, later recordings and dictation - and depends only on resources; it speaks its own SpokenLine without script types; the voice packs are wired in one place; the theater and later stories and the editor use it.
tags: [adr, audio, voices, playback, recordings, structure, accepted]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-19T23:00:00Z }
---

# ADR-0019: The family's sounds and voices live in `audio`
Status: **accepted**: drafted in the [resources and audio spike](../../evaluations/architecture-spike-resources-audio.md)
(approved by the owner on 2026-12-18, "all as recommended", which approves the new top-level module), changed by the
owner on 2026-12-19 ("the voice engine should go into audio no?"; FIRST_DRAFT.md, "Review of \"Story foundations\", the
module structure and speech recognition"), built by plan [audio-voices](../../plans/m4-story-writing-1-audio-voices.md)
(2026-12-19). Amends [ADR-0021](0021-spoken-lines-clips-voice-packs.md); notes on [ADR-0009](0009-on-device-voices-only.md)
and [ADR-0010](0010-lines-as-audio-clips.md).

## Context
Recordings of lines come in M4, imports, snippets, effects and music in M5; the owner wants them handled like drawings
and figures: library items with tags, reused across stories, with "where used". The spike put them into a new module
`audio` and kept the voice engine (voice models, synthesized clips, system voices) in `theater`. Reviewing "Story
foundations" the owner moved the engine to `audio` as well: one owner for everything that sounds, and a theater that
only performs. The engine was about 4,000 lines of `theater`, built behind ports (`VoiceSource`, `AudioPlayback`,
`VoicePacks`) whose line type carried the script's `RoleId` and `Voice`.

## Decision
- **A top-level module `audio`** owns sound and voice, in enforced parts (like `stories`, ADR-0018): `playback`
  (`AudioPlayback`, `Clip`, the device's player), `voices` (`VoiceSource` with `SpokenLine`, `RoutingVoice`, the own
  Piper voices with the voice packs and the clip cache, the system voices, the Personal Voice with its channel
  `kritzel/audio/personal_voice`, the family's voice preferences and the Voices settings screen), later `recordings`
  (plan record-in-place: `audio.sqlite`, `<app documents>/audio/`, AAC `.m4a` mono, the record sheet, the Sounds tab
  body) and `dictation` (plan speech-recognition). Public entry `audio.dart`.
- **Dependencies:** `audio → resources` only; `audio` knows no stories, scripts, theater, AI or network and never plays
  a show. Users: `theater` (lines and clips), `stories` (until plan theater-performance only the `VoiceSource` type of
  its test parameters; later recordings), the editor (plan record-in-place), the composition root (licences, settings
  hub).
- **Its own line type:** `SpokenLine(text, language, speaker)` with `NarratorSpeaker` or `RoleLineSpeaker(String role,
  VoiceShape shape)`; `VoiceLimits` hold the same bounds as the script's voice limits. The theater maps its cast and
  role voices to them; the role voice rule (`roleVoices`) stays the theater's.
- **One wiring point for the voice packs** (review C3): `voicePacksProvider` is the only place that constructs
  `BundledVoicePacks`; the own voice, the voice of a show (`deviceVoiceProvider`), the Voices settings and the licence
  page (`registerVoiceLicences(VoicePacks)`) read it, so a store or F-Droid flavour changes one line.
- **Stored data keeps its names:** the preferences `theater.voice.<lang>`, `theater.narratorVoice.<lang>` and
  `theater.tempo`, the unpacked packs in `<app support>/theater/voice-packs/` and the clip cache in
  `<app cache>/theater/voice-clips/` move to `audio` unchanged (owner, 2026-12-19: "the SAME stored keys"; no copy of
  the packs again on Android).
- **Settings:** the stage settings stay in the theater ("Stage"); the settings hub shows "Stage" and "Voices".
- Recordings never leave the device except inside a `.story` export behind the parent gate (FIRST_DRAFT 2026-12-08).

## Alternatives
- *Voices stay in `theater`, recordings in `audio`* (the spike): two places that make sound, and a theater that is a
  playback engine as well as a stage. Rejected by the owner on 2026-12-19.
- *`audio` uses the script's `Voice` and `RoleId`:* an upward dependency on `stories`/`story_script` for two numbers.
  Rejected (owner: "prefer audio speaking its own `SpokenLine` without script types").
- *Rename the stored keys with a migration:* no gain for the family, a risk for their choices. Rejected.

## Consequences
- Level 1 gains `audio` with `theater → audio`, `stories → audio` and `audio → device` (text-to-speech, audio out,
  voice packs, Personal Voice); `theater` no longer talks to the device's audio itself.
- `TheaterScreen` reads its default voice from `audio`'s providers, so it needs a `ProviderScope` (the app has one; the
  developer player got one).
- "Delete all data" asks `audio` too once it holds recordings.
