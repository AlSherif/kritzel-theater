---
type: Decision
title: "ADR-0024: Speech is recognized on the device; the platform service only by a parent's choice"
description: Accepted - the part dictation of audio turns speech into text through two own method channels, iOS SFSpeechRecognizer with requiresOnDeviceRecognition and Android's createOnDeviceSpeechRecognizer (API 31+); the device's recognition service, which may send the voice to Apple or Google, only when a parent switched the setting audio.dictation.allowDeviceService on (off by default, behind the parent gate from the microphone), and even then an on-device recognizer first. The owner's exception to the kids' privacy rule (2026-12-19), the twin of ADR-0009 for listening; no speech_to_text plugin, because it can't guarantee Android's on-device recognizer.
tags: [adr, audio, dictation, speech-to-text, privacy, native, accepted]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-20T12:00:00Z }
---

# ADR-0024: Speech is recognized on the device; the platform service only by a parent's choice
Status: **accepted** 2026-12-19 by the owner with the batch "Story writing" (plan
[speech-recognition](../../plans/m4-story-writing-6-speech-recognition.md); the exception "2. yes", FIRST_DRAFT.md
"Review of \"Story foundations\", the module structure and speech recognition"); built 2026-12-20. The twin of
[ADR-0009](0009-on-device-voices-only.md) (speaking) for listening; review C1 of the
[architecture review "Story foundations"](../../evaluations/architecture-review-story-foundations.md).

## Context
The prompt screen (plan prompt-screen) lets a child say the story idea instead of typing it. The platforms recognize
speech in two ways: on the device (iOS `SFSpeechRecognizer` with `requiresOnDeviceRecognition`; Android's on-device
recognizer, `SpeechRecognizer.createOnDeviceSpeechRecognizer`, API 31+), or with the vendor's service, which sends the
voice to Apple, Google or the phone's maker. A child's voice is personal data; the kids' privacy rule allowed only one
path off the device (the cropped drawing to OpenRouter through `ai_access`). The common Flutter plugin
`speech_to_text` (BSD-3) asks Android only to "prefer offline" (`EXTRA_PREFER_OFFLINE`) and silently falls back to the
default recognizer when no on-device one exists: no guarantee. Many devices (older Android, F-Droid devices without
Google's app) have no on-device recognizer at all; some have one only for some languages (the Android API 34 emulator:
English on the device, German only with the service).

## Options
1. **On the device only:** the guarantee holds everywhere; devices without an on-device recognizer can't dictate.
2. **The platform's service always:** works nearly everywhere, but the voice leaves the device without a parent knowing.
3. **On the device; the platform's service only when a parent switched it on.** Typing always works.

## Decision
Option 3 (the owner, 2026-12-19: "opt-in -> yes is behind the parental check").
- **The rule** (`dictationRoute`, pure Dart in `audio/dictation/domain`): an on-device recognizer for the language is
  used whenever it exists, whatever the setting; without one, the device's service is used only when the parent's
  setting is on; otherwise the microphone explains. Recognized text is text in the app: it becomes the prompt and goes
  out only through `ai_access`, like typed text.
- **The engine:** two own method channels `kritzel/audio/dictation` (native code home rule,
  [ADR-0021](0021-spoken-lines-clips-voice-packs.md)): `ios/Runner/AudioDictationChannel.swift`
  (`SFSpeechAudioBufferRecognitionRequest`, `requiresOnDeviceRecognition = true` on the on-device route) and
  `android/…/AudioDictationChannel.kt` (only `createOnDeviceSpeechRecognizer` on the on-device route;
  `createSpeechRecognizer` only when the app passes `onDeviceOnly: false`). "Prefer offline" doesn't count as on the
  device. No plugin: `speech_to_text` can't force the on-device recognizer (its source checked 2026-12-20).
- **The setting:** `audio.dictation.allowDeviceService` in `shared_preferences`, off by default, owned by `audio`.
  In the Voices settings (behind the settings hub's parent gate) a switch "Allow the device's speech recognition" with
  "May send the voice to Apple or Google"; from the microphone the explanation offers it and switching it on passes
  `confirmByParent` first. Switching it off needs no gate and takes effect at the next tap.
- **Permissions:** asked at the first tap (iOS `NSSpeechRecognitionUsageDescription` and
  `NSMicrophoneUsageDescription`, German and English; Android `RECORD_AUDIO` and the `RecognitionService` query).
- **Languages:** the app's language (`de-DE`, `en-US`); later the story's.

## Consequences
- The hard rule in `CLAUDE.md` names this exception; architecture §1 (quality goal 1) and §8 (privacy) describe it.
- The network guard (`test/architecture`) reads Dart only and can't see what an OS recognizer sends: the guarantee
  rests on the native code. `native_dictation_guard_test.dart` checks the sources, and the integration test checks on
  each device that the channel's `route` never names the service unless the app allowed it.
- Devices without any recognizer keep the microphone visible; it explains and typing works.
- iOS's buffer request doesn't end on silence; the button stops 4 s after the last new words (10 s without any).
- An own speech engine (no platform recognizer at all) stays a low-priority later line (owner, 2026-12-19); transcripts
  of recordings come with `audio`'s recordings.
