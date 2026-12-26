---
type: Legal
title: "DSA trader details: what Apple and Google ask, where it shows, and the UK and Swiss counterparts (draft)"
description: "The EU Digital Services Act's trader rules (Art. 30, traceability of traders on online marketplaces) as the two stores apply them: Apple's trader status and details in App Store Connect (address or P.O. box, phone number, e-mail, shown on the EU product page), Google's developer account declaration and contact details in the Play Console; the Impressum (§ 5 DDG) beside them; the UK's E-Commerce Regulations reg. 6 and Switzerland's UWG Art. 3(1)(s) covered by the same Impressum. The owner's choices: a publishable address and phone number. Drafted without legal review."
tags: [legal, dsa, trader, impressum, app-store, google-play, uk, switzerland, draft, m5]
status: draft
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-25T18:00:00Z }
---

# DSA trader details (draft)
**Drafted without legal review** (owner, decision 7). Selling a subscription (later) and offering the app as part of a
sole trader's business makes the owner a **trader** in both stores; even the free beta is offered by the business that
will sell, so the owner declares trader status from the first EU release (*judgement*, [lawyer] if in doubt). Sources:
[the rules research](../evaluations/easy-ai-access-rules.md), "Duties towards the public" and "The target countries UK
and Switzerland".

## What the stores ask, and where it shows
| | Apple (App Store Connect → Business → compliance: Digital Services Act) | Google (Play Console → developer account) |
|---|---|---|
| Declaration | Trader or non-trader, per account; a trader can't distribute in the EU without the details | Trader or non-trader in the account's settings |
| Details | Address or P.O. box, phone number, e-mail address; Apple verifies the phone and e-mail | Legal name, address, phone number, e-mail address; verified with the account's identity check |
| Shown | On the app's product page in the EU storefronts | On the store listing's "About the developer" / contact section |
| Status of these facts | The fields *verified* 2026-12-20 (rules research); the wording of the help page *unverified* | *unverified* (memory; reread in the console) |

## What the project uses for them
| Field | Value | Source |
|---|---|---|
| Name | The owner's name as in the Gewerbe registration | `name`: the secret `IMPRESSUM_NAME` (placeholder in `assets/legal/impressum.json`) |
| Address | A postal address the owner is willing to publish: the own address or a business-address service (decision 4) | `street`, `postalCode`, `city`: the secrets `IMPRESSUM_STREET`, `IMPRESSUM_POSTAL_CODE`, `IMPRESSUM_CITY` |
| Phone | **Required by both stores** even if the Impressum leaves it out (§ 5 DDG asks only for a fast electronic contact; an e-mail suffices there) | `phone`: the secret `IMPRESSUM_PHONE` (left out: none shown): the owner decides whether the Impressum shows the same number |
| E-mail | `hello@kritzeltheater.app` (the support address in the app) | `email` |
| VAT ID | Once the owner has one (decision 5) | `vatId`: committed in `impressum.json` or the secret `IMPRESSUM_VAT_ID` |

`scripts/check_release_texts.py --strict` fails while any of these is still a placeholder (CI runs it as an error on a
release tag); the website's imprint and the app's "About and legal" read the same file. The repository is public, so
the private fields (name, street, postal code, city, phone) stay placeholders in the committed file, always; their values
come from the repository secrets in CI and from the git-ignored `assets/legal/impressum.local.json` locally, which every
reader merges over it (owner, 2026-12-26: option B; steps in `website/README.md`).

## The UK and Switzerland
- **UK:** no DSA, but the Electronic Commerce Regulations 2002, reg. 6(1): name, geographic address, e-mail, and a VAT
  number if the activity is subject to VAT. The Impressum in English (`website/en/imprint.html`, "About and legal")
  covers it. No store field beyond the EU's was found (*unverified*, not proven absent).
- **Switzerland:** UWG Art. 3(1)(s): clear identity, contact address and e-mail for online sales, plus the contract
  steps, error correction and order confirmation, which the stores' checkout provides. The German Impressum covers it.

## Owner steps
1. Choose the publishable address (own or a business-address service) and a phone number for the stores.
2. Set the repository secrets `IMPRESSUM_NAME`, `IMPRESSUM_STREET`, `IMPRESSUM_POSTAL_CODE`, `IMPRESSUM_CITY` and
   `IMPRESSUM_PHONE` (left out: no phone in the Impressum), fill the public fields of `assets/legal/impressum.json`, and
   for a store build write the git-ignored local file first (`scripts/write_impressum_local.py`; `website/README.md`).
3. Declare trader status and enter the details in App Store Connect and the Play Console before the first EU release
   (the beta's TestFlight and closed testing included, if the consoles ask).
