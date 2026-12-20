---
type: Module
title: audio
description: The family's sounds and voices - plays clips as they are and speaks lines with the app's own voices, the device's text-to-speech or the parent's Personal Voice, with the family's voice choices and the Voices settings (ADR-0019); parts playback and voices, later recordings and dictation.
tags: [module, generic, audio, voices, speech-synthesis]
status: draft
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-19T23:00:00Z }
---

# audio
**Responsibility:** the family's sounds and voices: plays a sound file as it is (a rendered line, later a recorded one)
and speaks a line with the app's own voices, the device's text-to-speech or the parent's Personal Voice, as the family
chose; keeps those choices and hosts the Voices settings
([ADR-0019](../architecture/adr/0019-sounds-and-voices-live-in-audio.md)). Knows no stories, scripts, theater or AI.
**Owns data:** the family's voice choices in `shared_preferences` (`theater.voice.<language code>`,
`theater.narratorVoice.<language code>`, `theater.tempo`: legacy names kept from when the voices were the theater's,
owner 2026-12-19); the own voices' packs (bundled assets `assets/voices/<pack>/`, fetched at build time; on Android
unpacked once into `<app support>/theater/voice-packs/<pack>-v<version>/`) and the rendered clips
(`<app cache>/theater/voice-clips/`, at most 50 MB); the paths keep their `theater/` folder so nothing is copied again
([ADR-0021](../architecture/adr/0021-spoken-lines-clips-voice-packs.md)). Later (plan record-in-place): the recordings
(`audio.sqlite`, `<app documents>/audio/`).
**Public interface:** `lib/features/audio/audio.dart`:
- `VoiceSource` (port: `prepare(lines)`, `speak(SpokenLine)`, `stop`) with `VoiceUnavailable`; `SpokenLine(text,
  language, speaker)` with `LineSpeaker` (`NarratorSpeaker`, `RoleLineSpeaker(role, shape)`), `VoiceShape(pitch,
  speed)` and `VoiceLimits`.
- `deviceVoiceProvider` (makes the voice of a show on this device: the own voice or the device's text-to-speech as the
  family chose, one per show) and `voicePacksProvider` (the app's own voices of this build: **the one place** that
  constructs `BundledVoicePacks`, review C3; a store or F-Droid flavour changes only this line) with the `VoicePacks`
  port type; `registerVoiceLicences(VoicePacks)` (the packs' credits and licence texts on the licence page, called once
  by `main` with `container.read(voicePacksProvider)`).
- `VoiceSettingsScreen()` ("Voices": tempo, voice per language, narrator voice, Personal Voice, "Listen"; for tests
  only `catalog`, `preferences`, `preview` and `personalVoice`; the packs come from `voicePacksProvider`).
- `AudioPlayback` (port: `play(Clip)`, `stop`) with `Clip` (`path`, `ClipFormat` `wav`/`m4a`, `duration`) and
  `PlaybackUnavailable`; `DevicePlayback` (the player of this device, one per show, `dispose` frees it).

**Depends on:** `resources` (allowed, not used yet; recordings will use its refs and tags). Packages in `data/`:
`flutter_tts`, `flutter_onnxruntime`, `audioplayers`, `shared_preferences`, `path_provider`, `crypto`; the iOS
runner's channel `kritzel/audio/personal_voice` (architecture §8).
**Used by:** `theater` (speaks a show's lines with `deviceVoiceProvider` and plays recorded clips with `DevicePlayback`;
`TheaterClips` returns audio `Clip`s), `stories` (only the `VoiceSource` type of its test parameters, until plan
theater-performance moves the play screens), `lib/main.dart` (licences) and `lib/app` (the settings hub's "Voices").
**Invariants:** `audio` imports no other module but `resources` (no script, story, theater or AI type); a line is
synthesized on the device only: a voice that needs the network or isn't installed is never chosen or listed
([ADR-0009](../architecture/adr/0009-on-device-voices-only.md)); a clip plays unchanged (never re-pitched or
re-timed); a line's shape stays within `VoiceLimits` (the same values as the script's voice bounds, a theater test
checks it); the voice packs are constructed in exactly one place (`voicePacksProvider`); nothing logs text, phonemes or
audio.
**Internal layout:** two parts so far ([Structure (level 2)](#structure-level-2)):
- `playback/`: `domain/audio_playback.dart` (`AudioPlayback`, `Clip`, `ClipFormat`, `PlaybackUnavailable`),
  `data/audio_player_playback.dart` (`AudioPlayerPlayback` over `audioplayers`), `presentation/device_playback.dart`
  (`DevicePlayback`); entry `playback/playback.dart`.
- `voices/`: `domain/` `spoken_line.dart` (`SpokenLine`, `LineSpeaker`, `VoiceShape`, `VoiceLimits`), `voice_source.dart`,
  `voice_packs.dart` (`VoicePack`, `VoicePackFiles`, `VoicePacks`), `voice_choice.dart` (`VoiceOption`, `VoiceQuality`,
  `Tempo`, `applyTempo`, `localVoicesFor`, `chooseVoice`, `chooseLineVoice`, `preferredVoiceFor`), `personal_voice.dart`
  (`PersonalVoicePort`, `PersonalVoiceAccess`, `NoPersonalVoice`); `data/` `RoutingVoice` (the voice of a show),
  `NeuralVoice` (the own voices, `NeuralVoice.device`), `neural/` (normalizers, G2P, Piper config and ids, PCM and WAV,
  `OnnxVoice` over `flutter_onnxruntime`), `BundledVoicePacks`, `ClipCache`, `FlutterTtsVoice`, `VoiceCatalog`,
  `PersonalVoiceChannel` (`devicePersonalVoice()`), `VoicePreferences`; `presentation/` `voice_providers.dart`
  (`voicePacksProvider`, `ownVoiceProvider`, `deviceVoiceProvider`), `VoiceSettingsScreen` with `PersonalVoiceCard`,
  `voice_licences.dart`; entry `voices/voices.dart`.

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
    voices["voices<br/>VoiceSource, SpokenLine, RoutingVoice, own Piper voices, packs, clip cache,<br/>system voices, Personal Voice, voice preferences, Voices settings"]
    recordings["recordings (plan record-in-place)"]
    dictation["dictation<br/>Dictation, dictationRoute, channels, setting, ensureDictation, DictationButton"]
  end
  voices -- "play clips" --> playback
  voices -- "the dictation setting in the Voices settings" --> dictation
  recordings -.-> playback
```
Dashed: parts that don't exist yet, with their allowed dependencies.

## Voices (part `voices`)
**Spoken lines** ([ADR-0021](../architecture/adr/0021-spoken-lines-clips-voice-packs.md)). A voice gets a
`SpokenLine`: text, language (BCP 47) and a speaker, `NarratorSpeaker` or `RoleLineSpeaker(role, shape)` with an opaque
role id and a `VoiceShape` (pitch and speed, 1.0 = the voice's normal, within `VoiceLimits` 0.5–2.0). `audio` knows no
script types: the theater maps its cast and role voices to these (theater, "Lines and voices") and gives the voice all
of a show's lines in order at the start (`prepare`). Every synthesized voice gets a line's shape: the system voices and the Personal
Voice through `setPitch`/`setSpeechRate`, the own voice by its length scale and resampling. iOS applies the pitch to
a Personal Voice, lightly (the owner's iPhone, 2026-12-19; it renders no buffer for Personal Voices, so there is no
other way). A clip (a rendered line, later a recording) plays unchanged.

**Routing.** `RoutingVoice` (`data/`) sends each line to the own voice (`NeuralVoice`) or to `FlutterTtsVoice`, as
`chooseLineVoice` decides over the app voices (`VoiceOption.app`, id `app:<pack id>`) and, only when the family picked a
system voice or "Narrator only", the device's voices. App voices are listed first in their language and chosen
automatically while their pack is present. After an own-voice failure the rest of the show speaks with the system
voice; the runner's timed captions remain the last fallback. `RoutingVoice.onRoute` reports which voice spoke (tests).

**The own voices.** `BundledVoicePacks` (`VoicePacks` port) knows two packs: German `de-thorsten-medium` ("Thorsten":
rhasspy Piper Thorsten medium with apptor-g2p-de) and English `en-hifi-tts-92-medium` ("Cori": Piper hi-fi TTS 92 with
CMUdict and the northlight G2P). Their files are fetched at build time by `scripts/fetch_assets.py` (pinned revisions and
SHA-256 in `assets/voices/voices.lock.json`; not in git; the same script fetches the cut-out model of `drawings`); a
build without them has no packs and speaks with the system voice. ONNX Runtime opens models by path: on iOS they are
used where they lie in the app bundle, on Android copied once per pack version, checked against the lock, older
versions deleted. The lock reading, the copy and the licence texts are the shared technical helper
`lib/core/pinned_assets.dart` (`PinnedAssets`), which `drawings`' cut-out model uses too (plan cut-out-fix,
[ADR-0025](../architecture/adr/0025-cut-assist-on-device-model.md)). `NeuralVoice` loads a pack on the first line
of its language (models stay loaded while the app runs: the app keeps one `NeuralVoice`, `ownVoiceProvider`) and renders lines one after another in
the order `prepare` got them: `normalizeGerman`/`normalizeEnglish` (numbers, times, ordinals, abbreviations),
`textPieces` (words and the pauses `, . ! ? ; :`), G2P per word (German: apptor's exception and English lists, compound
suffixes, the CTC model; English: CMUdict, northlight for unknown words, the US convention map), Piper ids, the VITS model
(`OnnxVoice` over `flutter_onnxruntime`), PCM resampled by the pitch (clamped 0.75–1.35) after rendering at the
compensated length scale (`pcm.dart`), a 16-bit WAV in the `ClipCache` (named by a hash of pack, version, phonemes,
length scale and pitch). No word is ever dropped: a word the model reads as nothing is spelled letter by letter.
`DevicePlayback` (part `playback`, over `AudioPlayerPlayback` and `audioplayers`) plays the clip and completes at its end (or at the latest 2 s after its length).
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
faster 1.2) multiplies the role's speed, kept within `VoiceLimits.minSpeed`..`maxSpeed` (`applyTempo`).

`VoiceCatalog` maps the plugin's string values: iOS quality `default` → normal, `enhanced`, `premium`; Android `very
high` → premium, `high` → enhanced, `normal`/`unknown` → normal, `low`/`very low` → compact; Android `network_required`
or the `networkTts` feature mark a network voice, the `notInstalled` feature a voice still to download.
`VoicePreferences` stores `theater.voice.<language code>` (absent = automatic), `theater.narratorVoice.<language code>`
(absent = the narrator speaks with the voice of every part) and `theater.tempo`; reads fall back to the defaults when
the store is unavailable. The keys keep their legacy `theater.` names from when the voices were the theater's (owner,
2026-12-19: the family's stored choices survive the move; no migration).

`VoiceSettingsScreen` (titled "Voices"; the settings hub's entry "Voices", next to the theater's "Stage", behind the
parent gate) shows the tempo choice, an always-shown one-line hint
that premium and enhanced system voices are free ("How?" expands the platform's install steps) and, per app language with the app's own first, the local voices: "Automatic: best voice" (with the
voice it picks now) and every voice with its quality label and locale. A choice is saved at once; "Listen" speaks a
sample sentence in that language with the saved choice (through `RoutingVoice`, so the app voice speaks when chosen).
The app voices come first in their language, labelled "App voice, offline" with their credit line; "Automatic" names
the voice it picks (the app voice while its pack is present). When the automatic pick is below "enhanced" or there is none,
the full hint card explains how to install better free voices (iOS: Spoken Content voices; Android: the engine's voice data).
The screen builds one `FlutterTts` for the list and the preview, because each `FlutterTts` takes over the plugin's
callbacks.

### Personal Voice (iOS 17+)
The parent's own Apple Personal Voice can speak the shows on their devices; it is never shipped or sent (it stays
on the device, where iOS keeps it) and speaks through the same local `flutter_tts` path as every voice (ADR-0009).
`PersonalVoicePort` (`audio/voices/domain`) answers the access (`unsupported`, `notDetermined`, `denied`, `authorized`),
asks for it and lists the Personal Voices; `PersonalVoiceChannel` (`audio/voices/data`) implements it over the method
channel `kritzel/audio/personal_voice` that `ios/Runner/AudioPersonalVoiceChannel.swift` registers (native code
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
  hub["lib/app settings hub: Voices"] --> screen["VoiceSettingsScreen"]
  screen --> prefs["VoicePreferences (shared_preferences)"]
  screen --> catalog["VoiceCatalog (flutter_tts getVoices)"]
  screen --> personal["PersonalVoicePort (domain)"]
  catalog --> personal
  personal --> channel["PersonalVoiceChannel: ios/Runner method channel kritzel/audio/personal_voice"]
  screen --> route["RoutingVoice (preview)"]
  theater["theater: TimelineRunner, prepare, speak(SpokenLine)"] -- "deviceVoiceProvider" --> route
  route --> choose["chooseLineVoice (domain)"]
  route --> neural["NeuralVoice (ownVoiceProvider): G2P, ONNX Runtime, ClipCache"]
  route --> tts["FlutterTtsVoice"]
  neural --> packs["VoicePacks: voicePacksProvider, the one wiring point (BundledVoicePacks)"]
  neural --> playback["DevicePlayback (part playback)"]
  tts --> prefs
  tts --> catalog
```

**The system voice's adapter.** `FlutterTtsVoice` sets language, voice, pitch and rate per line (rate = 0.5 × speed ×
tempo, the plugin's normal rate on both platforms; see "System voices" below) and completes a line itself on stop and on engine errors, because the plugin doesn't on every platform (a stop
during the line's setup ends it at once); an unavailable language, a failed line or an engine that doesn't answer
within 10 s throws `VoiceUnavailable`, and the next line tries the engine setup again. On iOS it
sets the playback audio category (audible with the silent switch on); the Android manifest declares the `TTS_SERVICE`
query (Android 11+).
