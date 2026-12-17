---
type: Evaluation
title: "Own neural voice on device (voice quality, stage 2)"
description: Piper voices through sherpa-onnx measured on the Mac host, the iOS simulator and the Android emulator, with sound samples, sizes, a licence check of runtime, phonemizer and voices, the stage sync and F-Droid consequences; the recommendation is not to ship an own voice yet and to play lines as audio clips from M4 on, with the owner's decision pending.
tags: [evaluation, theater, voice, tts, piper, sherpa-onnx, licence, privacy, f-droid]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-10T01:30:00Z }
---

# Own neural voice on device (voice quality, stage 2)
Status: done 2026-12-10. Owner's decision (2026-12-10): lines as audio clips (ADR-0010 accepted); no GPL exception
for espeak-ng; no voices derived from lessac. Thorsten sounded better than the premium voices, so the follow-up
evaluation "Clean German neural voice" (TASKS.md) looks for a clean path (permissive phonemizer, Thorsten trained
from scratch on its CC0 data, other engines). Follow-up done 2026-12-17: [Clean German neural voice](clean-german-voice.md) (a CC0
Thorsten voice without lessac exists now; the German phonemizer is the open point).

TASKS.md, Evaluations: "Own neural voice on device (voice quality, stage 2)". Asked for by the owner on 2026-12-09;
needed before M3 planning and before the M4 ADR on recorded lines, because both decide how the theater plays audio.
Background: [FIRST_DRAFT.md](../../FIRST_DRAFT.md) "Voice quality (owner feedback, 2026-12-08)" and "Recorded lines
and audio snippets"; [ADR-0009](../architecture/adr/0009-on-device-voices-only.md) (on-device voices only),
[ADR-0007](../architecture/adr/0007-theater-stage.md) (runner/port split),
[ADR-0005](../architecture/adr/0005-ai-behind-adapters.md) (only `ai_access` sends data off the device);
stage 1: plan [voice-quality](../plans/m2-capture-extract-5-voice-quality.md).

## Result in short
- **The runtime is fine:** `sherpa_onnx` 2.0.4 (Apache-2.0) with ONNX Runtime (MIT) is on the allowlist, fast
  everywhere we could measure (real-time factor 0.05–0.10, first line of a story in 0.15–0.30 s once the voice is
  loaded) and adds about 11 MB (Android, per ABI, download size) to 28 MB (iOS, installed) of native code.
- **Two things block shipping it today:**
  1. **Phonemizer.** Since 2.0 sherpa-onnx no longer contains espeak-ng (GPL-3.0); a Piper voice needs a word →
     phoneme lexicon or pre-made phonemes. There is an English lexicon (built with espeak-ng, provenance unclear) and
     **no German one**, and the lexicon frontend **silently drops unknown words** (measured: the name "Spikey"
     vanished). Kids' invented names would be skipped. Doing it right needs a permissive grapheme-to-phoneme step for
     German and English, or espeak-ng, which is GPL and against the hard rules.
  2. **Voice licences.** The best-known voices, including German "Thorsten" (dataset CC0), are *fine-tuned from the
     US English "lessac" voice*, whose dataset is licensed for research only and explicitly excludes voice synthesis
     products. Clean German voices exist only in low quality (trained from scratch on M-AILABS) or as a multi-speaker
     model (MLS, CC BY 4.0) not yet packaged for sherpa-onnx.
- **Recommendation:** don't ship an own neural voice now; keep the system voices of stage 1 (the owner found the
  iPhone premium voices good, 2026-12-09). Make the theater play lines as **audio clips with a known duration** from
  M4 on (recorded lines need that anyway; draft [ADR-0010](../architecture/adr/0010-lines-as-audio-clips.md)), so an
  own voice can plug in later as one more clip source. Revisit when a permissive German phonemizer and a clean German
  voice are available (proposed follow-up tasks below).

## Method
- **Spike:** local branch `spike/piper` (never pushed): `spike/piper/bench.py` (Python, `sherpa-onnx` 2.0.4 wheel)
  and `spike/piper/tts_bench.c` (sherpa-onnx C API, the same native libraries the Flutter packages ship), compiled
  for the iOS simulator against `SherpaOnnxC.xcframework` from `sherpa_onnx_ios` 2.0.4 and for Android arm64 with
  NDK 28 against the `.so` files from `sherpa_onnx_android_arm64` 2.0.4. Voice archives from the sherpa-onnx
  `tts-models` release (Piper voices with metadata).
- **Lines:** five lines like a real story: opening, a figure introducing itself with a name and a question, fear,
  comfort with an invented name, ending; in German and English (texts in `spike/piper/bench.py`).
- **Phonemes:** English through the sherpa-onnx English lexicon frontend (`lexicon-en-us.txt` + `english_tn.fst`);
  German, for which no lexicon exists, through `piper_phonemize` (espeak-ng) on the host only, to get listening
  samples and timings. The phonemizer's own time is not in the numbers (a lexicon lookup is negligible; a neural G2P
  would add some).
- **Timing:** load = creating the engine with the voice; first line = synthesis of the first line right after
  loading (whole line, not streamed); RTF = total synthesis time / total audio length over the five lines.
- **Hosts:** Mac with Apple M2 Pro; iOS simulator iOS 27.2 ("iPhone Duo") on that Mac; Android emulator Pixel 7
  image, API 34, arm64-v8a, 4 cores, on that Mac.
- **System voices for comparison:** macOS `say` with the voices installed on the host. No Premium/Enhanced voice is
  installed on the host (installing one needs the System Settings UI), so the iPhone premium voices are compared by
  the owner on the phone with the sample show.

## Measurements

| Host | Voice | Model | Threads | Load (s) | First line (s) | RTF |
|---|---|---|---|---|---|---|
| Mac M2 Pro | de_DE-thorsten-medium | fp32, 63 MB | 2 | 0.47 | 0.18 | 0.052 |
| Mac M2 Pro | de_DE-thorsten-medium | fp32 | 1 | 0.34 | 0.28 | 0.087 |
| Mac M2 Pro | de_DE-thorsten-medium | int8, 19 MB | 2 | 0.69 | 0.44 | 0.144 |
| Mac M2 Pro | de_DE-thorsten-high | fp32, 114 MB | 2 | 0.49 | 1.13 | 0.360 |
| Mac M2 Pro | de_DE-thorsten-high | fp32 | 1 | 0.38 | 2.06 | 0.679 |
| Mac M2 Pro | de_DE-thorsten_emotional-medium | fp32, 77 MB | 2 | 0.40 | 0.15 | 0.053 |
| Mac M2 Pro | de_DE-ramona-low | fp32, 63 MB | 2 | 0.37 | 0.13 | 0.039 |
| Mac M2 Pro | de_DE-eva_k-x_low | fp32, 21 MB | 2 | 0.37 | 0.13 | 0.033 |
| Mac M2 Pro | en_US-lessac-medium | fp32, 63 MB | 2 | 0.73 | 0.16 | 0.056 |
| Mac M2 Pro | en_US-lessac-medium | int8, 19 MB | 2 | 1.02 | 0.40 | 0.151 |
| Mac M2 Pro | en_US-ljspeech-medium | fp32, 64 MB | 2 | 1.03 | 0.14 | 0.050 |
| Mac M2 Pro | en_US-ljspeech-medium | fp32 | 1 | 0.88 | 0.26 | 0.085 |
| Mac M2 Pro | en_GB-cori / en_US-kristin / norman / joe (medium) | fp32, 63 MB | 2 | 0.7–1.0 | 0.14–0.15 | 0.051–0.058 |
| iOS simulator | en_US-ljspeech-medium | fp32 | 2 | 1.10 | 0.16 | 0.052 |
| iOS simulator | en_US-ljspeech-medium | fp32 | 1 | 0.97 | 0.27 | 0.104 |
| iOS simulator | en_US-lessac-medium | int8 | 2 | 1.35 | 0.43 | 0.166 |
| Android emulator | en_US-ljspeech-medium | fp32 | 2 | 1.46 | 0.21 | 0.059 |
| Android emulator | en_US-ljspeech-medium | fp32 | 1 | 1.14 | 0.30 | 0.097 |
| Android emulator | en_US-lessac-medium | int8 | 2 | 1.16 | 0.42 | 0.146 |

English load times include reading the 6.3 MB lexicon (about 0.3–0.5 s). Readings:
- "Medium" voices are the sweet spot: an order of magnitude faster than real time even on one thread. "High" is
  six to seven times slower and not worth it on phones.
- **int8 is smaller but slower** on ARM (RTF ×2.5–3) and sounds slightly rougher; fp16 is the size middle ground
  (35 MB archive, not measured).
- The simulator and the emulator run on the Mac's CPU (arm64, no translation), so their numbers are the host's
  numbers plus a little overhead, **not** a phone's. They prove that the packaged native libraries load and run on
  both platforms.
- **Needs a real older device (owner):** first-line time and RTF on an older Android phone (e.g. a 2018/2019
  mid-range phone with Cortex-A53/A73 cores) and an older iPhone (e.g. iPhone 8 or XR), peak memory while
  synthesizing (not measured here), engine load time from flash, and whether synthesizing the next line during
  playback causes stutters in the Flame stage. An estimate, not measured: older mid-range cores are several times slower
  per thread than the M2, so expect an RTF of very roughly 0.3–0.8 for medium voices there; still faster than real
  time, but the first line may take about a second, so the first line of a scene should be synthesized ahead.

## Sound samples (local, not committed)
In `build/voice-samples/` of the evaluation worktree
(`/Users/patric.sherif/private/development/kritzel-theater-piper/build/voice-samples/`), five lines each, 22.05 kHz
(low voices 16 kHz):
- German Piper: `piper-de_DE-thorsten-medium.wav`, `piper-de_DE-thorsten-medium-int8.wav`,
  `piper-de_DE-thorsten-high.wav`, `piper-de_DE-thorsten_emotional-medium.wav` (speaker 0 of 8 emotions),
  `piper-de_DE-ramona-low.wav`, `piper-de_DE-eva_k-x_low.wav`.
- English Piper: `piper-en_US-lessac-medium.wav`, `piper-en_US-lessac-medium-int8.wav`,
  `piper-en_US-ljspeech-medium.wav`, `piper-en_GB-cori-medium.wav`, `piper-en_US-kristin-medium.wav`,
  `piper-en_US-norman-medium.wav`, `piper-en_US-joe-medium.wav`. Listen for the missing name in line 4 ("Don't worry,
  … the hedgehog"): the lexicon frontend dropped "Spikey".
- System voices on the host (no Premium installed): `system-macos-de-anna.wav`, `system-macos-de-flo.wav`,
  `system-macos-en-samantha.wav`, `system-macos-en_GB-daniel.wav`.
- Timings as JSON: `results-host-2t.json` (and `../piper-spike/out-1t/results-host-1t.json`).

Listening notes (by the evaluator, the owner's ear decides): Thorsten medium is clearly better than the compact and
default system voices and natural for a narrator, but flat in emotion; questions and exclamations rise less than with
iOS premium voices. The low voices (Ramona, Eva K) sound muffled at 16 kHz and are no gain over premium system voices.
The public-domain English voices (LJSpeech, Cori, Kristin, Norman) are clear audiobook readers, comparable to Lessac.

## Licences

| Part | Licence | Fits the rules? |
|---|---|---|
| `sherpa_onnx` 2.0.4 Dart package and platform packages (`sherpa_onnx_ios`, `_android_arm64`, `_android_x86_64`, `_android_armeabi`) | Apache-2.0 | Yes (allowlist). |
| sherpa-onnx native code (C/C++ API) and its bundled third-party code (kaldi-native-fbank, kaldi-decoder, OpenFst, simple-sentencepiece, cppjieba, …) | Apache-2.0 / MIT / BSD | Yes. A licence scan of the native build is needed when building from source (as for OpenCV). |
| ONNX Runtime (`libonnxruntime`) and its notices (protobuf, abseil, …) | MIT (deps BSD/Apache/MIT) | Yes. |
| espeak-ng / `piper_phonemize` | GPL-3.0-or-later | **No.** Not in sherpa-onnx since 2.0 (it was linked in up to 1.x). Using it for German phonemes would need the owner's exception (blocks App Store builds and dual licensing). |
| `lexicon-en-us.txt` (sherpa-onnx release, 168k words) | No licence stated (sherpa-onnx is Apache-2.0); built by running espeak-ng over CMUdict (BSD-2) and espeak-ng's `en_list` | **Unclear.** Program output is usually not covered by the program's licence, but the entries from `en_list` are transcriptions of GPL data. Safer: build our own lexicon from permissive sources. |
| `english_tn.fst` (number and symbol normalization) | Apache-2.0 (LICENSE in the archive) | Yes. |
| **Voices** (content licences, see below) | | |
| de_DE-thorsten medium/high, thorsten_emotional | Dataset CC0, but **fine-tuned from en_US-lessac** | Risky: the weights start from a model trained on research-only data. |
| en_US-lessac | Blizzard 2013 Lessac data: research only, "excludes … voice synthesis products" | **No** for a published app. |
| en_GB-alba, en_US-libritts_r | Dataset CC BY 4.0, but fine-tuned from lessac | Risky, as Thorsten. |
| en_US-hfc_female, en_US-ryan, de_DE-pavoque | CC BY-NC-SA 4.0 (non-commercial) | **No.** |
| de_DE-kerstin, de_DE-karlsson | Data CC0 / M-AILABS, but fine-tuned from Ryan (CC BY-NC-SA) | Risky. |
| en_US-ljspeech, en_GB-cori, en_US-kristin, en_US-norman (Bryce Beattie) | Public domain (LJ Speech, LibriVox), trained from scratch | Yes. Attribution not required; credit them anyway. |
| en_US-joe | CC0, fine-tuned from a CC0 base (rdh) | Yes. |
| de_DE-ramona-low, de_DE-eva_k-x_low | M-AILABS (LibriVox-based, BSD-style licence per the dataset page; recheck the text), trained from scratch | Probably yes, with attribution; low quality. |
| de_DE-mls-medium | CC BY 4.0 (Multilingual LibriSpeech), trained from scratch, many speakers | Yes, with attribution ("Contains voice model trained on MLS, CC BY 4.0"). Not in the sherpa-onnx set: needs metadata added (sherpa-onnx script). Not listened to. |

**How content licences fit:** a voice model is data the app ships or downloads, not linked code, so the dependency
allowlist (code licences) doesn't decide it; what matters is that the licence allows commercial use and
redistribution in app stores. CC0 and public domain: no conditions. CC BY 4.0: allowed, attribution in the app's
about/licences screen. Non-commercial (NC) or research-only data: out, also for the free F-Droid build, because the
same voice would ship in App Store builds and in a later paid tier (monetisation evaluation). A model fine-tuned from
a research-only model is a grey zone; for an app for children by a small project the safe reading is "out".

## Size

| Item | Android | iOS |
|---|---|---|
| Runtime (ONNX Runtime + sherpa-onnx C API + C++ API) | arm64: 30.6 MB in the APK uncompressed, about 11 MB compressed download; x86_64 34.6 MB, armeabi-v7a smaller; a universal APK carries all ABIs (≈ +40 MB download), an App Bundle only the device's ABI | arm64 dynamic framework 28.4 MB installed (App Store download smaller after compression); simulator slice 60 MB only in development |
| One medium voice fp32 | 63 MB (compresses only to 58 MB) | same |
| One medium voice int8 | 19 MB (13 MB compressed), slower, rougher | same |
| One medium voice fp16 | ≈ 35 MB (archive size; not measured) | same |
| English lexicon + normalizer | 6.3 MB + 5.6 MB (1.3 MB + ≈ 1 MB compressed) | same |
| espeak-ng data (only with the GPL phonemizer) | 18 MB | same |

The runtime package contains all of sherpa-onnx (speech recognition, diarization, …); a TTS-only build from source
would be smaller. **Bundled**, one German and one English medium voice add about 140 MB installed (≈ 130 MB
download) plus the runtime; with fp16 about 85 MB. **Downloaded on demand**, the app grows only by the runtime and a
voice is fetched once.

**A download is network access outside `ai_access`.** It sends no story text or drawing, but it breaks today's
non-negotiable "only `ai_access` sends data off the device" (the network guard test in `test/architecture` enforces
it), and the request itself reveals an IP address and that the app is used. If the owner wants downloads:
- source: our own GitHub release assets (or a fixed URL we control), the URL and **SHA-256 of each voice pinned in the
  app**, checked before the file is used; no redirects to third-party hosts;
- only in the foreground, started by a parent behind the parent gate, with the size shown, never automatic or in the
  background, no headers beyond the minimum;
- one small downloader in the owning module (`theater/data`) with an explicit allowance in the network guard and a
  hard-rule line in `CLAUDE.md`; this is an owner decision (it changes a hard rule).

## Sync with the stage
Today `VoiceSource.speak` completes when `flutter_tts` reports the line spoken; the runner shows the caption, awaits
`speak`, and falls back to an estimated length on the stage clock if the voice fails (`timeline_runner.dart`).

With a synthesized voice the line becomes **an audio clip with a known duration** before it plays:
1. synthesize the line (PCM, sample count / sample rate = exact duration), ideally ahead: the next line while the
   current one plays (RTF ≤ 0.1 makes this cheap on current phones);
2. play it with an audio player (e.g. `just_audio` or `audioplayers`; licences to check in the plan) and complete
   when the player reports the end, with the known duration as the timeout and as the fallback;
3. the stage can use the duration up front: caption timing, mouth or bounce animation while speaking, and a later
   "line ends at t" scheduling instead of waiting for platform callbacks, which differ between iOS and Android
   (see the workarounds in `FlutterTtsVoice`).

**Consequence for the M4 recorded-lines ADR:** recorded lines (`.m4a`, AAC, mono, FIRST_DRAFT 2026-12-08) and
synthesized lines are the same thing for the stage: a clip with bytes or a file and a duration. Proposal (draft
[ADR-0010](../architecture/adr/0010-lines-as-audio-clips.md)): a clip port in `theater/domain` next to
`TheaterImages`, e.g. `TheaterClips.lineClip(LineRef) → Future<Clip?>` (null = no clip, speak with TTS), provided by
`stories` (which will own the recordings, per the audio-items ADR) and an `AudioPlayback` port with one player
adapter. The runner then plays a clip if there is one and otherwise calls `VoiceSource` as today. An own neural voice
would be a `VoiceSource` that renders a clip and plays it through the same player, so it needs no further change.

## F-Droid
The Flutter packages ship **prebuilt** `.so` files (Android) and a prebuilt xcframework (iOS). F-Droid builds from
source and doesn't accept prebuilt binaries, so the F-Droid build would need either
- **building sherpa-onnx and ONNX Runtime from source** in the build (both CMake projects; ONNX Runtime is a heavy
  build, tens of minutes per ABI, cached in CI like OpenCV in [ADR-0008](../architecture/adr/0008-opencv-from-source.md)),
  replacing the packages' `jniLibs` with our own build (a custom plugin or a fork of the platform package), or
- a **flavor without the neural voice** for F-Droid (system voices only), which the hard rules already allow for
  optional features.
Voice models are data and fine for F-Droid if their licences are free (CC0/CC BY/public domain); an NC or
research-only voice would be flagged as a non-free asset.

## Integration shape (if pursued later)
- **Where:** `theater/data` as `PiperVoice implements VoiceSource` (same port as `FlutterTtsVoice`), with voice
  models in the theater's file folder (ADR-0004) and the phonemizer behind a small interface in `theater/data`. No new
  module; the dependency `theater → sherpa_onnx` (+ an audio player) is a new package dependency only.
- **Coexistence with system voices:** the voice catalog lists the app's own voices as `VoiceOption`s with a new
  quality level above premium (or a source marker), so `chooseVoice` prefers them when installed; a family can still
  pick a system voice. If the engine fails (missing file, out of memory) the adapter throws `VoiceUnavailable` and a
  composite voice source falls back to `FlutterTtsVoice` for the rest of the show. Per-character voices (M5) map roles
  to speakers of a multi-speaker model (MLS, thorsten_emotional) or to several voices.
- **Effort in tasks** (after the blockers are solved): (1) permissive G2P for German and English with unknown-word
  handling, tested on kids' names; (2) clean German voice chosen or trained and packaged; (3) `PiperVoice` adapter with
  ahead-of-time synthesis and the player; (4) catalog and picker entries, fallback composite; (5) voice download or
  bundling with integrity check and parent gate (or bundling only); (6) the clip and playback ports (shared with M4);
  (7) Android/iOS integration tests on phone and tablet; (8) F-Droid source build or flavor; (9) licence screen
  credits for voices; (10) performance check on an older real device.

## Options for the owner
- **A. No own voice now; clips from M4 on (recommended).** System voices stay; M4 introduces the clip port, which a
  neural voice can use later. Cost: none now. Risk: voices still differ per device.
- **B. English-only own voice now** with public-domain voices (LJSpeech, Cori, Kristin, Norman, Joe), our own lexicon
  plus a permissive G2P for unknown words; German stays on system voices. Uneven experience across the two UI
  languages, and the German market is the main one.
- **C. Thorsten + espeak-ng now.** Best German sound today, but needs a GPL exception (espeak-ng) and accepts the
  lessac licence risk. Not recommended: it breaks two hard rules.
- **D. Own clean German voice:** train a Piper voice from scratch on the CC0 Thorsten dataset (GPU time costs money:
  owner) and use a permissive G2P. Highest quality and cleanest, largest effort; a fit for a later milestone.

## Proposed follow-ups (only if the owner wants them)
- Evaluation: permissive grapheme-to-phoneme for German and English on device (own lexicon from permissive
  sources plus a small neural G2P for unknown words; licences of code, weights and training data; kids' names test).
- Spike: `de_DE-mls-medium` (CC BY 4.0, multi-speaker) packaged for sherpa-onnx, listened to against Thorsten and the
  iPhone premium voice; would also give per-character voices.
- Ask the Thorsten-Voice project whether a Piper model trained from scratch (no lessac base) exists or is planned.

## Owner decisions needed
1. Option A (no own voice now, clips from M4 on)? yes / no (B, C or D).
2. Draft ADR-0010 (lines as audio clips with a known duration, clip port next to `TheaterImages`) as the direction
   for the M4 recorded-lines ADR? accept / revise.
3. GPL espeak-ng as an exception? expected: no.
4. Voices fine-tuned from lessac (Thorsten Piper) acceptable? expected: no.
5. If a voice download comes later: allowed from our own GitHub release, pinned SHA-256, behind the parent gate?
   yes / no / bundle only.
6. After listening to the samples on the iPhone: is Thorsten medium clearly better than the iPhone's German premium
   voice? yes / no (if no, option A is settled by sound alone).

## Execution notes (nonbinding)
- 2026-12-10: worktree on `eval/neural-voice` from `origin/main` df69b84; spike on local branch `spike/piper`
  (bench.py, tts_bench.c), never pushed.
- 2026-12-10: host, simulator and emulator measured; samples in `build/voice-samples/`; licences checked (sherpa-onnx
  2.0 has no espeak-ng; English lexicon drops unknown words; lessac base in most voices).
- 2026-12-10: evaluation page, draft ADR-0010, TASKS, FIRST_DRAFT and log updated.
- 2026-12-10: intent: push `eval/neural-voice` and open one docs PR to `main`; merge after `checks` and `platform` are green (orchestrator watches CI).
