---
type: Legal
title: "ICO Children's Code: the 15 standards and how Kritzel-Theater meets each (draft)"
description: "The UK Age Appropriate Design Code's 15 standards (DPA 2018 s. 123) against the app as built: best interests, DPIA, age-appropriate application, transparency, detrimental use, policies and community standards, default settings, data minimisation, data sharing, geolocation, parental controls, profiling, nudge techniques, connected toys and devices, online tools. Most are met by design (no account, no analytics, everything on the device, consent behind a parent gate, the kids' audience by default); open: the written DPIA before the UK store offers Kritzel AI, and the UK representative question. Drafted without legal review."
tags: [legal, privacy, uk, ico, childrens-code, age-appropriate-design-code, dpia, draft, m5]
status: draft
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-25T18:00:00Z }
---

# ICO Children's Code (draft)
**Drafted without legal review** (owner, decision 7). The code covers information society services likely to be
accessed by children that process personal data under the UK GDPR (DPA 2018 s. 123). Kritzel-Theater is made for
parents to use with their children, so it is "likely to be accessed by children" in the UK once offered there; its
processing under the UK GDPR is small (Kritzel AI's requests and the key service; [record of
processing](record-of-processing.md)). The standards' names follow the code's list as summarised in
[the rules research](../evaluations/easy-ai-access-rules.md), "The target countries UK and Switzerland" (the ICO's own
pages refused automated reads on 2026-12-25, so the wording of each standard is to be reread by the owner on
ico.org.uk before the UK release).

| # | Standard | How the app meets it | Status |
|---|---|---|---|
| 1 | Best interests of the child | The app exists for a parent and a child to make something together; no engagement metrics, no ads, no data sold or shared for anyone's benefit but the family's request; stories are gentle by default (the default audience "For kids": the wording rules and the word check the app has had for young children), and a simpler, stricter choice exists for the little ones | Met by design |
| 2 | Data protection impact assessments | Not written yet. The processing (cropped pictures and story text to OpenRouter, the key service's hashes) is small, but the code expects a DPIA for a service likely accessed by children | **Open: owner step before the UK store offers Kritzel AI** (`TASKS.md`) |
| 3 | Age-appropriate application | One experience for all ages, with no age asked or stored: the default "For kids" applies the wording rules and the word check for young children to everyone; behind the parent gate ("Who are the stories for?") the grown-up chooses the simpler and stricter "For the little ones" (which also softens thunderstorms and darkness on the stage) or an older audience. The default is no longer the strictest of the choices (plan story-audiences, the owner, 2026-12-27) | Met |
| 4 | Transparency | The consent dialog says in plain words what is sent, to whom, when, what it costs and how to withdraw; "About and legal" summarises the policy in four lines; the full policy is on the website in German and English. Not yet: a child-friendly version of the summary (the app is operated by the parent, who reads it) | Met for parents; a child-friendly line is a nice-to-have |
| 5 | Detrimental use of data | No data is used for anything but the requested feature; no streaks, rewards, timers or autoplay of new content to keep a child in the app | Met |
| 6 | Policies and community standards | The published policy and terms describe what the app really does (this batch's texts, checked against the code); "Report this" on AI output (plan language-check) | Met |
| 7 | Default settings | Everything off the device is off by default: the AI needs a grown-up's consent per provider; the platform speech recognition is off; "The AI may add more from the library" is off; the audience is "For kids" (the young children's wording rules); the word check is on; its stories play on the normal stage (the soft lightning and the gentle variants are for "For the little ones" only) | Met |
| 8 | Data minimisation | Only the paper area of a photo or a cut-out figure goes to the AI, re-encoded without metadata (pinned by `metadata_stripping_test.dart`, refused by the gateway otherwise); the key service stores hashes, days and amounts, no IP, bodies or user agents | Met |
| 9 | Data sharing | Only with OpenRouter and the model providers it routes to, with `data_collection: deny` (zero data retention) and, for Kritzel AI, as the project's processor; never for advertising or with data brokers | Met |
| 10 | Geolocation | No location access at all; GPS in a photo is stripped before anything leaves the device | Met |
| 11 | Parental controls | The parent gate guards settings, the AI, costs, sharing and deleting; there is no monitoring of the child's activity or location, so no "you are being monitored" sign is needed | Met |
| 12 | Profiling | None: no profiles, no recommendations, no analytics; the audience setting is a content filter the grown-up picks, not an inferred profile | Met |
| 13 | Nudge techniques | No nudges to turn privacy off or to buy: the consent dialog's "Not now" is as big as "Agree"; the beta has no purchases; the subscription, once offered, sits behind the parent gate | Met (recheck the purchase flow before the public release) |
| 14 | Connected toys and devices | Not a connected toy; the app runs on the family's phone or tablet | Not applicable |
| 15 | Online tools | Rights requests by e-mail to the support address (Impressum, "About and legal"); deleting the app deletes all its data; "Disconnect Kritzel AI" deletes the key at OpenRouter. Open: the key service can't yet match an install to a request (the app doesn't show the install id) | **Partly open** (follow-up in `TASKS.md`: a delete route and showing the install number) |

## What changes this page
- Online sharing (after the beta): standards 5, 6, 9 and 13 again, and the Online Safety Act (user-to-user content).
- The subscription: standard 13 (the purchase flow) and the DPIA.
- A UK representative, once the owner decides (UK GDPR Art. 27): named in the policy (`ukRepresentative` in
  `assets/legal/impressum.json`).
