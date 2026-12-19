---
type: Decision
title: "ADR-0010: Lines play as audio clips with a known duration"
description: Accepted - the theater plays a line from an audio clip (bytes or file plus duration) when one exists, through a clip port next to TheaterImages and one audio playback adapter, and speaks it with text-to-speech otherwise; recorded lines (M4) and a later own neural voice use the same path.
tags: [adr, theater, voice, audio, recorded-lines, accepted]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-10T01:30:00Z }
---

# ADR-0010: Lines play as audio clips with a known duration
Status: **accepted** by the owner on 2026-12-10 (from the evaluation [neural-voice](../../evaluations/neural-voice.md));
the M4 ADR on recorded lines and audio items builds on it.

## Context
The theater speaks every line through the `VoiceSource` port; the `flutter_tts` adapter completes a line when the
platform reports it spoken, with platform-specific workarounds (iOS never answers a stopped line, Android answers 0).
M4 adds recorded lines (the child's voice, `.m4a` AAC mono, FIRST_DRAFT 2026-12-08) that play instead of TTS, and
an own neural voice (evaluation neural-voice) would render each line to audio before playing it. Both produce a clip
whose length is known before it plays.

## Options
1. **Keep only `VoiceSource`** and hide clips inside adapters: each source plays audio its own way; the stage never
   knows a line's length in advance.
2. **A clip port plus one playback adapter:** `theater/domain` gets `TheaterClips` (next to `TheaterImages`): the clip
   for a line or null; and `AudioPlayback`: play a clip, complete at its end, stop. The runner plays the clip if there
   is one, otherwise it calls `VoiceSource`.
3. **Everything as clips**, TTS included (render system TTS to a file first): uniform, but the platform file
   synthesis is less reliable than speaking, and system voices would no longer stream.

## Decision
Option 2. A clip is bytes or a file reference, a format (AAC/m4a or PCM/WAV) and a duration. The runner uses the
duration as the line's length (caption, animation, timeout) and the playback end as the normal completion. The
provider of clips is the module that owns them (per the M4 audio-items ADR); the theater only reads through the port,
as with images. An own neural voice would be a `VoiceSource` that renders a clip and plays it through the same
`AudioPlayback`, so it needs no further port.

## Consequences
- One audio player dependency in `theater/data` (licence on the allowlist, to be chosen in the M4 plan).
- The script needs a stable reference per line for a clip to attach to (a line id or the step index): part of the M4
  ADR and a storage format version bump with migration.
- Text-to-speech keeps working unchanged for lines without a clip; the voice failure fallback stays.
- Amended 2026-12-19 by [ADR-0021](0021-spoken-lines-clips-voice-packs.md): `AudioPlayback` and `Clip` are built
  (`audioplayers` adapter in `theater/data`, plays a clip unchanged); the own neural voice is a `VoiceSource` that renders
  clips and plays them through it, as decided here. `TheaterClips` follows with recorded lines (plan 4 of the batch
  "Story foundations").

- Note 2026-12-19 (plan [audio-voices](../../plans/m4-story-writing-1-audio-voices.md)): `AudioPlayback`, `Clip` and
  the `audioplayers` adapter now live in `audio`'s part `playback` ([ADR-0019](0019-sounds-and-voices-live-in-audio.md));
  `TheaterClips` stays in `theater` and returns `audio`'s `Clip`.
