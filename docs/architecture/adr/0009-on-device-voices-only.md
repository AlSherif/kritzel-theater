---
type: Decision
title: "ADR-0009: Only on-device text-to-speech voices"
description: The theater speaks only with text-to-speech voices that run on the device; voices that synthesize on a server (Android network voices, streaming engines) are never chosen or listed, so story text never leaves the device through the voice.
tags: [adr, theater, voice, tts, privacy]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-08T20:00:00Z }
---

# ADR-0009: Only on-device text-to-speech voices
Status: accepted (approved by the owner with the plan [voice-quality](../../plans/m2-capture-extract-5-voice-quality.md), 2026-12-08).

## Context
The theater speaks every line with the platform's text-to-speech (`FlutterTtsVoice`, `flutter_tts`). Until now it set
only the language, so the platform picked its default voice, on iOS usually a "compact" one that sounds like an old
computer. The plan voice-quality picks the best installed voice per language and lets the family choose one.

Platforms also offer voices that synthesize on a server: Android engines list voices with `isNetworkConnectionRequired`
(e.g. Google's `…-network` voices, often the highest quality) or the `networkTts` feature, and engines may stream.
With such a voice the story text, which can contain the kids' names and their own lines, would leave the device. The
hard rule in `CLAUDE.md` allows only one path off the device: the cropped drawing to OpenRouter, after parent consent,
through `ai_access` (ADR-0005).

## Options
1. **Any voice, best quality wins:** the network voices often sound best, but story text goes to the engine vendor
   without consent and outside `ai_access`.
2. **Network voices behind a parent consent:** possible, but a second privacy gate outside `ai_access` for a quality
   gain that free on-device voices (iOS Premium/Enhanced, Android high-quality voice data) already give.
3. **Only on-device voices:** a voice that needs the network, or whose data isn't installed, is never chosen and
   never listed.

## Decision
Option 3. `theater/domain` treats a voice as usable only if it is local (`VoiceOption.isLocal`: installed and not
requiring the network); `chooseVoice` and the voice settings consider local voices only. The voice catalog
(`theater/data`) marks Android voices with `network_required`, the `networkTts` feature or the `notInstalled` feature
accordingly. Without a local voice for the language the adapter only sets the language, as before.

## Consequences
- The best voice the family can get is the best free voice installed on the device; the settings screen explains how
  to install one (apps can't install system voices).
- A preferred voice that later disappears or turns out to need the network falls back to "Automatic".
- An engine that streams without reporting it can't be detected by the app; the rule covers what the platform reports.
- An own neural voice (option B in `TASKS.md`, e.g. Piper via sherpa_onnx) would run on the device and keep this rule.
- Evaluated 2026-12-10: [neural-voice](../../evaluations/neural-voice.md) (own Piper voice: not yet; owner decision pending).
- Note 2026-12-18 (plan [personal-voice](../../plans/m4-story-spike-5-personal-voice.md)): the parent's Apple Personal
  Voice (iOS 17+) is a local system voice: iOS keeps it on the device and synthesizes it there, and the app uses it only
  after the system's permission, through the same `flutter_tts` path. The rule holds; the app ships and sends no voice.
- Note 2026-12-19 ([ADR-0021](0021-spoken-lines-clips-voice-packs.md)): the app's own Piper voices run on the device
  from data bundled in the build (no download at run time, no network); they count as local voices and are chosen
  automatically. The rule holds.

- Note 2026-12-19 (plan [audio-voices](../../plans/m4-story-writing-1-audio-voices.md)): the voices, their choice rule
  and the voice catalog moved from `theater` to `audio` ([ADR-0019](0019-sounds-and-voices-live-in-audio.md)); the
  rule holds unchanged there.
- Note 2026-12-20 ([ADR-0024](0024-speech-recognized-on-the-device.md), plan
  [speech-recognition](../../plans/m4-story-writing-6-speech-recognition.md)): listening has its twin rule. Speech is
  recognized on the device; the platform's recognition service, which may send the voice to Apple or Google, only when
  a parent switched it on (the owner's exception, 2026-12-19). Speaking is unchanged: no network voice, no setting.
