---
type: Evaluation
title: "Clean German neural voice"
description: Follow-up of the neural-voice evaluation before the M4 audio ADR. Thorsten-Voice published a CC0 Piper voice trained without lessac (Piper-Thorsten-CC0, 2026-11), which removes the voice licence blocker; German phonemizers measured against espeak-ng on the five story lines and 30 invented names, each with its licence chain (no clean German phonemizer matches espeak's conventions; the one that does, apptor-g2p-de, was learned from espeak-ng's readings); a clean English path (CMUdict + the Apache-2.0 northlight G2P + public-domain voices); other engines checked; a training estimate from Thorsten-Voice's published runs with today's GPU prices; bundling against download. Ends with the owner's decisions.
tags: [evaluation, theater, voice, tts, piper, sherpa-onnx, phonemizer, licence, privacy, f-droid, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-17T16:00:00Z }
---

# Clean German neural voice
Status: measured 2026-12-17 with plan [clean-german-voice](../plans/m4-story-spike-4-clean-german-voice.md);
**the owner chose both default voices the same day** (see "Owner's answers"): German rhasspy Thorsten medium (rdh base)
with apptor-g2p-de, English Piper `en_US-hifi_tts_92` with CMUdict + northlight. Background: the
[neural-voice evaluation](neural-voice.md) (2026-12-10) found the runtime fine (`sherpa_onnx`, Apache-2.0) and two
blockers: no permissive German phonemizer, and voices fine-tuned from the research-only "lessac" voice. Owner then:
no GPL exception for espeak-ng, no voices derived from lessac, Thorsten sounded better than the premium voices, lines
as audio clips ([ADR-0010](../architecture/adr/0010-lines-as-audio-clips.md)).

## Owner's answers (2026-12-17)
- **Final choice, after listening to all samples** (replaces the first German choice below): "german:
  de-thorsten_rhasspy_rdh-apptor_g2p.wav. english: en-piper_hifi_tts_92-cmudict_northlight.wav. Ship them and make
  them the defaults." **German default: rhasspy's `de_DE-thorsten-medium`** (retrained on 2026-11-09 from the clean rdh
  base) **with apptor-g2p-de** (grey zone accepted); Piper-Thorsten-CC0 is not used. **English default: Piper
  `en_US-hifi_tts_92` medium with CMUdict + northlight** (decision 5); CC BY 4.0 data, so the credit (Hi-Fi TTS,
  NVIDIA; Cori Samuel) goes on the app's licences/about page.
- **When (decision 7, now the owner's):** "build them first in the rest of M4 with recorded lines": the own voice and
  recorded lines come together, both through ADR-0010's clip port.
- **Distribution (decision 6, revised):** "Can we offer them as downloads in the app, without hosting a server
  ourselves?": the owner's wish; see "Distribution as in-app downloads".
- First answer, the same day (superseded where the final choice differs):
- **German default: Piper-Thorsten-CC0 with apptor-g2p-de** (sample `de-thorsten_cc0-apptor_g2p.wav`: "it's pretty
  good, let's ship it as German default"). Decision 1: yes; decision 2: option 3. The owner heard the explanation of
  the grey zone (apptor-g2p-de is Apache-2.0 as claimed by its publisher and was learned from espeak-ng's readings;
  no espeak-ng code or data ships) and **accepts it for the German default**. No training now (decision 3: none).
- **English: LJSpeech is "not very good"**; maybe another good platform-independent English default later; a quick
  check of other English options followed the same day (section "English options"). Decision 5 open until the owner
  has listened to those samples.
- Decision 4 (no CC BY-SA data in the app): **recommendation taken, the owner may revise.** Decisions 6 and 7: first
  taken as recommended, then revised by the owner (above).
- Correction found during the English check: rhasspy's `de_DE-thorsten-medium` was **retrained on 2026-11-09 from
  the "rdh" base** (a Flemish CC0 voice trained from scratch), so it is no longer lessac-derived. The sample first
  named `de-thorsten_lessac-espeak-OLD.wav` was rendered from that current file: it is renamed
  `de-thorsten_rhasspy_rdh-espeak-REFERENCE.wav`, and `de-thorsten_rhasspy_rdh-apptor_g2p.wav` adds it with the
  chosen phonemizer. The first evaluation (2026-12-10) and this plan still assumed the lessac lineage (probably from sherpa-onnx's
  packaged 2023 copy); the file measured here is the current rhasspy one (SHA-256 `fd270eb3…`, card checked). Both Thorsten voices
  are clean now; the owner may compare the two with apptor-g2p-de before the default is built (same size and speed).

## Result in short
- **The voice blocker is gone.** Thorsten-Voice published
  [Piper-Thorsten-CC0](https://huggingface.co/Thorsten-Voice/Piper-Thorsten-CC0) (November 2026, last change 2026-11-24): a Piper
  medium voice, 22.05 kHz, trained from random weights on Thorsten's own CC0 recordings (Piper-Scratch → Piper-Base →
  fine-tune), "no lessac checkpoint or any other third-party model anywhere in its training history"; weights,
  checkpoints and configs CC0. Same size and speed as the old voice (63.5 MB, RTF 0.05 on the Mac with two threads,
  first line 0.2 s). Its card says pronunciation and stress of some words are weaker than in the lessac-based voice:
  the owner's ear decides (samples below).
- **The phonemizer blocker remains for German, and only German.** Piper voices, the CC0 one included, are trained on
  espeak-ng phonemes. Every German phonemizer inside the licence allowlist reads differently: 17–20 % phoneme
  mismatch against espeak-ng on the five lines, 29 % on the 30 invented names (wrong vowel length, full vowels for
  schwa, no compound stress); none drops a word. The one German phonemizer that matches (1.1 % / 2.6 %),
  **apptor-g2p-de** (12 MB ONNX, Apache-2.0 claimed), was trained on espeak-ng's readings of 480,000 words: it
  contains no espeak code or data file, but it is learned from the GPL program's output. That is a licence grey zone
  for the owner, like the espeak-built English lexicon in the first evaluation.
- **English is unblocked:** CMUdict (BSD) as the lexicon and the
  [northlight G2P](https://huggingface.co/northlight-ai/gpl-free-multilingual-g2p-onnx) (Apache-2.0, trained only on
  BSD/Apache data, 16 MB int8) for unknown words: 12.4 % / 17.2 % mismatch against espeak-ng after a small convention
  map, no word dropped, 2–5 ms per word; voices: public-domain LJSpeech (and Cori, Kristin, Norman, Joe from the
  first evaluation).
- **Training from scratch is no longer needed for a clean voice**: Thorsten-Voice did it and published the numbers
  (about 356 A40-hours for the whole chain, ≈ 185–470 USD at today's prices). Training is now only an option to make
  the CC0 voice speak *our own* clean German phonemes (fine-tune, ≈ 13–27 A40-hours, ≈ 7–36 USD) or plain letters
  (≈ 26–250 A40-hours, ≈ 13–330 USD). Estimate only; nothing booked.
- **Recommendation:** listen first. Then: German voice = Piper-Thorsten-CC0; German phonemizer = our own clean
  rule-based G2P (start: Epitran's MIT rules, plus stress and an exception list) with one fine-tune of the CC0 voice
  on its output if the plain mismatch is audible (budget cap ≈ 50 USD, the owner's step); apptor-g2p-de only if the
  owner accepts the grey zone (then no training at all). English = CMUdict + northlight + LJSpeech. **Bundle** the
  voices (≈ 160 MB for German and English plus the runtime) instead of downloading them, so no hard rule changes.

## Method
- **Where:** worktree `../kritzel-theater-voice`, everything under `build/voice-spike/` (gitignored): a Python 3.13
  venv, the downloads, three scripts (`scripts/phon_bench.py`, `samples.py`, `asr_check.py`), results as JSON
  (`results/`), samples (`samples/`, `samples-variance/`). Spike code, not committed (as the first evaluation's
  `spike/piper`). Mac with Apple M2 Pro, sherpa-onnx 2.0.4 (the version the app would use), ONNX Runtime 1.32.
- **Texts:** the first evaluation's five lines in German and English, plus 30 invented kids' names and words
  (15 German-style: Stachelino, Wuschelbär, Zickzackzebra, Funkelstern, Knuddelmonster, Krokofant, Glitzerfee,
  Zappelfisch, Schnuffelhase, Brummbrumm, Plüschi, Quietschi, Trötofant, Wackelzahn, Blubberblase; 15 English-style:
  Spikey, Lotta, Fluffy, Bumbleberry, Snickerdoodle, Twinkletoes, Dragonzilla, Wobbles, Zoomy, Fizzwick, Moonpie,
  Crunchy, Gloop, Xyla, Jojo), each read in both languages.
- **Reference:** espeak-ng (through the `piper-tts` wheel, GPL, on this Mac only) gives the phonemes the voices were
  trained with. It is the target for "what the voice expects", not ground truth: it misreads names too
  (Funkelstern → fˈʊŋkɛlstɜn, Lotta → lˈɔtɑː).
- **Mismatch:** phoneme error rate (edit distance over the voice's symbols / reference length), with and without
  stress marks; "raw" output and "mapped" through a small hand-written convention map per language (e.g. German ʁ →
  r/ɾ, final -er → ɜ, aspiration and glottal stops dropped, a simple stress rule for phonemizers without stress;
  English ʌ → ə when unstressed, flapped t, function words unstressed). Words without phonemes and symbols the voice
  doesn't know were counted (none in the mapped variants).
- **Samples:** five story lines per language, each with one invented name (German: Funkelstern, Krokofant,
  Wuschelbär, Stachelino, Zickzackzebra; English: Bumbleberry, Fizzwick, Snickerdoodle, Spikey, Twinkletoes),
  synthesized through sherpa-onnx with pre-made phonemes (`GenerationConfig.phoneme_codepoints`), 0.4 s apart.
- **Intelligibility proxy:** each sample transcribed by Whisper small (MIT, int8, sherpa-onnx), word error rate against
  the text. On five lines it is **too noisy to rank phonemizers**: the same phonemes rendered three times gave
  22–31 % (espeak-ng) and 24–33 % (apptor). Reported only as a range; the owner's ear decides.

## Phonemizers (Question 1)

| Candidate | Code | Data / weights | Licence verdict | Unknown words | German | English |
|---|---|---|---|---|---|---|
| espeak-ng (reference) | GPL-3.0 | GPL-3.0 rules and lists | **No** (owner, 2026-12-10) | rules, never fails | target | target |
| [apptor-g2p-de](https://huggingface.co/apptor/apptor-tiny-tts) (conv + BiGRU + CTC, 12.4 MB ONNX, hand list of exceptions) | Apache-2.0 | Apache-2.0 claimed; **learned from espeak-ng's readings** of ~480k words from Common Voice (CC0) sentences | **Grey zone: owner decision.** No espeak code or data shipped; the model reproduces the GPL program's output | model, never fails | **1.1 % / 2.6 %** (lines / names); stress included; 2.5 ms/word | — |
| [gruut](https://github.com/rhasspy/gruut) 2.4 (lexicon + CRF guesser) | MIT (archived 2024) | German lexicon "built from Wiktionary" (gruut 0.5 README) via Kyubyong/pron_dictionaries: **CC BY-SA**; no stress marks; the `espeak/` variant is espeak output; depends on `num2words` (LGPL) | **No** without accepting CC BY-SA data | CRF guesser (doubles letters: "tsˈappɛlfɪʃ", "Crunchy" → "tsrˈʊŋyː") | 18.5 % / 30.0 % | 12.0 % / 26.0 % (lexicon from CMUdict) |
| [voicegarden-lexicons](https://github.com/AACTools/voicegarden-lexicons) `de` (+ Phonetisaurus guesser, floravox runtime) | Apache-2.0 OR MIT | the gruut German lexicon: its manifest now says **CC BY-SA 4.0 (Wiktionary)** | **No** (as gruut); the readme's "MIT" and "the phonemizer Piper's voices were trained with" are wrong for German | Phonetisaurus FST (32 MB) | as gruut (same rows) | `en-cmudict` bundle: BSD, see CMUdict |
| [MFA German dictionary](https://mfa-models.readthedocs.io/en/latest/dictionary/German/German%20MFA%20dictionary%20v3_0_0.html) v3 (143k words) + Epitran for unknown words | — | CC BY 4.0 stated; sources undocumented; MFA phone set, **no stress**, reduced variants | Probably yes with attribution; provenance unclear | Epitran | 17.0 % / 28.8 % (with our stress rule) | — |
| [Epitran](https://github.com/dmort27/epitran) `deu-Latn` (rules) | MIT | hand-written rule map, MIT | **Yes** | rules, never fails | 19.6 % / 28.8 % (long vowels in closed syllables, full vowels for schwa: "tsˈiːktsaːktsɛːbraː", "knˈuːdɛlmɔnstɜ"); 0.04 ms/word | needs Flite for English |
| [northlight G2P](https://huggingface.co/northlight-ai/gpl-free-multilingual-g2p-onnx) (int8 encoder + decoder, 16.2 MB; homograph model 7.7 MB optional) | Apache-2.0 | trained on CMUdict, LIUM fr, SLR34, UniDic (BSD/Apache) and Apache-2.0 homograph data; "zero espeak-ng outputs and zero Wiktionary" | **Yes** (attribution in NOTICE) | model, never fails | **no German** ("no clean non-ShareAlike German lexicon met the 30k-entry threshold") | 12.9 % / 17.2 % alone; **12.4 % / 17.2 % behind CMUdict**; 2–5 ms/word |
| CMUdict (lexicon, 135k words) | — | BSD-2-like | **Yes** | needs a guesser | — | see above |
| [DeepPhonemizer](https://github.com/as-ideas/DeepPhonemizer) | MIT | German/multilingual model trained on WikiPron (CC BY-SA); **its download is gone** (S3 403, 2026-12-17); English CMUdict-IPA model on a mirror (MIT claimed) | English: probably yes; German: no model | model | — | 13.3 % / 34.8 % behind CMUdict (no stress on unknown words) |
| [OpenPhonemizer](https://github.com/NeuralVox/OpenPhonemizer) | BSD-3-Clause-Clear | English only; training data made with espeak (CC BY-SA 4.0); archived 2026-03 | No (grey + SA) | — | — | not measured (northlight's card: worse than northlight) |
| misaki (Kokoro's G2P) | Apache-2.0 | English dictionaries; falls back to espeak-ng | not measured (needs spaCy) | espeak-ng or nothing | German only in a fork that calls espeak-ng | northlight's card: 41 % PER without espeak |
| ByT5 G2P (voicegarden, CharsiuG2P) | Apache-2.0 / MIT | trained on Wiktionary/WikiPron: CC BY-SA | **No** without CC BY-SA | model | 81 % exact words (card) | — |

PER = mismatch against espeak-ng after the convention map; stress-free numbers and the raw numbers are in
`results/phon_bench.json`. What the numbers mean:
- **No candidate drops a word**, unlike the sherpa-onnx lexicon frontend in the first evaluation: every one has a
  guesser or rules behind the lexicon. Kids' names always get *some* reading.
- **German clean candidates are similar** (17–20 % on the lines, 29 % on the names) and their errors are the same
  kind: vowel length, schwa, stress in compounds and names. Wiktionary data doesn't help (no stress marks, CC BY-SA).
- **espeak-ng's German conventions can be learned**: apptor-g2p-de reproduces them almost exactly, including stress
  and secondary stress in compounds ("vˌʊʃəlbˈɛːɾ", "knˈʊdəlmˌoːnstɜ"). Its remaining differences are mostly r vs ɾ.
- **English is fine with clean parts**: the CMUdict + northlight readings of the English-style names are what a
  speaker would say (bˈʌmbəlbˌɛɹi, snˈɪkɚdˌuːdəl, fˈɪzwɪk); remaining differences are conventions (ɑɹ vs ɑːɹ,
  function-word stress) a mapping table settles.
- A German phonemizer of our own is small work in code (rules + stress + exceptions, pure Dart in `theater`) and stays
  clean; its quality ceiling is the open question. Its mismatch with espeak's conventions matters only while the
  voice is espeak-trained: fine-tuning the CC0 voice on our phonemizer's output (training scenario B) removes it.

## Voices and engines (Question 2)

| Voice / engine | Code (runtime) | Weights | Training data | Verdict | Notes |
|---|---|---|---|---|---|
| **Piper-Thorsten-CC0** (de, medium) | sherpa-onnx Apache-2.0 (Piper training code piper1-gpl is GPL-3.0, used only as a tool) | CC0 | Thorsten-Voice 2021.02 + 2022.10 neutral, CC0, single speaker | **Yes** | needs espeak-style phonemes; its config merges vowel clusters (aɪ, aʊ, ɔɪ) into one token each, which sherpa-onnx 2.0.4's `tokens.txt` can't hold (one code point per token): mapped to private-use code points here, a small integration detail |
| Piper-Scratch / Piper-Base (Thorsten-Voice) | as above | CC0 (incl. checkpoints, ~850 MB each) | as above | **Yes** | the starting points for our own fine-tune |
| de_DE-thorsten medium (rhasspy, retrained 2026-11-09) | sherpa-onnx | repo MIT | Thorsten CC0, fine-tuned from the rdh base (nl_BE, CC0, trained from scratch) | **Yes** | the same voice as before in a clean retrain; `thorsten_emotional` (8 emotions) was retrained from it on 2026-12-12; `thorsten-high` is still lessac-based (**no**) |
| de_DE-mls-medium (236 speakers) | sherpa-onnx | — | Multilingual LibriSpeech, CC BY 4.0, trained from scratch | **Yes** with attribution | many voices (per-character voices in M5); audiobook quality varies by speaker; speaker 0 reads at half speed |
| vits-coqui-de-css10 (Coqui VITS, **characters, no phonemizer**) | sherpa-onnx | BSD-3-Clause (Neon) | CSS10 German (LibriVox, public domain; dataset repo Apache-2.0) | **Yes** | proof that a German voice can read plain letters: no phonemizer, names read by learned spelling rules; older, audiobook sound; 71 MB |
| Thorsten-Voice Coqui VITS / Tacotron2 | Coqui TTS (MPL-2.0) | Apache-2.0 | CC0 | voice yes; VITS uses gruut (Wiktionary, CC BY-SA), Tacotron2 espeak-ng | older (2022), needs an ONNX export; not listened to |
| Thorsten-Voice Kokoro (and kikiri "Martin", "Victoria") | Apache-2.0 | Apache-2.0 | Kokoro base trained partly on "synthetic audio generated by closed TTS models"; German G2P = a misaki fork calling espeak-ng | **No** for now (espeak-ng at run time; base data terms unclear) | 82M parameters, heavier on phones |
| apptor-tiny-tts (de, 4.5M params) | Apache-2.0 | Apache-2.0 | 12 h synthetic speech from Qwen3-TTS (Apache-2.0) | voice: yes; its G2P see above | tiny and fast; synthetic two-voice sound; not listened to |
| Supertonic 3 (31 languages incl. de) | MIT samples | **OpenRAIL-M** (use restrictions) | — | **No** (not on the allowlist; upstream archived) | in sherpa-onnx |
| MMS-TTS deu, Phonon 40M de | — | CC BY-NC | — | **No** | non-commercial |
| Kyutai Pocket TTS | MIT | CC BY 4.0 per mirrors; the official download is gated (account) | English | not checked further | its German derivative Phonon is CC BY-NC |
| Kitten TTS mini 0.8 | Apache-2.0 | Apache-2.0 | undocumented | see "English options" | English only |
| en_US-ljspeech, en_US-kristin/norman (from scratch), en_US-john (from Kristin), en_US-joe (rdh base) | sherpa-onnx | — | public domain / CC0 | **Yes** | English voices; more in "English options" |

F-Droid: unchanged from the [first evaluation](neural-voice.md#f-droid): the sherpa-onnx packages ship prebuilt native
libraries (build from source in an F-Droid flavor, or a flavor without the neural voice); CC0 / CC BY / public-domain
voices are fine as data.

### Listening samples (local, not committed)
In `/Users/patric.sherif/private/development/kritzel-theater-voice/build/voice-spike/samples/` (the worktree is
removed after this plan's PR merges: listen before, or copy the folder). Each file: five lines, one invented name per
line. Whisper WER from one render, noisy (see Method).

| File | Voice | Phonemes | Whisper WER |
|---|---|---|---|
| `de-thorsten_cc0-espeak-REFERENCE.wav` | CC0 Thorsten | espeak-ng (GPL, local reference) | 22 % (22–31 % over 3 renders) |
| `de-thorsten_cc0-apptor_g2p.wav` | CC0 Thorsten | apptor-g2p-de (grey) | 33 % (24–33 % over 3 renders) |
| `de-thorsten_cc0-epitran.wav` | CC0 Thorsten | Epitran + map + stress rule (MIT) | 28 % |
| `de-thorsten_cc0-mfa_epitran.wav` | CC0 Thorsten | MFA dictionary (CC BY 4.0) + Epitran | 28 % |
| `de-thorsten_cc0-gruut_wiktionary.wav` / `-nostress.wav` | CC0 Thorsten | gruut (CC BY-SA), with / without our stress rule | 24 % / 41 % |
| `de-thorsten_cc0-int8-espeak-REFERENCE.wav` | CC0 Thorsten int8 (19.3 MB) | espeak-ng | 22 % (RTF 0.18 instead of 0.05) |
| `de-thorsten_rhasspy_rdh-espeak-REFERENCE.wav` (first named `de-thorsten_lessac-espeak-OLD.wav`) | rhasspy Thorsten medium, rdh base (clean, see Owner's answers) | espeak-ng | 14 % |
| `de-thorsten_rhasspy_rdh-apptor_g2p.wav` | rhasspy Thorsten medium, rdh base | apptor-g2p-de | — |
| `de-css10_chars-no_phonemizer.wav` | Coqui CSS10, letters | none | 17–26 % |
| `de-mls_speaker124-espeak-REFERENCE.wav`, `de-mls_speaker44-…`, `de-mls_speaker124-apptor_g2p.wav`, `de-mls_speaker124-mfa_epitran.wav` | MLS speakers 124, 44 | as named | 29–47 % |
| `de-mls-12_speakers-espeak-REFERENCE.wav` | 12 MLS speakers, one line each | espeak-ng | — |
| `en-ljspeech-espeak-REFERENCE.wav` | LJSpeech | espeak-ng | 28 % |
| `en-ljspeech-cmudict_northlight.wav` | LJSpeech | CMUdict + northlight (clean) | 21 % |
| `en-ljspeech-gruut.wav` | LJSpeech | gruut | 30 % |

Extra renders for the variance check: `samples-variance/`. The phonemes sent for every sample are in
`results/samples.json`. Questions for the ear: does CC0 Thorsten sound as good as the old voice and better than the
iPhone premium voice; can you hear a difference between the espeak, apptor and clean (Epitran, MFA) phonemes,
especially on the names; is the letter-based CSS10 voice acceptable as a fallback idea?

## English options (2026-12-17, after the owner's answer)
A quick check, about an hour: English voices that sound better than LJSpeech, run on the device on iOS and Android
through sherpa-onnx, with code, weights and data checked. Same five English lines with one invented name each;
phonemes from CMUdict + northlight where a phonemizer is needed (espeak-ng only as a local reference); all through
sherpa-onnx 2.0.4 on the Mac (two threads); Whisper WER on one render (noisy, but the gap to LJSpeech's 21–30 % is
large).

**The Piper set changed in November and December 2026:** rhasspy retrained most voices away from lessac onto two clean
bases: `hifi_tts_92` (Cori Samuel, Hi-Fi TTS, CC BY 4.0, **trained from scratch**, "base model for finetuning,
replacing lessac") and `rdh` (CC0). The voices named in the first evaluation: Kristin and Norman trained from scratch
(LibriVox, public domain), Joe from the rdh base (CC0), Cori now a fine-tune of hifi_tts_92 on her own recordings
(CC BY 4.0; Bryce Beattie's earlier from-scratch Cori replaced). None is lessac-derived. Still lessac-based or not
usable: libritts_r (lessac), reza_ibrahim (lessac), kathleen and danny (Ryan, NC), hfc_female/male, semaine,
l2arctic (NC data), northern/southern_english (CC BY-SA data), amy, jenny_dioco, kusal ("see URL", unclear).

| Option | Code | Weights | Training data | Verdict | Size | RTF (Mac, 2 threads) | Whisper WER |
|---|---|---|---|---|---|---|---|
| **Piper `en_US-hifi_tts_92` medium** (US, female) | sherpa-onnx Apache-2.0 | repo MIT | Hi-Fi TTS reader 92, **CC BY 4.0**, from scratch | **Yes** (credit NVIDIA's Hi-Fi TTS dataset and Cori Samuel) | 63 MB | 0.05 | 9 % (clean phonemes), 5 % (espeak) |
| **Piper `en_GB-cori` medium** (British, same reader) | as above | repo MIT | same, fine-tuned from hifi_tts_92 | **Yes** (as above) | 63 MB | 0.05 | 14 % (US phonemes on a British voice), 9 % (espeak `en-gb-x-rp`) |
| **Kokoro v1.0** int8 (54 voices; `af_heart`, `bm_george` rendered) | Apache-2.0 | Apache-2.0 | "permissive/non-copyrighted" audio incl. **synthetic audio from closed commercial TTS models** | **Owner decision** (provider terms of that synthetic data are unknown); its own `lexicon-us-en.txt` (178k words, provenance undocumented) + northlight for unknown words | 132 MB (int8, with voices; fp32 ≈ 330 MB) | **0.74–0.78** (too slow for older phones) | 7 % |
| **Kitten TTS mini 0.8** (8 voices; `expr-voice-2-f` rendered) | Apache-2.0 | Apache-2.0 | **undocumented** | Owner decision (data unknown) | 67 MB | 0.45 | 7 % |
| **Pocket TTS** int8 (Kyutai; voice from a reference clip, plain text, no phonemizer) | MIT / Apache-2.0 (ONNX export) | **CC BY 4.0** | 88k hours of public English speech (list not checked); voice = any reference clip (`bria.wav` from Kyutai's repo, licence not checked) | Probably yes with attribution, plus a voice clip we own (e.g. one recorded by the owner or a CC0 one) | 98 MB | 0.19 | 7 % |
| Matcha-TTS LJSpeech (icefall) | Apache-2.0 | Apache-2.0 | LJSpeech (public domain) | Yes | 77 MB | not rendered (same LJSpeech voice the owner found weak) | — |
| MeloTTS English | MIT | MIT | undocumented | not rendered | 163 MB | — | — |
| ZipVoice (zh/en) | Apache-2.0 | Apache-2.0 | Emilia (**CC BY-NC**) | **No** | — | — | — |
| Supertonic 3 | MIT | **OpenRAIL-M** | — | **No** (allowlist) | 129 MB | — | — |
| Parler-TTS mini, StyleTTS2 LJSpeech | Apache-2.0 / MIT | — | — | not rendered: Parler mini has 880M parameters (no phone fit); StyleTTS2 is Kokoro's architecture without an ONNX package and needs espeak-ng | — | — | — |

Samples, each five lines (`/Users/patric.sherif/private/development/kritzel-theater-voice/build/voice-spike/samples/`):
`en-piper_hifi_tts_92-cmudict_northlight.wav`, `en-piper_hifi_tts_92-espeak-REFERENCE.wav`,
`en-piper_cori-cmudict_northlight.wav`, `en-piper_cori-espeak-REFERENCE.wav`,
`en-kokoro_v1_int8_af_heart-lexicon_northlight.wav`, `en-kokoro_v1_int8_bm_george-lexicon_northlight.wav`,
`en-kitten_mini_0_8_f1-cmudict_northlight.wav`, `en-kitten_mini_0_8_f1-espeak-REFERENCE.wav`,
`en-pocket_tts_int8_bria-plain_text.wav`; the LJSpeech ones for comparison: `en-ljspeech-*.wav`. Phonemes sent:
`results/en_samples.json`.

**Recommendation for English (chosen by the owner): Piper `en_US-hifi_tts_92` medium** (or `en_GB-cori` if the owner prefers a British
reader; the same reader and licence, but a British voice wants British phonemes: CMUdict is American, so Cori would
need a British lexicon or a US/GB mapping). Same engine, size and speed as the German default, clean licences
(CC BY 4.0 with attribution), and the clean phonemizer path is already measured. Kokoro and Kitten may sound more
lively, but their training data can't be checked and Kokoro is 15× slower; Pocket TTS is the interesting
alternative if a voice clip of our own is acceptable (to check: its training-data list, and RTF on a phone).

## Training estimate (Question 3)
Published runs (Thorsten-Voice model cards, one NVIDIA A40 48 GB, piper1-gpl, batch 32):

| Run | Data | Epochs | Time |
|---|---|---|---|
| Piper-Scratch (random start) | 2022.10 neutral, 11.2 h | 1,800 | 4.3 days ≈ 103 GPU-hours |
| Piper-Base (from Scratch) | 2021.02 + 2022.10 neutral, 32.4 h | 1,000 | 12–15 min/epoch, ≈ 10 days ≈ 200–250 GPU-hours |
| Piper-Thorsten-CC0 (fine-tune of Base) | 2022.10 neutral, 9.7 h | 200 | 3.5–4 min/epoch ≈ 13 GPU-hours |

Our scenarios (A40-hours; estimates, the factor for a changed input is a guess):

| Scenario | What | A40-hours |
|---|---|---|
| A | none: use the CC0 voice with a phonemizer in espeak's conventions | 0 |
| B | fine-tune Base or the CC0 voice on the same data, phonemized by **our own clean German G2P** | 13–27 (200–400 epochs on 9.7 h) |
| C | the same with **plain letters** (Piper `phoneme_type: text`, like the CSS10 voice): the text encoder relearns | 26–250 (400–1,000 epochs on 9.7 h, or 500–1,000 on 32 h) |
| D | redo Thorsten-Voice's whole chain with our phonemizer | ≈ 356 |

Prices on 2026-12-17 (on-demand, per GPU-hour): RunPod Secure Cloud A40 **0.59 USD** (page updated 2026-12-11;
serverless A40 1.22 USD, not suited to multi-day runs); Vast.ai A40 **0.50–0.54 USD** (3 offers in its live API),
RTX A6000 median 0.49 USD (14 offers); Lambda 1× A6000 **1.09 USD**; Modal L40S **1.99 USD** (0.000553 USD/s; free
30 USD per month on the Starter plan), assumed ≈ 1.5× an A40's speed.

| Scenario | RunPod A40 | Vast.ai A40 | Lambda A6000 | Modal L40S |
|---|---|---|---|---|
| B | 8–16 USD | 7–15 USD | 14–29 USD | 18–36 USD |
| C | 15–148 USD | 13–135 USD | 28–273 USD | 35–332 USD |
| D | ≈ 210 USD | ≈ 185 USD | ≈ 388 USD | ≈ 472 USD |

Add 50–100 % for a failed or repeated run, plus storage for checkpoints (850 MB each) of a few USD. All four need an
account and a payment method: the owner's step. **Effort** for B: about 2–4 working days (our G2P and its tests,
phonemizing 12k utterances locally, the training setup from Thorsten-Voice's published config and script, listening
tests), the GPU running unattended. **Risks:** a fine-tune on a different phoneme convention may need more epochs
than the estimate; our G2P's errors are learned as they are (ambiguous symbols lose information); spot/community
machines can be interrupted (resume from the last checkpoint). The training code piper1-gpl is GPL-3.0 but only runs
on the rented machine; the weights it produces are not covered by it (Thorsten-Voice publishes the same way, CC0).

## Bundling vs download (Question 4)

| Item | Size |
|---|---|
| sherpa-onnx runtime | ≈ 11 MB Android arm64 download, 28 MB iOS installed (first evaluation) |
| German voice, CC0 Thorsten medium fp32 / int8 | 63.5 MB / 19.3 MB (int8 3.5× slower: RTF 0.18 on the Mac; risky on older phones) |
| English voice, LJSpeech medium fp32 | 63.5 MB |
| German G2P: own rules / apptor-g2p-de / Wiktionary lexicon + guesser | < 1 MB / 12.4 MB / 11.7 + 32 MB |
| English G2P: CMUdict text + northlight int8 (+ homographs) | 3.9 MB + 16.2 MB (+ 7.7 MB) |

- **Bundled**, German and English: ≈ 150–160 MB plus the runtime; German only ≈ 65–76 MB plus the runtime. Google
  Play allows a 500 MB base module (compressed); the App Store has no practical limit at this size, but a bigger
  first download. F-Droid accepts the data (free licences). No hard rule changes; works offline from the start, the
  same on every device.
- **Download from our own host** (GitHub release with pinned SHA-256, behind the parent gate, as sketched in the first
  evaluation): smaller app, but network access outside `ai_access` changes a hard rule and the network guard, reveals
  the device's IP address to the host, and needs a release process for model files.
- **Store-hosted asset packs** (Play Asset Delivery on-demand/fast-follow; Apple-hosted Background Assets on iOS 26+):
  the store delivers the voice after install, no own server; still network traffic outside `ai_access` (by the OS),
  Play collects device metadata for it, and F-Droid has no equivalent (bundle there).
- **Recommendation: bundle** both voices (fp32) with the phonemizers; revisit store-hosted packs if the app size
  becomes a complaint. A download changes a hard rule and needs the owner.

## Integration notes
- The shape of the first evaluation's "Integration shape" holds: `PiperVoice implements VoiceSource` in
  `theater/data`, a phonemizer behind a small interface there (German: own rules in Dart, or the apptor ONNX model;
  English: CMUdict lookup + the northlight ONNX model through ONNX Runtime), lines rendered to clips with a known
  duration (ADR-0010). No new module.
- Pass phonemes as code points (`phoneme_codepoints`) and ship our own `tokens.txt` with the CC0 voice's vowel
  clusters mapped to private-use code points (sherpa-onnx 2.0.4 can't read two-code-point tokens; its own packaging
  script drops them, which would feed "aɪ" as "a" + "ɪ" to a voice trained on the merged token).
- Text normalization (numbers, abbreviations) is still needed before any phonemizer (sherpa-onnx's English FST is
  Apache-2.0; German needs our own, e.g. digits for ages and counts).
- Credits on a licences screen: Thorsten-Voice (CC0, credit anyway), MLS (CC BY 4.0, if used), northlight and CMUdict
  notices, MFA (CC BY 4.0, if used).

## Options
- **1. Clean now, no training:** CC0 Thorsten + our own German rules (Epitran's MIT map as the start, stress rule,
  exceptions); English clean. Cost: work only. Risk: the 17–29 % mismatch may be audible on names (listen to the
  Epitran/MFA samples).
- **2. Clean + one fine-tune (recommended if option 1 is audibly worse than the espeak reference):** as 1, then
  fine-tune the CC0 voice on our G2P's output (scenario B, ≈ 7–36 USD, cap ≈ 50 USD); the voice then expects exactly
  what our phonemizer writes.
- **3. apptor-g2p-de:** best match today, no training, 12.4 MB; licence grey zone (learned from espeak-ng's output;
  a single small publisher's Apache-2.0 claim). Not shipping espeak itself, but close to the "no espeak" decision.
- **4. A letter-based voice:** fine-tune the CC0 voice on plain letters (scenario C, ≈ 13–330 USD): no phonemizer at
  all, names read by learned German spelling; the CSS10 sample shows the idea works, quality of a Thorsten version
  unknown.
- **5. Stay on system voices** (today's state, ADR-0010 ready for a neural voice later).

## Distribution as in-app downloads (owner's wish, 2026-12-17)
The owner wants the voices offered as downloads in the app, without a server of our own. Short assessment (current
docs checked 2026-12-17), to settle in the increment's plan:
- **Google Play: Play Asset Delivery, on-demand asset packs.** Google hosts the packs in the app bundle; the app asks
  the Play Store to fetch a pack (each pack well under Play's per-pack limit; 63 MB per voice). The download goes from
  Google Play like an app update; the app itself opens no connection. Needs Google's Play asset-delivery library
  (closed source under the Play Core SDK terms, not on the licence allowlist): **only in a Play flavor**, owner
  decision on that library; a small platform channel (no maintained Flutter plugin checked yet).
- **App Store: Apple-hosted asset packs (Background Assets, managed).** Apple hosts the packs (200 GB included in the
  developer membership) and the system downloads and updates them; **iOS 26 or later** (the app targets iOS 15 today,
  so older devices would need the bundled voice or the system voices). On-Demand Resources is legacy (Apple said at
  WWDC25 it will be deprecated) and is not recommended.
- **Third-party host (GitHub Releases or Hugging Face):** works on every platform, F-Droid included, but the app would
  contact a server outside `ai_access` (the request reveals the device's IP address to that host): this changes the
  hard rule "only `ai_access` sends data off the device" and needs the owner's decision; plus integrity checks
  (SHA-256 pinned in the app).
- **F-Droid build:** no store packs. Options: bundle the voices in the F-Droid build (larger download, simplest), a
  GitHub release download (the hard-rule question above), or system voices only.

**Recommendation:** store-hosted asset packs on Google Play and the App Store (they keep the "only `ai_access`
contacts servers" rule closest: the store or the system downloads, like an app update), the voices bundled in the
F-Droid build, and system voices on iOS before 26 until the download arrives. To decide in the plan: the Play
library's licence (Play flavor only), the iOS 26 floor, and whether a small German+English bundle in every build is
simpler (about 160 MB for both voices with their phonemizers, see "Bundling vs download").

## Owner decisions needed
All answered on 2026-12-17 (see "Owner's answers"); the distribution options are settled in the increment's plan.

1. After listening: is **Piper-Thorsten-CC0** good enough as the German voice (compared with the old lessac voice
   and the iPhone premium voice)? yes / no.
2. **German phonemizer:** option 1 (own clean rules, no training), 2 (own rules + fine-tune), 3 (apptor-g2p-de,
   grey zone), 4 (letters, training) or 5 (no own voice yet)? Recommendation: start with 1 and decide 2 by ear.
3. **Training budget:** approve the scenario B estimate (≈ 7–36 USD, cap ≈ 50 USD, one provider, e.g. RunPod or
   Vast.ai A40)? Account and payment are the owner's steps; nothing is booked before. yes / no / later.
4. **CC BY-SA data** (Wiktionary lexicons, ByT5 G2P models) in the app: no (recommended) / yes.
5. **English:** CMUdict + northlight + a public-domain voice (LJSpeech or Cori/Kristin/Norman/Joe, by ear) as the
   English voice: yes (recommended) / no (system voices for English).
6. **Bundling vs download:** bundle German and English (≈ 160 MB + runtime, recommended) / German only / store-hosted
   asset packs / own download (changes a hard rule).
7. **When:** the own-voice increment after M4's story flow (it plugs into ADR-0010's clip port), and the M4 audio
   ADR assumes clips from recordings first? yes / other.

## Sources (checked 2026-12-17)
Thorsten-Voice model cards ([Piper-Thorsten-CC0](https://huggingface.co/Thorsten-Voice/Piper-Thorsten-CC0),
[Piper-Base](https://huggingface.co/Thorsten-Voice/Piper-Base), [Piper-Scratch](https://huggingface.co/Thorsten-Voice/Piper-Scratch),
[Coqui](https://huggingface.co/Thorsten-Voice/Coqui), [Kokoro](https://huggingface.co/Thorsten-Voice/Kokoro));
[rhasspy/piper-voices](https://huggingface.co/rhasspy/piper-voices) model cards (mls, ljspeech, thorsten);
[sherpa-onnx #3731](https://github.com/k2-fsa/sherpa-onnx/issues/3731) (espeak-ng removed, lexicon per model) and its
`scripts/piper/add_meta_data.py`; [voicegarden-lexicons](https://github.com/AACTools/voicegarden-lexicons) readme and
`lexicons.json` v0.7.0; gruut 0.5.0 and 2.4.0 readmes and the `gruut-lang-de` 2.0.1 package;
[Kyubyong/pron_dictionaries](https://github.com/Kyubyong/pron_dictionaries); MFA German dictionary v3.0.0;
[northlight-ai G2P](https://huggingface.co/northlight-ai/gpl-free-multilingual-g2p-onnx);
[apptor-tiny-tts](https://huggingface.co/apptor/apptor-tiny-tts) (`tinyvoca/g2p_de.py`);
DeepPhonemizer and OpenPhonemizer readmes; [Kokoro-82M](https://huggingface.co/hexgrad/Kokoro-82M) card;
[Supertonic 3](https://huggingface.co/Supertone/supertonic-3) card; Coqui TTS `.models.json` (idiap fork);
[CSS10](https://github.com/Kyubyong/css10); pricing pages of [RunPod](https://www.runpod.io/pricing),
[Modal](https://modal.com/pricing), [Lambda](https://lambda.com/pricing) and the Vast.ai offer API; Google Play
[size limits](https://support.google.com/googleplay/android-developer/answer/9859372) and
[Play Asset Delivery](https://developer.android.com/guide/playcore/asset-delivery); Apple's Background Assets
(WWDC25 session 325).
