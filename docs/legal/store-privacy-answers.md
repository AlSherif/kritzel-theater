---
type: Legal
title: "Store privacy answers: App Store privacy labels and Play data safety (draft)"
description: "Draft answers for the App Store's privacy labels and Google Play's data-safety form, each with its reason, from what the app and the key service do as built (plans 1-7 of the batch 'Easy AI access & content safety'): the beta (invite codes only, purchases off) and the later public release with the subscription. Conservative: the AI requests' pictures and text are declared although processed only in real time. Drafted without legal review."
tags: [legal, privacy, app-store, google-play, data-safety, privacy-labels, draft, m5]
status: draft
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-25T18:00:00Z }
---

# Store privacy answers (draft)
**Drafted without legal review** (owner, decision 7). The owner fills the forms in App Store Connect and the Play
Console from this page (owner step). Facts from the code: the app keeps everything on the device; only `ai_access`
sends data off it ([architecture §8](../architecture/architecture.md)); the key service's data list is
[`docs/services/key-service.md`](../services/key-service.md), "What it stores, and what never" (D1 after migration
`0002_subscriptions.sql`); the published policy is `website/{de,en}/` (privacy).

## What leaves the device, by build
| Data | Own OpenRouter account (all builds) | Kritzel AI (store builds) |
|---|---|---|
| Cropped picture (paper area, a cut-out figure, a contact sheet of stage sets), re-encoded without EXIF/XMP | to OpenRouter under the **family's** contract; we receive nothing | to OpenRouter as **our** processor, with the install's key; deleted promptly (zero data retention, temporary output storage off) |
| Text (names, tags, ideas, own lines, a story to translate, the audience's rules, extra rules) | as above | as above |
| Install id (random UUID), install secret, invite code, attestation (App Attest / Play Integrity) | – | to the key service (Cloudflare); stored only as peppered HMAC hashes (the attestation: only a verified App Attest key id) |
| Store proof of purchase | – | to the key service, later (purchases off in the beta) |
| IP address | to OpenRouter (the family's contract) | to OpenRouter (its own controller for usage metadata) and to the key service (hashed, in memory, for the rate limit; never stored) |

The "own account" way is the family's own service relationship with OpenRouter: for the store forms it is still the
app sending data to a third party at the user's request, so it is declared the same way (Apple and Google ask about the
app, not about the contract).

## App Store: App Privacy
Apple's definition: data is "collected" when it is transmitted off the device so that the developer or its partners can
access it longer than needed to service the request in real time.

| Data type | Collected? | Linked to the user? | Tracking? | Purposes | Reason |
|---|---|---|---|---|---|
| **Photos or Videos** | **Yes** (conservative) | No | No | App Functionality | The cropped picture goes to OpenRouter and a model provider; processed in real time and deleted promptly, so "not collected" is arguable, but OpenRouter could keep output up to 48 hours unless switched off and the model provider is outside our control: declaring costs nothing |
| **Other User Content** | **Yes** (conservative) | No | No | App Functionality | The text of a request (names, ideas, lines); same reasoning |
| **Device ID** | Yes | No | No | App Functionality | The random install id (Kritzel AI), hashed at the service; not the advertising id. "Linked" is answered No: there is no account, name or e-mail it could be joined with |
| **Other Usage Data** | Yes | No | No | App Functionality | The key's usage reading and the allowance left (key service; OpenRouter's usage metadata per key) |
| **Purchase History** | Later: Yes | No | No | App Functionality | From the public release with the subscription: the hashed subscription id, period end, allowance. **Not in the beta** (`PURCHASES_MODE = "off"`) |
| Contact Info, Health, Financial Info, Location, Sensitive Info, Contacts, Browsing/Search History, Identifiers (User ID), Diagnostics, Audio | No | – | – | – | No analytics, no crash reporting, no location (GPS is stripped from pictures), no account. Audio: recordings stay on the device; the platform speech recognition is Apple's own service, switched on by a parent |

- **Tracking:** No (no data is linked with third-party data for advertising, no data broker, no IDFA).
- **Privacy policy URL:** `fastlane/metadata/ios/<locale>/privacy_url.txt`.
- **Age rating:** 4+ in a general category (Entertainment, or Education if the owner prefers; decision 2); not the Kids
  Category (rules research, question 6: drawings are a minor's personal information under 5.1.4 and go to a third
  party).
- **Beta (TestFlight):** the privacy labels are filled for the first App Store submission; TestFlight external testing
  needs the privacy policy URL and the beta description.

## Google Play: Data safety
Play's definitions: data handled by a **service provider** on the developer's behalf is not "shared"; data processed
**ephemerally** (only in memory, only to serve the request) may be marked so.

| Category → type | Collected | Shared | Ephemeral | Required or optional | Purposes | Reason |
|---|---|---|---|---|---|---|
| Photos and videos → **Photos** | Yes | No (OpenRouter is a service provider) | **Yes** | Optional | App functionality | Only when the family starts an AI feature, after consent; zero data retention |
| App activity → **Other user-generated content** | Yes | No | **Yes** | Optional | App functionality | The request's text |
| Device or other IDs → **Device or other IDs** | Yes | No | No | Optional | App functionality, Fraud prevention, security and compliance | The random install id for Kritzel AI (hashed at the service; caps per install); never the AAID, IMEI, MAC or similar |
| App activity → **Other actions** | Yes | No | No | Optional | App functionality | The key's usage reading and the allowance left |
| Financial info → **Purchase history** | Later: Yes | No | No | Optional | App functionality | Only with the subscription (not in the beta) |
| Location, Personal info, Messages, Audio, Health, Contacts, Calendar, Files, Web browsing, App info and performance | No | – | – | – | – | As for Apple |

- **Encrypted in transit:** Yes (HTTPS to OpenRouter and the key service).
- **Users can request deletion:** Yes, by e-mail to the support address (Impressum). Data on the device is deleted with
  the app; "Disconnect Kritzel AI" deletes the key at OpenRouter. **Open (owner question):** the service keeps an
  install's row (hashes, days, amounts) while the install may use Kritzel AI and has no delete route; the app doesn't
  show the install id, so a request can't be matched (Art. 11 GDPR). A follow-up in `TASKS.md` proposes a delete route
  and a retention period for key-less installs.
- **Account creation:** none, so Play's account-deletion URL requirement doesn't apply.
- **Families policy** (target audience including children, decision 2): no ads, no ad SDK; no AAID, IMEI, MAC, SSID,
  serial numbers or similar transmitted; Play Integrity is Google's own API; the AI-generated content policy asks for an
  in-app way to report offensive output: "Report this" (plan language-check). The store texts are written for parents
  (`scripts/check_store_texts.py` refuses "for kids").
- **The F-Droid build** sends nothing but the family's own OpenRouter requests; F-Droid's anti-features: none expected
  ("NonFreeNet" is for a non-free network service the app depends on: OpenRouter is optional, chosen by the family;
  owner to confirm with F-Droid's review).

## When the answers change
- The public release with the subscription: Purchase History (Apple) and Purchase history (Play) to Yes.
- The starter with App Attest / Play Integrity switched on: no change (the attestation's result isn't kept, only a
  verified App Attest key id, already covered by "Device ID").
- Online sharing (after the beta): new categories (stories, pictures on a server): a new review of this page.
