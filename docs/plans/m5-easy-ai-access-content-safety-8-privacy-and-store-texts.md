---
type: Plan
title: "M5 · Easy AI access & content safety · 8/8 · Privacy, legal pages, store texts and the website"
description: "Last plan of the batch, with its close-out. It pins what the texts promise: a test that every picture sent carries no EXIF, GPS or XMP. The target countries are the UK, Germany, Austria, Switzerland and Ireland (beta in Germany): T0 first checks the open UK and Swiss points of the rules research. Then the texts: an 'About and legal' page in the settings hub (Impressum, privacy summary, the allowance terms, support, source link); the static website stage 1 on GitHub Pages in German and English (what the app does, for families and parents; the privacy policy for the app and the key service; the Impressum; the terms for the monthly allowance; support), with no trackers, cookies or outside fonts; the store texts for families and parents with the audience settings explained, in the layout fastlane and F-Droid read; the drafted App Store privacy labels and Play data-safety answers; the record of processing; the consent texts finalised. Owner steps: the postal address, Pages and DNS. No lawyer (the owner accepted the risk). 0 USD."
tags: [plan, privacy, legal, impressum, website, store, texts, metadata, close-out, m5]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-21T18:00:00Z }
contract_version: 3
plan_id: privacy-and-store-texts
milestone: M5
batch: "Easy AI access & content safety"
revision: 2
mode: detailed
baseline: e2b967d
---
# M5 · Easy AI access & content safety · 8/8 · Privacy, legal pages, store texts and the website

Ticket: none. `TASKS.md`, M5, batch "Easy AI access & content safety", line 8. It replaces the lines "Website, stage 1"
and the metadata test ("Before the beta, small, no plan needed"), and the report's plan line 6. Inputs:
- the owner, 2026-12-21:
  - "we should write for families and parents to watch with their kids or something similar. Also mention the
    audience settings and who they are for";
  - "we should always make sure to clean the images we send from any extra metadata";
  - decision 7 (no lawyer, the risks accepted);
  - "We will do beta in germany", and, with the batch's approval: "Target countries: UK, germany, austria, switzerland,
    ireland. … Anyway let's aim for those and the see the effort and barriers etc.";
- the [rules research](../evaluations/easy-ai-access-rules.md): § 5 DDG Impressum, DSA trader details, Apple 2.3.8 and
  5.1.2(i), Art. 13 and 30 GDPR, § 356 BGB, "What Apple and Google cover", and "The target countries UK and
  Switzerland" (a first pass, its open points marked *unverified*);
- Q6 (a static site with the Impressum, privacy policy and credit terms; **the owner provides the address**) and Q7
  (the USt-IdNr), decided 2026-12-21 ("The rest as recommended").

Mode **detailed**: public legal texts, a new public website and the privacy claims a test must hold.

**When and where:** after plan 7 is merged (the texts describe everything the batch built); worktree
`../kritzel-theater-next`, branch `feat/privacy-and-store-texts`; the batch close-out follows on `docs/close-easy-ai-access`
(CLAUDE.md).

## Outcome and scope
- **Outcome:**
  0. **The UK and Switzerland checked (T0):** every *unverified* point of the rules research's section "The target
     countries UK and Switzerland" read in its primary source (UK GDPR Art. 27 and the ICO's guidance on
     representatives; the ICO Children's Code and its 15 standards; the Online Safety Act's scope (sections 3–4,
     Schedule 1) and Ofcom's guidance; the revFADP Art. 19 and the FDPIC's guidance; Swiss VAT liability of foreign
     suppliers of electronic services; Apple's Schedule 2 exhibits for the UK and Switzerland; the UK Electronic
     Commerce Regulations 2002 reg. 6, the Consumer Contracts Regulations 2013 and Switzerland's UWG Art. 3(1)(s)),
     each marked *verified* or left *unverified* with the reason, in that section; what needs the owner (a
     representative, Swiss VAT on Play) listed as owner steps.
  1. **Metadata test:** a unit test feeds a JPEG with EXIF (GPS, device model) and XMP through `straightenSync`
     (`drawings/scanning`), `aiImageSync` (`drawings/ai_scan`) and the contact sheet (`drawings/rendering`) and asserts
     the outputs carry no APP1 (EXIF) segment and no XMP packet. A gateway test asserts every `AiImage` sent comes from
     these encoders (a guard on `AiImage`'s constructors, or a check of the bytes in the gateway: the executor picks the
     simpler).
  2. **In the app:** the settings hub gains "About and legal" (`lib/app/about_screen.dart`, the "about screen (M5)" of
     architecture §5): the Impressum from `assets/legal/impressum.json`, a short privacy summary with the link to the
     full policy, the terms for the monthly allowance (store builds), the support address, the licences page (moved
     there) and the source link (AGPL § 13).
  3. **Website stage 1** (`website/`, plain HTML and CSS, German and English): the start page (what the app does in
     three steps, for parents to make and watch with their children, the privacy promise, the audience settings), the
     privacy policy, the Impressum, the allowance terms and support. It is built and published by
     `.github/workflows/pages.yml` (actions pinned by SHA), with no trackers, cookies, outside fonts or scripts.
  4. **Store texts** in the layout the tools read:
     - Play and F-Droid: `fastlane/metadata/android/{de-DE,en-US}/` (`title.txt`, `short_description.txt`,
       `full_description.txt`, `changelogs/`);
     - App Store: `fastlane/metadata/ios/{de-DE,en-US}/` (`name.txt`, `subtitle.txt`, `description.txt`, `keywords.txt`,
       `privacy_url.txt`, `support_url.txt`, `marketing_url.txt`);
     - written for families and parents, with a section on the audience settings and whom each is for (plan 2's
       labels).
  5. **Drafts for the owner's forms:** `docs/legal/store-privacy-answers.md` (App Store privacy labels and the Play
     data-safety form, each answer with its reason), `docs/legal/record-of-processing.md` (Art. 30: the app, Kritzel
     AI, the key service, the stores, OpenRouter, Cloudflare), `docs/legal/childrens-code.md` (the ICO's standards and
     how the app meets each), `docs/legal/dsa-trader-details.md` (what both stores ask and where).
  6. **Consent texts** for the own key and Kritzel AI, finalised against the policy (a new consent version only if
     their meaning changes).
- **Acceptance:**
  - the metadata test fails on a JPEG passed through unchanged and passes on the app's encoders;
  - the about page's widget tests at phone and tablet sizes (portrait and landscape);
  - `impressum.json` holds placeholders until the owner fills them, and a release check fails while a placeholder is
    left (`scripts/check_release_texts.py`, run in CI as a warning now, an error on release tags);
  - the website builds locally (`python3 -m http.server` over `website/`), has no outside requests (a test greps for
    `http` links outside the allowlist: the stores, the repository, OpenRouter's privacy page), and validates as HTML;
  - the store texts fit the stores' limits (title 30, subtitle 30, short description 80, description 4,000 characters;
    a script checks them);
  - no store text says "for kids" or implies children are the main audience (Apple 2.3.8; a word check in the script);
  - all gates.
- **Non-goals:**
  - no lawyer;
  - no submission to a store or F-Droid;
  - no screenshots or graphics (the design lines);
  - no website stage 2;
  - no DNS or Pages setting (owner steps);
  - no translation beyond German and English (the target countries' languages: German for Germany, Austria and
    Switzerland, English for the UK and Ireland);
  - no UK or Swiss representative appointed, no Swiss VAT registration (owner steps, if T0 finds them needed).

## Repository and architecture
- `drawings`' encoders named above (Question 6 of the rules research confirms they re-encode without metadata; this
  plan pins it). `lib/app/settings_screen.dart` (the hub). `docs/` is the OKF bundle; `website/` and `fastlane/` are new
  top-level folders for published texts, not code modules (`check_boundaries.py` doesn't read them; `check_spdx.py`
  skips them unless they hold scripts).
- **The privacy policy's content** (one text, de and en, the app and the key service), from the batch as built:
  - controller: the owner, address from the Impressum;
  - what stays on the device;
  - what goes to OpenRouter and when: the cropped paper area and text, with consent, `data_collection: deny`;
    OpenRouter as the processor for Kritzel AI, the family's own contract with an own key;
  - the key service: install id, attestation, invite code, purchase ledger; no IP addresses kept, Cloudflare as
    processor;
  - Apple and Google: purchases, App Attest, Play Integrity;
  - the platform speech recognition only by a parent's choice (ADR-0024);
  - no analytics, no accounts;
  - retention, the family's rights, the supervisory authority;
  - children: the parent consents, Art. 8 GDPR;
  - the UK: the UK GDPR, UK residents' rights, the ICO; the Children's Code's standards as a short table in
    `docs/legal/childrens-code.md` (draft, not public), the public policy saying how the app meets them in plain words;
  - Switzerland: the revFADP's information duties, the FDPIC; a representative only if T0 finds one needed.
- **The allowance terms:**
  - what the monthly allowance is (about 150 stories, no cash value, it lapses at the period's end);
  - what happens when the AI service changes;
  - refunds through the store;
  - the withdrawal right for digital content (the § 356 BGB wording for digital content, drafted), and the UK's
    cancellation wording for digital content (Consumer Contracts Regulations 2013) beside it;
  - cancelling in the store.

```mermaid
flowchart LR
  enc["drawings encoders (tested, no change)"] --> test["metadata test (new)"]
  imp[("assets/legal/impressum.json (new)")] --> about["About and legal page (new, lib/app)"]
  imp --> site["website/ (new) via pages.yml (new)"]
  texts["policy, terms, store texts (new)"] --> site
  texts --> fast["fastlane/metadata (new)"]
  texts --> drafts["docs/legal drafts (new)"]
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Audience of the texts | Parents and families ("for parents to make and watch with their children"), never "for kids"; the audience settings explained: Young children (default: gentle, the language check on), Older children and teens (more suspense, the language check on), Grown-ups (creative freedom, no language check), extra rules | The owner (decision 6); Apple 2.3.8 | owner |
| 2. Store category and rating | A general category (Entertainment, or Education if the owner prefers), rated 4+ (Apple) and "Everyone" with a target audience including children on Play (the Families policy applies; the draft answers it) | Decision 6 | owner |
| 3. Website hosting | GitHub Pages from `website/` through Actions | The website line (FIRST_DRAFT.md, "Website"): free, no new account | owner earlier |
| 4. Address | Placeholders the owner fills (the owner's own address or a business-address service); the release check blocks a store release while a placeholder is left | § 5 DDG and the DSA need a postal address; the owner provides it (Q6) | Q6 |
| 5. USt-IdNr | The Impressum shows it once the owner has it (Q7: get it when opening the accounts, for the reverse charge on OpenRouter and Cloudflare) | § 5 DDG names it if one exists | Q7 |
| 6. No lawyer | The texts are drafted from the research, marked "drafted without legal review" in `docs/legal/` (not on the public pages) | The owner accepted the risk (decision 7) | owner |
| 7. Countries | Beta: Germany; target countries the UK, Germany, Austria, Switzerland and Ireland: German texts for DE, AT and CH, English for the UK and IE; more English-speaking countries possible later; US out of scope (no COPPA section) | The owner, 2026-12-21 (replaces DE, AT, LU, BE, IE, MT) | owner |
| 8. UK and Swiss research | A first pass done in planning (the rules research's new section); T0 verifies the open points before any text is written | The owner: "see the effort and barriers"; the texts must rest on checked sources | owner |

## Tasks
### T0 — The UK and Switzerland checked
- Outcome item 0, in `docs/evaluations/easy-ai-access-rules.md` (the section's table updated, sources listed); a note
  in the execution notes of what changes the texts; owner steps (a representative, Swiss VAT on Play, the store
  countries) into `TASKS.md`'s "Owner steps before the beta" line.
- Check: every row of the section marked *verified* or *unverified* with a reason; OKF validator.

### T1 — The metadata test
- `test/features/drawings/metadata_stripping_test.dart` (a JPEG fixture with EXIF GPS, device model and XMP made in the
  test), the gateway guard.
- Check: `flutter test test/features/drawings/metadata_stripping_test.dart`.

### T2 — About and legal in the app
- `about_screen.dart`, `assets/legal/impressum.json` (placeholders), the hub's entry, ARB de and en, the licences page
  moved under it.
- Check: widget tests at phone and tablet sizes (portrait and landscape); the settings integration test updated.

### T3 — Website stage 1
- `website/{de,en}/…` pages, a tiny shared stylesheet, `pages.yml`, the link test, `website/README.md` (the owner's
  steps: enable Pages, DNS records for `kritzeltheater.app`, the redirect domains later).
- Check: the link test; an HTML validation (the W3C validator's local jar only if present, else a Python
  `html.parser` structural check).

### T4 — Store texts and drafts
- `fastlane/metadata/**`, `scripts/check_store_texts.py` (limits, the "for kids" check), `docs/legal/*.md` (OKF
  frontmatter; type per the bundle's conventions), the consent texts reviewed (ARB).
- Check: the script; OKF validator.

### T5 — Release check, docs, close-out
- `scripts/check_release_texts.py` in `ci.yml` (warning now).
- Docs: architecture §3 (the website as a published artifact, if the context shows it) and §8 (privacy concept: the
  pinned stripping), `docs/index.md` (links to `docs/legal/`), `TASKS.md` (the batch's lines ticked, the owner's
  pending checks collected), `docs/log.md`.
- Batch close-out per CLAUDE.md (the last plan): after the merge, a `docs/close-easy-ai-access` branch with the
  `Done` line, `CLAUDE.md`'s batch status, the architecture review line for this batch in `TASKS.md`; pushed, a
  docs-only PR, merged once green.
- Check: OKF validator (2 known warnings); boundary check 0.

## Verification
All gates of CLAUDE.md "Build & test"; the new scripts in `checks`; the Android device tests in CI (the settings
flow). Deferred (owner): the address and USt-IdNr in `impressum.json`, enabling Pages and the DNS records, reading the
texts, filling the stores' forms from the drafts.

## Authority
Repository edits in `test/**`, `lib/features/ai_access/**` (the guard), `lib/app/**`, `assets/legal/**` (new),
`lib/core/l10n/*.arb`, `website/**` (new), `fastlane/**` (new), `scripts/**`, `.github/**`, `docs/**`, `CLAUDE.md`,
`TASKS.md`, `integration_test/**`. No new dependency. No DNS, Pages or store setting (owner). VCS writes as the batch
pipeline and the close-out describe. Blocking questions: none.

## Review
Revision 1: self-review and an `isaqb-software-architect` check in planning mode (2026-12-21: published texts as
folders outside the modules; the privacy claims pinned by a test). Submitted with the batch for the owner's approval.

Revision 2 (2026-12-21): **approved by the owner** with the batch on PR #163, in these words:

> "Target countries: UK, germany, austria, switzerland, ireland. I think the other countries don'T have a big enough
> audience in those languages, although we could push neglish to more countries. Anyway let's aim for those and the see
> the effort and barriers etc.
> Language check: the check should first run on the prompt or rather on the data package that is sent to AI before it
> is sent (block the request and propose a solution based on where the bad language was found). only after that we
> send and check the response
> scanning pictures: I think we can postpone it and only execute it when trying to upload or export. But it'S okay to
> have a spike to assess the option to use a local model and the effectiveness and decide afterwards.
> check if ios and android offer anything in that regard.
> The rest as recommended."

"The rest as recommended" settles the open points: the licence exception for Google's Play Integrity and
Play Billing libraries in the `play` flavour only; decision 11 (free models only with an own key, through the
setting; none on Kritzel AI keys); the parent gate as a maths question in words; the allowance shown as "about 150
stories a month"; Q1–Q8 as recommended (Q3 replaced by the image answer). The image check left the batch (it runs
only on export or upload, planned after its spike), so the batch has 8 plans and the privacy plan is now plan 8.
This revision: the target countries (UK, DE, AT, CH, IE; German for DE, AT, CH, English for the UK and IE) replace the EU list; a new first task T0 verifies the UK and Swiss points of the rules research's new section (the first pass was done in planning); the policy and the allowance terms gain UK and Swiss parts; a Children's Code table; it now follows plan 7.

## Execution notes (nonbinding)
- Start 2026-12-25 on `feat/privacy-and-store-texts` (from main `f395c9c6` with plan 7's three closing notes commits,
  kept); no uncommitted changes before the first edit. Planning baseline `e2b967d` predates the history rewrite; re-read
  on `f395c9c6`: the key service (migrations 0001 and 0002, Disconnect with held credit, the daily clean-up, starter off,
  `PURCHASES_MODE = "off"`), the parts `kritzel_ai` and `purchases`, the audiences' preambles ("don't soften" for teens
  and grown-ups, `d3d30c08`) and the library switch off by default (`933ee443`). The texts describe these. Commits follow
  CLAUDE.md (no `Co-Authored-By`, no `Claude-Session`); the PR is not merged by this session; the batch close-out is the
  coordinator's (launch message), so T5's close-out part is left out here.
- T0 done: the section "The target countries UK and Switzerland" of `docs/evaluations/easy-ai-access-rules.md` checked in
  the primary sources (web reads only, 0 USD; ICO and some Ofcom pages refuse automated reads, those rows stay
  *unverified* with that reason). What changes the texts: (1) a UK representative is likely needed once the UK store
  offers Kritzel AI (Art. 27(2)(a) needs occasional processing; changed from "likely exempt"): an owner question, no
  representative named in the policy; (2) no Swiss representative for now (Art. 14 needs large scale); the policy covers
  Art. 19 revFADP and names the FDPIC; (3) OpenRouter's DPA (2026-12-02) and Cloudflare's (6.4) carry the EU SCCs, the
  UK Addendum and Swiss amendments, Cloudflare is DPF-certified: the policy names the USA and these safeguards; OpenRouter
  is a controller of its own for request metadata (IP address, timestamps, model, tokens) and may keep outputs 48 hours
  unless turned off (owner step); (4) Apple remits UK and Swiss VAT, Google not the Swiss (only from CHF 100,000 of
  worldwide turnover); (5) reg. 37 CCR 2013 gives the UK cancellation wording. Owner steps added to `TASKS.md`.
- T1 done: `test/features/drawings/metadata_stripping_test.dart` (a JPEG with an EXIF block, device model and GPS, and an
  XMP packet, made in the test by `test/support/metadata_jpeg.dart`, through `straightenSync`, `aiImageSync` (scaled,
  not scaled, on white) and `contactSheetSync`: no metadata segment, no `Exif` or XMP signature, no model or tool string
  anywhere; the unchanged photo fails the same check). Decision: the gateway guard is a check of the bytes
  (`gateway/domain/image_metadata.dart`, JPEG segments before the image data and PNG chunks, never the pixels) in
  `checkRequestLimits`, which refuses an image with EXIF, XMP or IPTC as a consumer bug before anything is sent: simpler
  than a guard on `AiImage`'s constructors (five consumers build them in their `data/`) and it also covers a future
  consumer. Tests: `image_metadata_test.dart`, two new cases in `consent_policy_test.dart`; `ai_access` and architecture
  tests 550 passed, analyze clean.
- T3 done: `website/` (start page, privacy policy, allowance terms, help, imprint in `de/` and `en/`, a bilingual
  `index.html`, `style.css` with system fonts, `README.md` with the owner's steps), `scripts/build_website.py` (fills the
  imprint's fields from `assets/legal/impressum.json`, the app's source too; `--self-test`), `scripts/check_website.py`
  (well-formed pages, `lang`, charset, viewport, title, balanced tags, both languages, site links exist, no script,
  iframe, handler, inline style or outside resource; `--self-test`), `.github/workflows/pages.yml` (builds and checks
  on every change; deploys from `main` only when the owner has enabled Pages and set `PAGES_ENABLED`, after
  `check_release_texts.py --strict`; actions pinned by SHA: upload-pages-artifact v5.0.1, deploy-pages v5.0.1).
  Decisions: the HTML check is the Python structural check (no W3C validator jar on this machine); outside **links**
  (navigations, not requests) may go beyond the plan's allowlist to the stores' refund help and GitHub's privacy
  statement, which the terms and the policy cite; outside **resources** stay forbidden; the policy names the supervisory
  authority through a new Impressum field `supervisoryAuthority` (the owner's state decides it) and a UK representative
  only once `ukRepresentative` is set (T0); `website/**` and `fastlane/**` count as "not the app" in
  `classify_changes.sh` (self-test cases added), so a text-only PR skips the device jobs. The policy states that
  OpenRouter's temporary output storage is off: an owner step before publishing (README, TASKS.md).
- T2 done: `lib/app/about_screen.dart` ("About and legal": the Impressum, the privacy summary with the link to the
  policy, the allowance terms in store builds, help and contact, the source code, the licences page moved here from the
  hub), `lib/app/impressum.dart` (`Impressum`, `impressumProvider` from `assets/legal/impressum.json` with `<<…>>`
  placeholders), the hub's entry `settingsAbout` (last, where the licences were), 28 strings in en and de (the licences'
  now unused hint removed); tests `test/app/about_screen_test.dart` (phone and tablet, portrait and landscape, en and
  de; every link's address; the F-Droid build without terms; the real asset; the asset's e-mail equals
  `supportAddress`; every linked page exists in `website/`) and `settings_screen_test.dart`; new
  `integration_test/about_test.dart` (hub → about → licences on a device). Decisions: `storeBuildProvider` in
  `lib/app/store_build.dart`, wired by `appOverrides` (the about page needs to know the build, nothing else did); links
  open outside the app through `url_launcher` (already a dependency; opening a page sends nothing) behind
  `openExternalProvider` for tests; the app version is not shown (no package-info dependency). `flutter test test/app`
  162 passed, analyze clean.
- T4 done: `fastlane/metadata/android/{de-DE,en-US}/` (title, short and full description, `changelogs/1.txt`) and
  `fastlane/metadata/ios/{de-DE,en-US}/` (name, subtitle, description, keywords, the three URLs, release notes), for
  parents with a section per audience (plan 2's labels and rules) and the beta's invite codes; `scripts/check_store_texts.py`
  (limits as characters, both locales, the URLs are existing `kritzeltheater.app` pages of the right language, the
  "for kids" / "für Kinder" / "Kinder-App" check; `--self-test`); `docs/legal/` (index, store privacy answers,
  record of processing, Children's Code, DSA trader details; `type: Legal`, "drafted without legal review"). The
  consent texts reviewed: `aiConsentWhat` now names the cut-out figure, ideas and story lines (the slots plans 1–7
  send), `kritzelAiConsentWho` what the key service gets, `kritzelAiConsentCost` "nothing more" (a subscription may be
  paid later), `kritzelAiInviteHint` says the beta needs a code (the starter is off), and a new line `aiConsentPolicy`
  points to the policy. Decisions: no new consent version (the texts now describe flows that already existed, Kritzel
  AI has reached no user yet, and the own key's meaning is unchanged); `release_notes.txt` and the Android changelog
  added (the beta's first build); the Play "Ephemeral" answer for pictures and text, Apple's "collected" answered yes
  (conservative, reasons on the page); a store phone number is required even if the Impressum omits it (owner step).
  `check_store_texts.py` 0 problems; OKF validator conformant.
- T5 done: `scripts/check_release_texts.py` (the Impressum's and store texts' `<<…>>` placeholders: a warning, as a
  GitHub annotation, by default; `--strict` fails; `--self-test`); `ci.yml` `checks` runs the website, store text and
  release text checks with their self-tests, strict on a release tag (`push.tags: ['v*']` added, so a tag runs `CI`).
  Docs: architecture §3 (the website as our published artifact, a context arrow and row), §5 (the shell's "About and
  legal"; the hub's list), §8 (pictures carry no metadata; the legal texts follow the flows); `docs/modules/ai_access.md`
  (the gateway's metadata refusal), `docs/modules/audio.md` (the licences' new place), `docs/index.md` (legal drafts),
  `docs/log.md`, `CLAUDE.md` "Build & test" (the three scripts), `TASKS.md` (plan line, metadata line and website stage
  1 ticked; the owner's reading, the key-less install retention and delete route as an owner question, a child-friendly
  line and the store category as follow-ups; the Impressum's fields, `PAGES_ENABLED`, the stores' forms from the
  drafts and the mailbox provider's DPA in the owner steps); the policy and record name Cloudflare Email Routing for
  the support address (`TASKS.md` M0). No close-out branch (the coordinator's step).
- Local gates: `dart format` 0 changed; `flutter analyze` no issues; full `flutter test` 4,595 passed, 29 skipped, 1
  failed (the developer build guard's asset list lacked `assets/legal/impressum.json`; added, the file passes);
  `build_runner` no diff; `check_boundaries.py` 0 violations (+ self-test); `check_spdx.py` 0; `check_licenses.sh`
  allowlisted only; the website, store text and release text checks with self-tests; `test_classify_changes.sh`
  passed; OKF validator conformant (3 known warnings). `/code-review` medium on `origin/main...HEAD`: no findings.
  Not run locally: the integration tests on a device (CI's Android jobs run `about_test.dart`; no native change, so
  no local iOS run). Intent: push the branch and open the PR.
- Pushed `feat/privacy-and-store-texts` (head eb9c6d0f) and opened PR #211
  (https://github.com/AlSherif/kritzel-theater/pull/211). Runs: CI 51843194214, Platform 51843194293, Pages
  51843194331, CLA 51843194276. Handed back to the coordinator to watch CI; not merged.
- Done: merged as PR #211 (merge commit 9867ce4f) on 2026-12-25 by the coordinator; CI and Platform green at eb9c6d0f; 0 USD. Batch "Easy AI access & content safety" closed on `docs/close-easy-ai-access-content-safety`. Not to be resumed.
