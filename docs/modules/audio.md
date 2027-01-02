---
type: Module
title: audio
description: The family's sounds and voices - plays clips as they are, speaks lines with the app's own voices, the device's text-to-speech or the parent's Personal Voice, with the family's voice choices and the Voices section (ADR-0019), turns speech into text on the device (ADR-0024), keeps the family's recordings (record a line in place, the Sounds tab) and speaks the screens' hints under one sound focus; parts playback, voices, dictation, recordings and hints.
tags: [module, generic, audio, voices, speech-synthesis, dictation, speech-to-text, recordings]
status: draft
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-20T12:00:00Z }
---

# audio
**Responsibility:** the family's sounds and voices: plays a sound file as it is (a rendered line, later a recorded one)
and speaks a line with the app's own voices, the device's text-to-speech or the parent's Personal Voice, as the family
chose; keeps those choices and provides the Voices section of the settings
([ADR-0019](../architecture/adr/0019-sounds-and-voices-live-in-audio.md)); turns speech into text on the device, the
device's recognition service only by a parent's choice
([ADR-0024](../architecture/adr/0024-speech-recognized-on-the-device.md)); records, keeps and plays the family's
recordings (plan [record-in-place](../plans/m4-story-writing-8-record-in-place.md)). Knows no stories, scripts, theater
or AI.
**Owns data:** the family's voice choices in `shared_preferences` (`theater.voice.<language code>`,
`theater.narratorVoice.<language code>`, `theater.tempo`: legacy names kept from when the voices were the theater's,
owner 2026-12-19); the own voices' packs (bundled assets `assets/voices/<pack>/`, fetched at build time; on Android
unpacked once into `<app support>/theater/voice-packs/<pack>-v<version>/`) and the rendered clips
(`<app cache>/theater/voice-clips/`, at most 50 MB); the paths keep their `theater/` folder so nothing is copied again
([ADR-0021](../architecture/adr/0021-spoken-lines-clips-voice-packs.md)); the parent's dictation setting
`audio.dictation.allowDeviceService` (`shared_preferences`, absent = off); the recordings (`audio.sqlite`, files
`<app documents>/audio/<id>.m4a`, unkept takes in `<app documents>/audio/takes/`).
**Public interface:** `lib/features/audio/audio.dart`:
- `VoiceSource` (port: `prepare(lines)`, `speak(SpokenLine)`, `stop`, `pause`, `resume`) with `VoiceUnavailable`; `SpokenLine(text,
  language, speaker)` with `LineSpeaker` (`NarratorSpeaker`, `RoleLineSpeaker(role, shape)`), `VoiceShape(pitch,
  speed)` and `VoiceLimits`.
- `deviceVoiceProvider` (makes the voice of a show on this device: the own voice or the device's text-to-speech as the
  family chose, one per show) and `voicePacksProvider` (the app's own voices of this build: **the one place** that
  constructs `BundledVoicePacks`, review C3; a store or F-Droid flavour changes only this line) with the `VoicePacks`
  port type; `registerVoiceLicences(VoicePacks)` (the packs' credits and licence texts on the licence page, called once
  by `main` with `container.read(voicePacksProvider)`).
- `VoiceSettingsSection()` ("Voices": tempo, voice per language, narrator voice, Personal Voice, "Listen"; a section
  without a Scaffold for the shell's "Sound and speech" page; for tests only `catalog`, `preferences`, `preview` and
  `personalVoice`; the packs come from `voicePacksProvider`), `DictationSettingCard()`, `HintSettingCard()`.
- `ScreenHint(id:, text:, lead:)` with `HintLine` (a screen's spoken hint, part `hints`); `SoundFocus`, `SoundClaim`,
  `SoundUse`, `soundFocusProvider` (who holds the speaker and the microphone; `SoundFocus.isFree` for a caller
  that never claims it).
- `QuietPlayback` (port: `playQuietly(asset, gain:)`, `stop`) with `DeviceQuietPlayback`: a short sound from the
  app's bundle, quietly, beside whatever else sounds (plan motion-and-sound, Decision 8). The app shell plays the
  look's sounds through it; `audio` knows nothing about what the sounds are for.
- `AudioPlayback` (port: `play(Clip)`, `stop`, `pause`, `resume`) with `Clip` (`path`, `ClipFormat` `wav`/`m4a`, `duration`, the trim
  points `start` and `end`, `playedLength`) and
  `PlaybackUnavailable`; `DevicePlayback` (the player of this device, one per show, `dispose` frees it).
- `Dictation` (port: `availability(language)` → `DictationAvailability` `onDevice | deviceService | none`;
  `listen(language, {onDeviceOnly = true})` → a stream of `DictationText` (partial, then final), errors
  `DictationFailure(DictationProblem)`; `stop`) with `NoDictation`; `dictationRoute(availability, allowDeviceService:)`
  → `DictationRoute`; `dictationProvider` (tests override it), `dictationLanguageFor(languageCode)`;
  `ensureDictation(context, language)` (for a microphone tap: the route, or explains and asks the parent gate) and
  `DictationButton` (the big microphone with live text, for the prompt screen).
- Recordings: `Recording` (`RecordingId`, name, tags, `RecordingKind` `line`/`sound`, duration, trim points,
  `playedLength`), `RecordingLimits`; `RecordingCatalog` (read port: `changes`, `recordings`, `recording`, `clipOf`;
  what the theater reads, through `recordingCatalogProvider`); `Recorder` (port) with `RecorderFailure(RecorderProblem)`
  and `recorderProvider`; `showRecordSheet(context, text:, speaker:, recording:)` → `RecordingKept(id, isNew)` |
  `RecordingRemoved` | null (the record sheet: record, listen, re-record, trim, delete), `recordingNameFor`;
  `SoundsTab` (the library's Sounds tab body); the sound's page `SoundPage` with `openSound`, its doors `ItemLinks` with `soundItemLinksProvider`, and `newSoundsSinceProvider` (plan item-pages-and-links); `RecordingTidier` (`deleteUnused(ids)`: what no stored story uses) with
  `recordingTidierProvider`; `recordingUsageProvider` (`ResourceUsage` for recordings, wired by the shell to `stories`'
  answer) and `recordingPlaybackProvider` (the sheet's and the tab's player; tests override it).

**Model entry (ADR-0040):** `lib/features/audio/audio_model.dart`, the ports a caller fills or uses to make sound,
without a widget, provider or adapter: `VoiceSource`, `VoiceUnavailable`, `SpokenLine` with its speakers and
`VoiceShape`, `VoiceLimits`, `VoicePacks` (through the part model entry `voices/voices_model.dart`), `AudioPlayback`,
`Clip`, `ClipFormat`, `PlaybackUnavailable`, `QuietPlayback`, `SoundFocus`, `SoundClaim`, `SoundUse` (through
`playback/playback_model.dart`), and a recorded line's `RecordingId` with the catalog port `RecordingCatalog` (through
`recordings/recordings_model.dart`, plan [module-model-entries](../plans/m5-single-module-model-entries.md), for the
theater's `RecordedClips`). Pure by its compile closure (22 files), checked by `scripts/check_boundaries.py`; the
theater's stage parts and the web stage import it; `audio.dart` keeps every name it exports. The parts' `domain/`
files use each other through these part model entries (`hints` and `recordings` import `playback_model.dart` and
`voices_model.dart`), so their whole compile closure is pure Dart.

**Depends on:** `resources` (refs, tags, `ResourceUsage` and `usesOfAll` for the recordings). Packages in `data/`:
`flutter_tts`, `flutter_onnxruntime`, `audioplayers`, `record`, `drift`, `shared_preferences`, `path_provider`, `crypto`; the iOS
runner's channel `kritzel/audio/personal_voice` and both runners' channel `kritzel/audio/dictation` (architecture §8).
**Used by:** `stories` (the prompt screen's `DictationButton`, plan prompt-screen), `theater` (its stage parts use the ports of
`audio_model.dart`; `lib/app/stage_wiring.dart` fills the stage's sound port with `deviceVoiceProvider`,
`soundFocusProvider` and `DevicePlayback`, ADR-0040; its `RecordedClips` answers `TheaterClips`
from `RecordingCatalog`), `editor` (the record sheet, the tidier), `lib/app/run_kritzel_theater.dart` (licences) and `lib/app` (the
settings hub's "Voices", the library's Sounds tab, the usage wiring).
**Invariants:** `audio` imports no other module but `resources` (no script, story, theater or AI type); a line is
synthesized on the device only: a voice that needs the network or isn't installed is never chosen or listed
([ADR-0009](../architecture/adr/0009-on-device-voices-only.md)); a clip plays unchanged (never re-pitched or
re-timed); a line's shape stays within `VoiceLimits` (the same values as the script's voice bounds, a theater test
checks it); the voice packs are constructed in exactly one place (`voicePacksProvider`); nothing logs text, phonemes or
audio; speech is recognized on the device, the device's recognition service only when the parent's setting is on
(`dictationRoute`; the channels never start it otherwise, ADR-0024); recordings never leave the device and are never
logged; a recording is at most 60 s; its file is never re-encoded (trim points are stored and honoured by playback).
**Internal layout:** four parts ([Structure (level 2)](#structure-level-2)):
- `playback/`: `domain/audio_playback.dart` (`AudioPlayback`, `Clip`, `ClipFormat`, `PlaybackUnavailable`),
  `domain/quiet_playback.dart` (`QuietPlayback`), `data/audio_player_playback.dart` (`AudioPlayerPlayback` over
  `audioplayers`), `data/audio_player_quiet_playback.dart` (`AudioPlayerQuietPlayback`),
  `presentation/device_playback.dart` (`DevicePlayback`, `DeviceQuietPlayback`); entry `playback/playback.dart`.
- `voices/`: `domain/` `spoken_line.dart` (`SpokenLine`, `LineSpeaker`, `VoiceShape`, `VoiceLimits`), `voice_source.dart`,
  `voice_packs.dart` (`VoicePack`, `VoicePackFiles`, `VoicePacks`), `voice_choice.dart` (`VoiceOption`, `VoiceQuality`,
  `Tempo`, `applyTempo`, `localVoicesFor`, `chooseVoice`, `chooseLineVoice`, `preferredVoiceFor`), `personal_voice.dart`
  (`PersonalVoicePort`, `PersonalVoiceAccess`, `NoPersonalVoice`); `data/` `RoutingVoice` (the voice of a show),
  `NeuralVoice` (the own voices, `NeuralVoice.device`), `neural/` (normalizers, G2P, Piper config and ids, PCM and WAV,
  `OnnxVoice` over `flutter_onnxruntime`), `BundledVoicePacks`, `ClipCache`, `FlutterTtsVoice`, `VoiceCatalog`,
  `PersonalVoiceChannel` (`devicePersonalVoice()`), `VoicePreferences`; `presentation/` `voice_providers.dart`
  (`voicePacksProvider`, `ownVoiceProvider`, `deviceVoiceProvider`), `VoiceSettingsSection` with `PersonalVoiceCard`,
  `voice_licences.dart`; entry `voices/voices.dart`.
- `dictation/`: `domain/dictation.dart` (`Dictation`, `DictationAvailability`, `DictationRoute`, `dictationRoute`,
  `DictationText`, `DictationProblem`, `DictationFailure`, `NoDictation`); `data/` `DictationChannel`
  (`deviceDictation()`), `DictationPreferences`; `presentation/` `dictation_providers.dart`, `ensureDictation`,
  `DictationButton`, `DictationSettingCard`; entry `dictation/dictation.dart`.
- `recordings/`: `domain/` `recording.dart`, `recording_catalog.dart` (`RecordingCatalog`, `RecordingLibrary`),
  `recorder.dart`, `recording_tidier.dart`; `data/` `audio_database.dart` (drift, `audio.sqlite`),
  `drift_recording_library.dart`, `record_recorder.dart` (`RecordRecorder` over the `record` package);
  `presentation/` `recording_providers.dart`, `record_sheet.dart`, `sounds_tab.dart`; entry `recordings/recordings.dart`.

## Structure (level 2)
Refines the `audio` block of the level-1 view ([architecture §5](../architecture/architecture.md#5-building-block-view)).
Each part is a folder `lib/features/audio/<part>/` with its own layers and an entry `<part>/<part>.dart`; `audio.dart`
exports from the parts' files directly. `python3 scripts/check_boundaries.py` enforces the parts (config `parts.audio`
in `architecture-rules.json`). No part hosts another's settings: the shell's "Sound and speech" page composes the
voices section, the dictation card and the hint card (plan screen-hints). `playback` is the bottom part and holds the
sound focus every part that speaks or listens claims.

```mermaid
%% arch:level-2 audio
flowchart LR
  subgraph audio_["audio (level-1 block; public entry audio.dart)"]
    playback["playback<br/>AudioPlayback, Clip, DevicePlayback, QuietPlayback, SoundFocus"]
    voices["voices<br/>VoiceSource, SpokenLine, RoutingVoice, own Piper voices, packs, clip cache,<br/>system voices, Personal Voice, voice preferences, Voices section"]
    recordings["recordings<br/>Recording, RecordingCatalog, Recorder, audio.sqlite, record sheet, Sounds tab"]
    dictation["dictation<br/>Dictation, dictationRoute, channels, setting, ensureDictation, DictationButton"]
    hints["hints<br/>ScreenHint, ScreenHints, HintMemory, hint setting"]
  end
  voices -- "play clips" --> playback
  recordings -- "listen, play; claims the sound focus" --> playback
  recordings -- "the record sheet's hint" --> hints
  dictation -- "claims the sound focus" --> playback
  hints -- "the narrator's voice" --> voices
  hints -- "the sound focus" --> playback
```

## Spoken hints (part `hints`)
Plan [screen-hints](../plans/m4-one-tap-story-3-screen-hints.md) (ADR-0019 amendment). Every screen the family uses has
a speaker button (`ScreenHint(id:, text:, lead:)`, 48 dp, key `hint-<id>`, tooltip "Hear the hint again") that speaks
one or two sentences (ARB `hint…` keys the screen passes) in the narrator's voice and the app's language (`de-DE`,
`en-US`):
- **By itself, once:** after the screen's first frame, while "Spoken hints" is on, only the lines whose ids weren't
  heard on this device, only while the route is the top one and no dictation, recording or show holds the sound focus;
  while another hint holds it, it waits for that one to end. A line counts as heard once it was spoken or stopped, not when the voice failed. A `lead` line (the
  library's overview before its tab's hint) has its own id.
- **Again:** the button plays the lead and the text whenever tapped, in place of any hint playing, but never while
  dictation, a recording or a show holds the focus (it would speak into the microphone or over the show).
- **Stops** when its route is covered (another screen, a dialog, a sheet), when the widget goes away and when anything
  else claims the focus. After a `VoiceUnavailable` no hint plays by itself and the button shows a muted speaker ("Hints can't be spoken on
  this device"); a tap tries again, and a hint spoken clears it (a cold engine may only have been late).
- **Voice:** a fresh `deviceVoiceProvider` voice per hint (`hintVoiceProvider`): the family's narrator voice and tempo
  (own voice or the device's), like a show's narrator.
- **Memory:** `HintMemory` (domain port), `PrefsHintMemory` (`audio.hints.on`, absent = on; `audio.hints.heard`, a string
  list of ids, unknown ids kept, ADR-0026); reads never fail (an unavailable store answers off and heard).
  `InMemoryHintMemory` for tests; `test/flutter_test_config.dart` sets `defaultHintMemory` to the all-heard one so no
  widget test speaks, and `integration_test/support/quiet_hints.dart` does the same in the device tests.
- **Setting:** `HintSettingCard` on the "Sound and speech" page: "Spoken hints" (on by default) and "Play all hints
  again".
- **Screens and ids:** `home`, `createStory`, `oneTap`, `scan.pick`, `scan.adjust` (also the one-tap crop step),
  `scan.done` (also "Find the figures"), `review`, `aiResults`, `findParts`, `library` (lead) with `library.stories`,
  `library.figures`, `library.stageSets`, `library.images`, `library.sounds`, `stageSetFromImage`, `stageSetEditor`,
  `maker`, `storyReview`, `storyEditor`, `tryOnStage`, `record`. None on the settings, the parent gate, the consent or
  a running show.

**Sound focus** (`playback/domain/sound_focus.dart`, `soundFocusProvider`): `SoundFocus.claim(SoundUse)` returns a
`SoundClaim`; the last claim wins, `changes` tells the previous holder at once, `release` gives it back only while the
claim holds it. Claimed by a hint while it speaks, by `DictationButton` from the tap until listening ends, by the record
sheet while it records or plays a take, and by the theater's `TheaterScreen` while it is open.

**Quiet playback** (`playback/domain/quiet_playback.dart`; plan
[motion-and-sound](../plans/m5-themes-design-4-motion-and-sound.md), Decision 8): `QuietPlayback.playQuietly` plays a
bundled sound at a given gain and never throws; it takes no audio focus and never claims the `SoundFocus`. Its user
(the shell's `look_sound_wiring.dart`) asks `SoundFocus.isFree` first and stops it when the focus is claimed, so a
quiet sound never plays over a hint, a recording, dictation or a show. `AudioPlayerQuietPlayback` (over
`audioplayers`, no native code of ours):
- Android: one low-latency player per sound, kept loaded, as an interface sound (`assistanceSonification`,
  `sonification`), which follows the device's ringer mode, with `AndroidAudioFocus.none`, so music and the app's
  voices play on. The players have no position updater: a low-latency player never reports its end, and the
  default updater would ask for a frame as long as the sound counts as playing, for ever. A sound asked for before
  a `stop` is not started after it.
- iOS: nothing is played yet. `audioplayers` has one audio session for the whole app, kept in the `playback` category
  so shows and hints are heard with the silent switch on; a sound played there would ignore the silent switch and
  stop the family's music, and switching the category for it would silence the voices. A player of its own for
  ambient sounds is a follow-up (`TASKS.md`, under the batch "Themes & design").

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
SHA-256 in `assets/voices/voices.lock.json`; not in git; about 90 MB, the voice models and the German phonemizer at half
precision since plan [app-size](../plans/m5-single-app-size.md)); a
build without them has no packs and speaks with the system voice. ONNX Runtime opens models by path: on iOS they are
used where they lie in the app bundle, on Android copied once per pack version, checked against the lock, older
versions deleted. The lock reading, the copy and the licence texts are the shared technical helper `PinnedPack`
(`lib/core/pinned_pack.dart`), which `drawings`' two models use too
([ADR-0045](../architecture/adr/0045-models-come-with-the-app.md)). `NeuralVoice` loads a pack on the first line
of its language (models stay loaded while the app runs: the app keeps one `NeuralVoice`, `ownVoiceProvider`) and renders lines one after another in
the order `prepare` got them: `normalizeGerman`/`normalizeEnglish` (numbers, times, ordinals, abbreviations),
`textPieces` (words and the pauses `, . ! ? ; :`), G2P per word (German: apptor's exception and English lists, compound
suffixes, the CTC model; English: CMUdict, northlight for unknown words, the US convention map), Piper ids, the VITS model
(`OnnxVoice` over `flutter_onnxruntime`), PCM resampled by the pitch (clamped 0.75–1.35) after rendering at the
compensated length scale (`pcm.dart`), a 16-bit WAV in the `ClipCache` (named by a hash of pack, version, phonemes,
length scale and pitch). No word is ever dropped: a word the model reads as nothing is spelled letter by letter.
`DevicePlayback` (part `playback`, over `AudioPlayerPlayback` and `audioplayers`) plays the clip and completes at its end (or at the latest 2 s after its length).
Every clip gets a native player of its own, freed at the clip's end: on iOS `audioplayers_darwin` 6.5.0 reports a clip's
end before it releases the player, and a next clip already loading on the same player could be wiped and never answer,
so the show would stand still. A player that is stuck while it starts (no start after 30 answers
to "where are you?", one per half second; a device that is only busy answers none) makes the clip unavailable, and the
system voice goes on.
Credits: each pack's `credits.txt` and licence texts go on Flutter's licence page (`registerVoiceLicences`, the
settings hub's "About and legal" → "Licences"), the voice list shows one credit line per app voice.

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
An engine that never reports a line's end is given up 30 s after the slowest voice could have ended it (`longestLine`;
a pause doesn't count), and the show goes on with captions.

`VoiceCatalog` maps the plugin's string values: iOS quality `default` → normal, `enhanced`, `premium`; Android `very
high` → premium, `high` → enhanced, `normal`/`unknown` → normal, `low`/`very low` → compact; Android `network_required`
or the `networkTts` feature mark a network voice, the `notInstalled` feature a voice still to download.
`VoicePreferences` stores `theater.voice.<language code>` (absent = automatic), `theater.narratorVoice.<language code>`
(absent = the narrator speaks with the voice of every part) and `theater.tempo`; reads fall back to the defaults when
the store is unavailable. The keys keep their legacy `theater.` names from when the voices were the theater's (owner,
2026-12-19: the family's stored choices survive the move; no migration).

`VoiceSettingsSection` (headed "Voices", first on the settings hub's "Sound and speech" page, next to the theater's
"Stage", behind the parent gate; since plan design-settings-theater in the parents' area's look: `PaperCard`s, drawn
icons, the look's buttons, notes at the top edge, as are `PersonalVoiceCard`, `DictationSettingCard` and
`HintSettingCard`; radio rows and switches stay Material in the look's theme) shows the tempo choice, an always-shown one-line hint
that premium and enhanced system voices are free ("How?" expands the platform's install steps) and, per app language with the app's own first, the local voices: "Automatic: best voice" (with the
voice it picks now) and every voice with its quality label and locale. A choice is saved at once; "Listen" speaks a
sample sentence in that language with the saved choice (through `RoutingVoice`, so the app voice speaks when chosen).
The app voices come first in their language, labelled "App voice, offline" with their credit line; "Automatic" names
the voice it picks (the app voice while its pack is present). When the automatic pick is below "enhanced" or there is none,
the full hint card explains how to install better free voices (iOS: Spoken Content voices; Android: the engine's voice data).
The screen builds one `FlutterTts` for the list and the preview, because each `FlutterTts` takes over the plugin's
callbacks.

### Pause (plan [player-pause](../plans/m5-single-player-pause.md))
`VoiceSource.pause` holds the current line, and a line asked for meanwhile, until `resume`; a pending `speak` doesn't
complete while held, and `stop` ends a held line as before. `AudioPlayback` has the same pair for clips.
- `AudioPlayerPlayback`: `AudioPlayer.pause`/`resume`, its end and grace timers held (`PausableTimer` from
  `lib/core/pausable_timer.dart`), and a pause doesn't count as starting; a clip asked for while held starts on resume.
- `NeuralVoice`: holds its player and the render limit (a pause never makes the own voice give up); rendering goes on.
- `FlutterTtsVoice` (flutter_tts 4.2.5): `pause` stops the engine (not the plugin's own pause) and ignores the answer
  to the stopped `speak` (Android: 0); an answer of 1 still ends the line (it ended as the pause came). It follows the
  engine's current word (`setProgressHandler`), and `resume` speaks the rest from that word, ending the line on that
  answer; iOS and Android 8+ report every word, older Android engines none, so there the line starts again. The
  plugin's pause is avoided: on Android a second pause before the resumed rest reported a word cut it by the old
  offset (words lost), on iOS it holds only at the next word, so a quick resume queued the whole line again.
- `RoutingVoice` passes both to the own voice and the system voice.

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

In `VoiceSettingsSection` the `PersonalVoiceCard` shows, below the voice hint: nothing when unsupported; "Use my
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
  hub["lib/app settings hub: Sound and speech"] --> screen["VoiceSettingsSection"]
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

## Dictation (part `dictation`)
**The look** (plan [design-stories-editor](../plans/m5-themes-design-12-design-stories-editor.md)): the dictation button is a `StickerPiece` with an `IconAction`
(72 points), its explanation a `PaperDialog`.

**The rule** ([ADR-0024](../architecture/adr/0024-speech-recognized-on-the-device.md), owner 2026-12-19). Speech is
recognized on the device. The device's recognition service, which may send the voice to Apple or Google, listens only
when a parent switched the setting "Allow the device's speech recognition" on; even then an on-device recognizer is
used when one exists for the language. `dictationRoute(availability, allowDeviceService:)` (pure, tested for every
combination): `onDevice` → listen on the device; `deviceService` → listen with the service when allowed, otherwise
`explain`; `none` → explain that this device can't listen. Recognized text is text in the app: it becomes the prompt
and leaves the device only through `ai_access`, like typed text. The language is the app's (`de-DE`, `en-US`).

**The channels.** `DictationChannel` (`data/`) speaks to `kritzel/audio/dictation` on both runners, one method channel
both ways: Dart calls `availability {language}`, `route {language, onDeviceOnly}` (what `start` would use; the
integration test's native check), `start {language, onDeviceOnly, session}` (errors `permissionDenied`,
`unavailable`, `failed`) and `stop`; the runner calls back `text {session, text, final}`, `error {session, code}` and
`done {session}`; events of an older session are ignored, and an error after some words ends with those words.
- iOS (`ios/Runner/AudioDictationChannel.swift`): `SFSpeechRecognizer(locale:)`; `onDevice` when
  `supportsOnDeviceRecognition`, `deviceService` when only `isAvailable`. `start` asks for speech recognition and the
  microphone (the system prompts, first time only), switches the audio session to record and back, and feeds the
  microphone into a `SFSpeechAudioBufferRecognitionRequest` with `requiresOnDeviceRecognition = true` on the on-device
  route (partial results, punctuation).
- Android (`android/…/AudioDictationChannel.kt`, registered by `MainActivity`, which forwards the permission result):
  `onDevice` when `SpeechRecognizer.isOnDeviceRecognitionAvailable` (API 31+) and, on API 33+, the language is among
  `checkRecognitionSupport`'s installed on-device languages; `deviceService` when `isRecognitionAvailable`. `start`
  asks for `RECORD_AUDIO`, then uses only `createOnDeviceSpeechRecognizer` on the on-device route and
  `createSpeechRecognizer` only when the app passed `onDeviceOnly: false`; "prefer offline" is never used. The
  manifest declares `RECORD_AUDIO` and the `RecognitionService` query.
- Neither logs text nor opens a connection itself (`native_dictation_guard_test.dart` reads both sources).

**The setting.** `DictationPreferences` (`data/`) stores `audio.dictation.allowDeviceService` (absent = off; reads
never fail). `DictationSettingCard` ("Speaking instead of typing") sits after the voices on the "Sound and speech" page, behind
the settings hub's parent gate: the switch with "May send the voice to Apple or Google" (no gate of its own) and per app
language what can listen on this device ("recognized on this device", "only with the device's speech service", "not
available").

**The microphone.** `ensureDictation(context, language)` reads the availability and the setting at every tap
(switching it off takes effect at the next tap): on the device, or allowed → the route; `explain` → a dialog
("Speak instead of typing?", the voice may go to Apple or Google, typing always works) with "Type instead" and "Ask a
grown-up", which opens `confirmByParent`; passing it saves the setting on and listens with the device's service;
`none` → "This device can't listen", typing works. `DictationButton` (72 dp, `dictationButton`) turns into a stop
button while listening, shows the words heard so far below it ("Listening…" before the first; `showLiveText`), hands
partial text to `onPartial` and the final text to `onText`, stops on a tap, 4 s after the last new words or 10 s
without any (iOS's buffer request never ends on silence), and shows a short message for a refused permission, a
language that can't listen now, no speech or another error. It never hides: where nothing can listen it explains.

```mermaid
stateDiagram-v2
  [*] --> Tap
  Tap --> OnDevice: on-device recognizer for the language
  Tap --> Allowed: none on device, setting on, device service exists
  Tap --> Explain: none on device, setting off, device service exists
  Tap --> NoMic: no recognizer at all
  Explain --> Gate: Ask a grown-up
  Gate --> Allowed: gate passed, setting saved on
  Gate --> [*]: cancelled
  Explain --> [*]: Type instead
  OnDevice --> Listening
  Allowed --> Listening: device service (may use the network)
  Listening --> [*]: text to the caller
  NoMic --> [*]: explains, type instead
```

Tests: the route table, the preferences, the channel adapter over a mock channel, the native source guard, the
button and the setting at phone and tablet sizes with a fake `Dictation`, and `integration_test/dictation_test.dart`
(the real channel's availability and route per language in the job summary; the explain → gate → setting flow and the
switch on the "Sound and speech" page with a fake). Real speech is checked on the owner's devices (iPhone in flight mode,
an Android phone).

## Recordings (part `recordings`)
**The look** (plan [design-stories-editor](../plans/m5-themes-design-12-design-stories-editor.md)): the record sheet opens with `showPaperSheet`; record, stop and
play are sticker pieces with an `IconAction` of 88 points, the microphone's level is drawn (`RecordLevel`), its
notes are the look's.

Plan [record-in-place](../plans/m4-story-writing-8-record-in-place.md); ADR-0019's amendment.

**Data.** `audio.sqlite` (`AudioDatabase`, drift, schema 1, dump in `drift_schemas/audio/`): `recordings` (id, name,
description, transcript (null for now), kind `line`/`sound`, duration, format, `trim_start_ms`, `trim_end_ms`, origin,
created) and `recording_tags` (foreign key with cascade). One file per recording, `<app documents>/audio/<id>.m4a`
(AAC-LC, mono, 44.1 kHz, 64 kbit/s). `DriftRecordingLibrary` moves a kept take from `takes/` into place, deletes the row
and the file together, and clears `takes/` when it first opens (takes left by a crash).

**The sound's page** (plan [item-pages-and-links](../plans/m5-themes-design-7-item-pages-and-links.md),
[ADR-0033](../architecture/adr/0033-item-pages-link-through-the-shell.md)). A tap on a sound's card opens `SoundPage`
(`recordings/presentation/sound_page.dart`, opened only by `openSound`), built on `themes`' `ItemPage`: its name,
length and tags; "Used in", the stories a line of which it speaks, each a link that opens the story's page through
`audio`'s own door (`ItemLinks` in `recordings/presentation/item_links.dart`, `soundItemLinksProvider`, filled by
the app shell; `audio` knows no stories); "Listen" first, rename and tags, delete behind the parent gate under
"more". A sound made in this app run carries a "New" mark until opened (`recordings/presentation/new_marks.dart`,
`audio`'s own: `newSoundsSinceProvider`, `openedSoundsProvider`; nothing stored).

**Recording.** `RecordRecorder` (over the `record` package, BSD-3-Clause) is the only code that touches the microphone;
on iOS the session plays through the speaker and allows Bluetooth. A refused permission or a missing microphone is a
`RecorderFailure`; the sheet explains it. The take stops at 60 s, when the app leaves the foreground, and when the
system ends it (a call; `Recorder.interrupted`), with the length recorded until then.

**The record sheet** (`showRecordSheet`, full sheet, `recordSheet`): the line's text large and its speaker; a big
record button with a timer and a level meter; then listen, trim with two handles (`RangeSlider`, at least 0.3 s
kept), record again, delete (only for a recording that exists) and "Use this". Closing without "Use this" discards the
take. A recording that can't be found says so and offers to record again. Results: `RecordingKept(id, isNew)` (a new
recording named after the line, `recordingNameFor`; a changed trim of the line's recording keeps a copy with the new
trim, `RecordingLibrary.duplicate`, so the editor can undo or discard it and other stories keep the old one; or the
line's recording unchanged), `RecordingRemoved` (the line loses its recording; the recording stays in the Sounds tab)
or null. "Delete" after "Record again" throws the new take away and shows the line's recording again.

**The Sounds tab** (`SoundsTab`, the library's fifth tab): the recordings newest first with play/stop, name, tags and
"Used in …" (from `ResourceUsage`); rename, tags (the family's tag rules from `resources`), and delete behind the
parent gate naming the stories that use it ("The voice speaks that line again."). An empty tab says how to make one.
The tab and the sound's page are built from the look's components (plan design-home-library): rows on `PaperCard`,
their actions as `IconAction`s, the dialogs as `PaperDialog`s.
The tab starts with the find bar (plan [library-filter-sort](../plans/m5-themes-design-6-library-filter-sort.md),
[ADR-0032](../architecture/adr/0032-one-query-shape-for-the-library.md); `soundsFindProvider`, `soundFields` in
`recordings/domain/sound_fields.dart` over `SoundListing`: targets name, the words spoken, tags; filters used, length,
tags, story; sort newest, name, length; groups by story and tag), with the quick mark "Not used yet" and pick mode
(tags for all picked, delete behind one parent gate naming the stories once; several are not deleted while the users
are unknown). `audio` may not use `drawings`, so the tab has its own small adapter to the look's `FindBar`
(`soundFindValues`).

**Tidying.** An editor session remembers the recordings it made; when it closes, `RecordingTidier` deletes those that
no stored story uses (an unsaved change keeps nothing), after a save still in flight. Unwired,
`recordingUsageProvider` can't answer, so the tidier keeps everything and the Sounds tab names no users. A recording kept in the Sounds tab but used nowhere stays.

Tests: the domain (names, tags, trim), the drift library over a temp folder (add, update, delete, takes, clips),
the record sheet and the Sounds tab at phone and tablet sizes with a fake recorder and player, the tidier, and
`integration_test/record_in_place_test.dart` (the acceptance walk with a stand-in recorder;
`--dart-define=KRITZEL_REAL_RECORDER=true` records with the simulator's microphone).

