---
type: Plan
title: "M4 · Story spike · 4/4 · Clean German neural voice (research)"
description: "Follow-up of the neural-voice evaluation, needed before the M4 audio ADR: find and test a permissively licensed phonemizer for German and English (kids' invented names included), look for clean German and English voices and other open TTS engines with permissive code, weight and dataset licences, estimate the cost and effort of training Piper Thorsten from scratch on its CC0 data (estimate only, nothing booked), and weigh bundling against download on demand. Ends with a stop for the owner's decisions."
tags: [plan, theater, voice, tts, piper, phonemizer, licence, research, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-17T20:00:00Z }
contract_version: 3
plan_id: clean-german-voice
milestone: M4
batch: "Story spike"
revision: 1
mode: detailed
baseline: 9e7fde4
---
# M4 · Story spike · 4/4 · Clean German neural voice (research)

Ticket: none. TASKS.md, M4: "**First in M4**, before the audio ADR: Clean German neural voice (owner, 2026-12-10)".
Background: [neural-voice evaluation](../evaluations/neural-voice.md) (2026-12-10: runtime `sherpa_onnx` fine; blocked
by the missing permissive German phonemizer and by voices fine-tuned from the research-only "lessac" voice; owner: no
GPL exception for espeak-ng, no voices derived from lessac, Thorsten sounded better than the premium voices; lines as
audio clips, ADR-0010). Batch plan 4 of 4, run in parallel with plans 1–3 (owner, 2026-12-17). Mode **detailed**: licence questions decide the outcome, and the
training estimate touches money (estimate only).

## Outcome and scope
- **Outcome:** `docs/evaluations/clean-german-voice.md` (type Evaluation) answers, with evidence and listening samples
  (local, not committed): which phonemizer (if any) is permissive and good enough for German and English including
  invented names; which clean voices or engines exist now; what training Thorsten from scratch would cost and take;
  bundling vs download; a recommendation and the owner's decisions to make. The batch closes after the owner's answers.
- **Questions:**
  1. **Phonemizer:** candidates such as gruut (check its licence and its German lexicon's provenance), a small G2P model
     trained on a freely licensed lexicon (e.g. Wiktionary-derived data: check the licence chain; CC BY-SA would need
     attribution and share-alike for the data), DeepPhonemizer, OpenPhonemizer and others found; measured on the
     neural-voice evaluation's five lines plus a list of 30 invented kids' names and words (unknown words must never be
     dropped: a fallback spelling-to-sound path is required). Output format must match what the voice expects
     (espeak-style IPA for Piper voices: measure the mismatch).
  2. **Voices and engines:** clean German and English voices (Thorsten-Voice's own models, MLS-based, others), other
     open engines (e.g. Kokoro, Matcha-TTS, VITS/MMS, Coqui models, sherpa-onnx's other model families), each with the
     code, weight and dataset licence chain checked; F-Droid fit (prebuilt native libraries, model downloads).
  3. **Training Thorsten from scratch:** data size, hours of GPU time from published runs, cost on 2–3 rental options
     (hourly GPU, serverless), effort and risk; **estimate only, nothing booked or rented** (costs money: the owner
     approves an estimate first).
  4. **Bundling vs download on demand:** app size per voice and language; a download is network access outside
     `ai_access` and changes a hard rule (owner decision); F-Droid and App Store consequences.
- **Non-goals:** no app code, no new dependency in `pubspec.yaml`, no voice in the app; no paid service; nothing
  derived from lessac or built with espeak-ng shipped (espeak-ng may be used locally only to produce reference
  phonemes for comparison, as before).

## Repository and architecture
- Earlier spike tooling: local branch `spike/piper` (never pushed; `spike/piper/bench.py`, `tts_bench.c`); the
  evaluation's sections "Method", "Licences", "Size", "F-Droid", "Integration shape". ADR-0009 (on-device voices only),
  ADR-0010 (lines as audio clips). Licence allowlist: CLAUDE.md "Hard rules" and `scripts/check_licenses.sh`.

No diagram: research plan without code changes in the app.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| Where the experiments run | Python venv and downloads under `build/voice-spike/` in the worktree (gitignored), or the local branch `spike/piper`; nothing installed globally; scripts that matter are summarised in the evaluation, not committed as app code | Keeps the repo clean; the earlier spike did the same | repo |
| Downloads | Public model and package downloads (PyPI, Hugging Face, GitHub releases) are allowed for local measuring; each with its licence recorded before use | Needed to listen and measure; no account, no cost | — |
| Samples | Audio samples stay local (`build/voice-spike/samples/`); the owner listens on the Mac; the evaluation lists the files | Generated speech of invented lines is fine to keep, but binary churn in git is not needed | earlier evaluation |
| Licence rule | A candidate passes only if code, weights and training data are all within the allowlist (MIT, BSD, Apache-2.0, Zlib, ISC, MPL-2.0; CC0 / CC BY for data with attribution recorded); anything else is reported with what it would need (owner decision) | Hard rules | CLAUDE.md |
| End | **Stop for the owner** with the recommendation and the decisions (phonemizer choice, a voice path, training estimate go/no-go, bundling vs download); answers recorded in the evaluation, FIRST_DRAFT.md and TASKS.md (the audio ADR line updated) | Training and downloads touch money and hard rules | TASKS.md |

## Tasks
### T1 — Phonemizer candidates
- Licence check first, then the measurement of Question 1 with the earlier five lines and the names list.
- Check: a table per candidate (licence chain, unknown-word handling, German and English quality notes, speed).

### T2 — Voices and engines
- Question 2; listening samples for the top candidates in German and English, with one invented name per line.

### T3 — Training estimate and distribution
- Questions 3 and 4; costs with their sources and dates.

### T4 — Report, stop, close
- `docs/evaluations/clean-german-voice.md`, linked from `docs/evaluations/index.md` and from the neural-voice
  evaluation; stop for the owner; record the answers; TASKS.md and `docs/log.md`.
- Delivery (owner, 2026-12-17: this plan runs **in parallel** with plans 1–3, in its own worktree
  `../kritzel-theater-voice` from `origin/main`, branch `feat/clean-german-voice`): docs-only PR; `/code-review` medium
  is skipped if the diff has no code, record it. It shares `TASKS.md`, `docs/log.md` and `docs/evaluations/index.md`
  with the other plans: rebase on `origin/main` right before pushing and again before the merge if main moved. After
  its merge it adds its `Done` line on a short `docs/close-clean-german-voice` branch (docs-only PR, merged once green),
  unless it is the last of the batch to merge (after plan 5, personal-voice): then it closes the batch on `docs/close-story-spike` as CLAUDE.md
  describes, with the "Batches" line updated (the batch done; next: the architecture review of the batch, then
  planning the rest of M4).

## Verification
The OKF validator; the licence table complete for every candidate named; CI green (docs only). Owner acceptance:
listening to the samples and the decisions at the stop.

## Authority
Repository edits (docs) and local experiments under `build/voice-spike/` as listed; **agreed extension:** public
downloads of packages and models for local measuring, no account, no payment. VCS writes as the batch pipeline
describes. Blocking questions: none.

## Review
Revision 1 — submitted for approval with the batch.

Approved by the owner on 2026-12-17 (the batch of four; plan 4 in parallel; the paid story requests on the rest of the test key and public downloads for the voice research).

## Execution notes (nonbinding)
- 2026-12-17: worktree `../kritzel-theater-voice` on `feat/clean-german-voice` from `origin/main` 2f1355f (baseline 9e7fde4 + the batch's planning; nothing the plan relies on changed); no uncommitted changes before the first edit. Experiments in `build/voice-spike/` (gitignored by `build/`): Python 3.13 venv, downloads, scripts, results, samples.
- 2026-12-17: T1 done: licence chains checked (gruut's German lexicon is Wiktionary via Kyubyong/pron_dictionaries, CC BY-SA, no stress marks; voicegarden `de` the same; MFA German dictionary CC BY 4.0, sources undocumented, no stress; Epitran MIT rules; northlight G2P Apache-2.0 on BSD/Apache data, English only; DeepPhonemizer's German model withdrawn (403), trained on WikiPron; OpenPhonemizer English only, archived, espeak-made CC BY-SA data; apptor-g2p-de Apache-2.0 claimed, learned from espeak-ng readings). Measured against espeak-ng (local reference only) on the five lines and 30 invented names (`build/voice-spike/results/phon_bench.json`): no word dropped by any candidate; PER after a convention map: German 17–20 % (lines) / 29–30 % (names) for the clean ones, apptor 1.1 % / 2.6 %; English CMUdict + northlight 12.4 % / 17.2 %.
- 2026-12-17: T2 done: voices and engines checked (Thorsten-Voice published a CC0 Piper voice trained without lessac, 2026-11-24: `Piper-Thorsten-CC0`; MLS medium CC BY 4.0 from scratch; Coqui CSS10 German character VITS, BSD-3 + Apache/PD data; Coqui Thorsten VITS Apache-2.0 with gruut; Kokoro German fine-tunes need espeak-ng and a base trained partly on closed-TTS output; Supertonic 3 OpenRAIL-M; MMS and Phonon NC; Pocket TTS gated). 18 listening samples through sherpa-onnx 2.0.4 in `build/voice-spike/samples/` (+4 repeat renders in `samples-variance/`); sherpa-onnx can't read the CC0 voice's two-code-point tokens (aɪ, aʊ, ɔɪ): mapped to private-use code points. Whisper-small round trip as an intelligibility proxy is too noisy on five lines (same input 22–31 % WER), reported as such.
- 2026-12-17: T3 done: training estimate from Thorsten-Voice's published A40 runs (Scratch ≈ 103 h, Base ≈ 200–250 h, fine-tune ≈ 13 h) for four scenarios, priced with RunPod (A40 0.59 USD/h, page of 2026-12-11), Vast.ai (A40 0.50–0.54, live API), Lambda (A6000 1.09) and Modal (L40S 1.99); sizes measured (CC0 voice fp32 63.5 MB, int8 19.3 MB at RTF 0.18; naive fp16 export didn't load); Play base module limit 500 MB; store-hosted asset packs as a middle way. Evaluation page `docs/evaluations/clean-german-voice.md` written (T4 part 1).
- 2026-12-17: T4 part 2: evaluation linked from `docs/evaluations/index.md`, the neural-voice evaluation, `TASKS.md` (M4 line, decisions pending) and `docs/log.md`; OKF validator conformant (2 old warnings). `/code-review` skipped: the diff is docs only (no code). Stop for the owner after the PR is open.
- 2026-12-17: intent: rebase on `origin/main`, push `feat/clean-german-voice` to `origin`, open a docs-only PR to `main` (not merged before the owner's decisions).
- 2026-12-17: rebased on `origin/main` 32b9363 (one log conflict with the AI-scan architecture review entry: both kept), pushed `feat/clean-german-voice` (head ffb61d7), opened docs-only PR #92 (https://github.com/AlSherif/kritzel-theater/pull/92); runs: Platform 50046468016 (docs-only skip), CI 50046468109, CLA 50046468141. **Stopped for the owner** (plan T4): listen to the samples in `build/voice-spike/samples/` of this worktree, then answer the seven decisions in the evaluation; afterwards record the answers (evaluation, FIRST_DRAFT.md, TASKS.md audio-ADR line, log), rebase on `origin/main`, merge after CI is green, `Done` line on `docs/close-clean-german-voice` (or the batch close if last).
- 2026-12-17: owner's answers at the stop: German default Piper-Thorsten-CC0 + apptor-g2p-de (grey zone accepted), no training; decisions 4, 6, 7 taken as recommended (owner may revise); English "not very good", quick English check asked for. Recorded in the evaluation ("Owner's answers"), `FIRST_DRAFT.md` (voice decision), `TASKS.md` (M4 line, audio ADR line, new "Own neural voice" line) and `docs/log.md`.
- 2026-12-17: English check (public downloads only): rendered Piper `en_US-hifi_tts_92` and `en_GB-cori` (clean bases, CC BY 4.0), Kokoro v1.0 int8, Kitten mini 0.8 and Pocket TTS int8 through sherpa-onnx 2.0.4 (`build/voice-spike/scripts/en_samples.py`); Whisper WER 5–14 % against LJSpeech's 21–30 %; recommendation Piper hifi_tts_92. Found: rhasspy's `de_DE-thorsten-medium` was retrained from the clean rdh base on 2026-11-09 (sample renamed, apptor render added). "English options" section added; OKF validator conformant.
- 2026-12-17: intent: rebase on `origin/main` 326a5f6 (done), force-push `feat/clean-german-voice` (with d55a533's note), refresh PR #92's body; no merge before the owner has listened to the English samples.
- 2026-12-17: pushed (head 3f19b91, rebased on `origin/main` 326a5f6), PR #92 body refreshed; runs: CI 50051682425, Platform 50051682421 (in progress at handback), CLA 50051676037 success. Stopped for the owner: English default after listening (decision 5). This note is committed locally, not pushed.
- 2026-12-17: owner's final answers recorded (evaluation, `FIRST_DRAFT.md`, `TASKS.md`, `docs/log.md`): German default rhasspy Thorsten medium (rdh base) + apptor-g2p-de, English Piper `en_US-hifi_tts_92` + CMUdict + northlight; built first in the rest of M4 with recorded lines; in-app downloads without our own server (section "Distribution as in-app downloads": store-hosted asset packs recommended, F-Droid bundles). Intent: push `feat/clean-german-voice` and refresh PR #92's body.
- 2026-12-17: pushed (head a1b4e93 on `origin/main` 326a5f6), PR #92 body refreshed; runs at a1b4e93: Platform 50054018230 success (docs-only skip), CLA 50054014703 success, CI 50054018588 in progress. Then rebased on `origin/main` e3a0c3a (PR #93, plan 5 personal-voice; no conflicts) and force-pushed. Ready to merge once green (the coordinator merges); this plan then closes out on `docs/close-clean-german-voice` as T4 says.
- 2026-12-17: rebased on `origin/main` 71a0a31 (PR #94, plan 1): `docs/log.md` conflicts resolved keeping both sides (a duplicate of this plan's update entry left by the rebase removed); force-pushed, PR #92 body links refreshed.
- 2026-12-17: PR #92 merged by the coordinator once green (merge commit 3bba437; head 25fac7d, CI, Platform and CLA green); remote branch deleted on merge, local `feat/clean-german-voice` deleted (no difference from `origin/main`), remote refs pruned. Intent: push `docs/close-clean-german-voice` and open a docs-only PR with this `Done` line.
- Done: research delivered and merged (PR #92); the owner chose rhasspy Thorsten medium + apptor-g2p-de (German) and Piper `en_US-hifi_tts_92` + CMUdict + northlight (English), built first in the rest of M4 with recorded lines, offered as in-app downloads without our own server (to settle in that increment's plan). Not to be resumed.
