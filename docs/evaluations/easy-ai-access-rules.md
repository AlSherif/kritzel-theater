---
type: Evaluation
title: "Easy AI access: vendor rules, German business rules and the Kids question"
description: "The follow-up research to the easy AI access spike (plan easy-ai-access-rules-spike, 2026-12-21, 0 USD, desk research in public sources, no accounts, no vendor contact, no legal or tax advice). Vendor questions V1–V8: Google Play's EEA fees answered (subscriptions 10 % + 5 %, one-time products 20 % + 5 % for new installs); OpenRouter's management API names 'unique API keys for each customer instance' as a use case and its DPA knows 'End Customers', but terms 7.4 still need its answer; OpenRouter has no end-user billing (OAuth PKCE bills the user's own account; the user field and external users only track); Apple allows credits inside subscriptions, lapsing monthly credits are Apple's to answer. Question 6: Apple 5.1.4 lists 'drawings' as personal information from a minor and 1.3 bars sending it to third parties, so no Kids Category; a drawing without metadata is usually not personal data under the GDPR, but a written name, a face or a hand in the crop can make it so, and the request carries an IP address and a per-install key anyway; the app already re-encodes every image it sends, no test pins it. Question 8: selling credits or a subscription is a Gewerbe (register at the Gewerbeamt, about 15–65 EUR), the 'Ich-AG' ended in 2006 and its successor needs unemployment benefit; the Kleinunternehmer rule (25,000 / 100,000 EUR since 2025) fits, but reverse charge on foreign services still applies; Apple and Google collect and remit the EU VAT, take payments, refunds and subscription management; the owner keeps registration, tax, Impressum, DSA trader details, privacy texts, the credit ledger and support. Checklist in order, vendor message drafts and updated recommendations for decisions 5–8. Added the same day for the owner's target countries: a first pass on the UK (UK GDPR, the ICO Children's Code, the Online Safety Act only with online sharing) and Switzerland (revFADP, Swiss VAT on Google Play is the developer's); checked in the primary sources on 2026-12-25 (plan privacy-and-store-texts, T0): a UK representative is likely needed once the UK store offers Kritzel AI (changed from likely exempt), Swiss VAT on Play matters only above CHF 100,000 of worldwide turnover, Apple remits the UK and Swiss VAT, OpenRouter's and Cloudflare's DPAs carry the EU, UK and Swiss transfer clauses."
tags: [evaluation, ai-access, openrouter, monetisation, privacy, kids, coppa, gdpr, business, germany, tax, research, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-21T14:00:00Z }
---

# Easy AI access: vendor rules, German business rules and the Kids question
Status: researched 2026-12-21 with plan [easy-ai-access-rules-spike](../plans/m4-single-easy-ai-access-rules-spike.md),
0 USD, no account, no login, no key, no message to a vendor. It follows [easy AI access](easy-ai-access.md) and answers
the owner's questions of 2026-12-21 on decisions 3, 6 and 8 (FIRST_DRAFT.md, "Easy AI access: the owner's answers").
Every fact is marked *verified* (read in the primary source on 2026-12-21, linked) or *unverified* (a secondary source,
a search snippet, memory or a judgement). **This is research, not legal or tax advice.** The points a Steuerberater
(tax adviser) or a lawyer must confirm are marked **[StB]** and **[lawyer]**.

## In short
- **Kids Category: no.** Apple's own rule 5.1.4 lists "drawings" next to photos and names as personal information from
  a minor, and rule 1.3 says Kids Category apps "may not send personally identifiable information or device information
  to third parties". Every AI path sends the drawing to a third party (OpenRouter and its model provider). Cleaning the
  metadata is right and the app already does it, but it doesn't change Apple's list. The app can still be rated 4+ in a
  general category, with the parent gate and the consent it has.
- **Is a drawing personal data?** Usually not on its own under the GDPR, once the metadata is gone: a drawing of a
  dragon doesn't tell who drew it. It becomes personal data when it shows who the child is: a written name, a
  recognisable face or hand in the photo's crop, a school or address. And the request around it always carries some:
  the device's IP address, and with "Kritzel AI" a per-install key. So the app keeps treating every AI request as
  personal data (consent, `data_collection: deny`, a DPA). That costs nothing extra: it already works that way.
- **Germany: yes, you need a business registration (Gewerbe), and the "Ich-AG" no longer exists.** Selling credits or
  a subscription is trading, not a freelance profession; register at your town's Gewerbeamt (about 15–65 EUR, often
  online), then the tax office's questionnaire in ELSTER. The "Ich-AG" was a start-up grant for the unemployed that
  ended in 2006; its successor (Gründungszuschuss) is only for people on unemployment benefit. As a side business next
  to your job: check your employment contract and tell your employer.
- **Small-business VAT rule (Kleinunternehmer):** no German VAT on your own sales up to 25,000 EUR last year and
  100,000 EUR this year (since 2025). Apple and Google collect and pay the VAT on the families' purchases anyway. One
  trap: as a Kleinunternehmer you still owe German VAT on services you buy from abroad (OpenRouter, Cloudflare) and
  must declare it. Your tax adviser sets this up.
- **What the stores cover:** taking the money, charging and paying the VAT in the EU, the receipts to the families,
  refunds, subscription management (cancel, renew), price tiers and currencies. **What is left for us:** your
  registration, taxes and bookkeeping, the agreements and bank and tax forms in both stores, your public trader address
  and Impressum, the privacy policy and store privacy answers, terms for credits, and in the app and the key service:
  checking each purchase, the credit ledger, restoring purchases, handling refunds, and a support contact.
- **Subscription first** still looks best: Google takes 15 % on subscriptions but 25 % on one-time credit packs (new
  EEA rules since June 2026), Apple 15 % on both with its Small Business Program. Whether a monthly allowance may lapse
  at the end of the month is Apple's to answer (V7).
- **Vendors:** Google's fee question is answered. OpenRouter and Apple must answer the rest; three short messages are
  drafted below for you to send.

## What you have to do, in order
Who: **You** = the owner; **Stores** = Apple and Google; **App/service** = the app and the key service (the
implementation batch). Costs are rough and *unverified* unless a row says otherwise.

| # | Step | Who | When | Rough cost | Confirm with |
|---|---|---|---|---|---|
| 1 | Read your employment contract's side-job clause; tell your employer (in writing, ask for consent if the clause or a possible competition asks for it); check that the app's code is yours (no work time or work equipment, no overlap with your employer's business) | You | Now, before any sale | 0 | [lawyer] if the clause is unclear |
| 2 | Send the three vendor messages (V1–V8) | You | Now | 0 | – |
| 3 | Ask a Steuerberater: Gewerbe, Kleinunternehmer, reverse charge on OpenRouter and Cloudflare, store payouts, EÜR | You | Before registering | first meeting about 100–300 EUR *(unverified)* | [StB] |
| 4 | Gewerbeanmeldung at the Gewerbeamt of your place of business (online in many towns) | You | Before the first sale (§ 14 GewO: "at the same time" as you start) | about 15–65 EUR (by town) | Gewerbeamt |
| 5 | "Fragebogen zur steuerlichen Erfassung" in ELSTER (choose Kleinunternehmer or not), get the Steuernummer; apply for a USt-IdNr at the BZSt if the adviser says you need one | You | Within a month of starting *(unverified)* | 0 | [StB] |
| 6 | IHK membership comes automatically with the Gewerbe; no fee in the first two years for a new founder up to 25,000 EUR profit, and none while the profit stays at or under 5,200 EUR | You | Automatic | 0 at this size | IHK |
| 7 | A business address and phone you are willing to publish (DSA trader details in both stores, Impressum) | You | Before the stores' paid agreements | 0 (own address) or a business address service | [lawyer] |
| 8 | Apple Developer Program (individual) and Google Play developer account (personal); for Play a closed test with at least 12 testers for 14 days before production | You | Before the beta's store builds | Apple 99 USD a year, Google 25 USD once *(unverified)* | – |
| 9 | Paid Applications Agreement (Apple) and payments profile (Google): bank account, tax forms (for Apple a W-8BEN as a non-US individual *(unverified)*), DSA trader status | You | Before the first purchase product | 0 | [StB] for the forms |
| 10 | OpenRouter **organisation** account (the DPA covers organisation accounts), management key, guardrail, prepaid balance; Cloudflare account; a Google Cloud project for Play's purchase checks | You | Before the beta (decisions 4 and 9) | balance about 20 USD | – |
| 11 | Privacy policy, Impressum, terms for credits or the subscription, consent text, record of processing, store privacy labels and data-safety answers | You with the app's texts; lawyer checks | Before the public release (beta: privacy policy and Impressum first) | lawyer: a few hundred to about 1,500 EUR *(unverified)* | [lawyer] |
| 12 | Purchase products in App Store Connect and Play Console (subscription, later packs), price tiers | You | Before the public release | 0 | – |
| 13 | Payments, VAT on the families' purchases, receipts to families, refunds, subscription renewals and cancellation | **Stores** | Always | their fee (15 % Apple; 15 % or 25 % Google) | – |
| 14 | Verify each purchase (Apple's signed transactions, Play Developer API), keep the ledger, raise and lower the key's limit, handle refunds and renewals from the stores' notifications | **App/service** | Implementation batch | Cloudflare about 5 USD a month | – |
| 15 | Restore purchases, show credits left, the parent gate before buying, a support contact in the app and the store listing, a way to report AI output | **App/service** | Implementation batch | 0 | – |
| 16 | Bookkeeping (EÜR), income tax return with Anlage G and EÜR, VAT returns as the adviser says, keep the stores' payout reports | You (with the adviser) | Yearly (VAT as the tax office sets) | adviser about 300–1,000 EUR a year at this size *(unverified)* | [StB] |

## Vendor questions V1–V8
| # | Question | Status | What the public sources say |
|---|---|---|---|
| V1 | Per-install keys: "incorporating the Service" (5.1) or "reselling API access" (7.4)? | **Partly answered** | Terms (last updated 2026-08-31): 7.4 forbids access "for purposes of reselling API access to Models or otherwise developing a competing service", 7.14 forbids selling or transferring "the access granted under these Terms"; 5.1 covers "your customers (to the extent you incorporate the Service into your own products and services)" ([terms](https://openrouter.ai/terms), *verified*). The management key docs name the use case "SaaS Applications: Automatically create unique API keys for each customer instance" ([management API keys](https://openrouter.ai/docs/guides/overview/auth/management-api-keys), *verified*), and the DPA defines "End Customer" as any client of the customer "(including a reseller and its own clients or customers) that uses the Service through Customer's products or services" ([DPA](https://openrouter.ai/assets/data-processing-agreement.pdf), last updated 2026-12-02, effective 2027-01-10, *verified* from the PDF's text). So per-customer keys inside a product look intended; selling "story credits" rather than API access is our reading (*judgement*). Only OpenRouter can confirm. |
| V2 | 18+ users; a family app with children watching; which model terms bar child-directed use, which providers fit | **Only the vendor can answer** | Terms 2: "You must be at least 18 years of age to use the Service"; no clause on child-directed products or COPPA; 5.2 makes the customer answer for its users and customers and for the model terms (*verified*). The DPA doesn't mention children (*verified*: no match for "child"). Which upstream terms bar child-directed use is not published per model. |
| V3 | Guardrails by API on the standard plan; monthly reset date; `:free` slugs in an allowlist | **Partly answered** | Guardrails can be created, updated, deleted and assigned by API; an organisation needs the admin role; only data-region guardrails need a Business or Enterprise plan; budgets reset on UTC calendar periods, monthly "at midnight UTC on the first of the month"; one guardrail per key ([guardrails](https://openrouter.ai/docs/guides/features/guardrails), *verified*). A key's own `limit_reset: monthly` date and `:free` slugs in the allowlist: not stated. |
| V4 | Signed DPA for a sole trader; sub-processors; CSAM screening of children's drawings | **Partly answered** | The DPA forms part of the terms and binds "by accepting or otherwise agreeing to the Agreement"; it "covers the OpenRouter organization account" (so the project needs an organisation account, *judgement*); OpenRouter is the processor where the customer is the controller; EU transfers under the SCCs, Module 2, Irish law; "Sensitive Data" may be sent only with ZDR-only routing, no prompt logging and no temporary output storage ([DPA](https://openrouter.ai/assets/data-processing-agreement.pdf), *verified*). The trust page lists Customer.io, Coinbase, Cloudflare, ClickHouse, Clerk and "View more" ([trust centre](https://trust.openrouter.ai/), *verified*, list incomplete) and SOC 2 Type 2. Whether children's data counts as "Sensitive Data" under the US state laws the DPA refers to, and how CSAM screening treats drawings: vendor and **[lawyer]**. |
| V5 | Limit on keys per account | **Partly answered** | No cap stated; listing pages through 100 keys at a time; 10,000 key-management requests a day ([management API keys](https://openrouter.ai/docs/guides/overview/auth/management-api-keys), [limits](https://openrouter.ai/docs/api-reference/limits), *verified*). |
| V6 | Google's fees in Germany since 2026-06-30 | **Answered** | EEA from 2026-06-30: auto-renewing subscriptions 10 % + 5 % billing fee (first 1 M USD a year, new and existing installs); other transactions (one-time products) 20 % + 5 % for new installs, 25 % + 5 % for existing installs; 15 % + 5 % / 20 % + 5 % with the "Apps Experience" or "Play Games Level Up" programmes. A user counts as a new install if the first install or update from Play is on or after 2026-06-30 ([service fees](https://support.google.com/googleplay/android-developer/answer/112622), *verified*; the page's table is hard to read, the cell mapping agrees with [Google's blog of March 2026](https://android-developers.googleblog.com/2026/03/a-new-era-for-choice-and-openness.html) as quoted by a search, *unverified*). Kritzel-Theater is new, so every install is a new install. The Families part of V6 is in question 6. |
| V7 | A monthly credit quota that lapses; AI through a third party outside the Kids Category | **Partly answered** | 3.1.1: "Any credits or in-game currencies purchased via in-app purchase may not expire"; 3.1.2(a): "Subscriptions may include consumable credits, gems, in-game currencies, etc."; 5.1.2(i): "clearly disclose where personal data will be shared with third parties, including with third-party AI, and obtain explicit permission before doing so" ([guidelines](https://developer.apple.com/app-store/review/guidelines/), *verified*). So AI through a third party is allowed outside the Kids Category with disclosure and permission (the app's consent does both). Whether a subscription's monthly allowance may lapse at the period's end: not stated, Apple must answer. |
| V8 | Can app users get keys or pay through OpenRouter without our key service? | **Partly answered** | **OAuth PKCE:** the user signs in to OpenRouter and "Their requests are billed to their own OpenRouter credits"; the app may prefill `limit` and `expiration` ([OAuth](https://openrouter.ai/docs/guides/overview/auth/oauth), *verified*): no key service, but the family needs an OpenRouter account and credits (option A, already built). **User tracking:** the `user` field and "external users" (`POST /external-users`, management key) only label requests for reporting and abuse isolation; registration "does not create a login, organization member, credential", and nothing about credits, limits or billing ([user tracking](https://openrouter.ai/docs/guides/administration/user-tracking), [register an end user](https://openrouter.ai/docs/api/api-reference/end-users/register-an-end-user), *verified*). **No** end-user billing, revenue share or partner programme found on OpenRouter's pages (search, *unverified*). So without our service a family still needs an OpenRouter account; only OpenRouter can say whether a programme exists that isn't public. |

### Messages for the owner to send (drafts)
Send them from the project's address once it exists (or yours); none was sent. OpenRouter's support channel and
address are on its site (*unverified*: support@openrouter.ai); Apple and Google answer developer questions best through
their developer support after enrolment, before that through the public developer forums.

**To OpenRouter**
> Hello, I'm building Kritzel-Theater, an open-source (AGPL) family app: parents photograph their children's drawings
> and the app turns them into a small puppet theatre with AI-written stories. Today parents connect their own
> OpenRouter account (OAuth PKCE). For families without an account we plan a small key service that creates one
> OpenRouter key per app install under our organisation account (management API), bound by a guardrail to our app's
> few models and a small USD limit, raised after a verified in-app purchase of "story credits" or a subscription. The
> key is only ever used by our app, for our prompts; families never see or use the API directly.
> 1. Is that "incorporating the Service into our product" (terms 5.1) rather than "reselling API access to Models"
>    (7.4)?
> 2. The account holder and the person who consents is the parent (18+); children watch and draw. Is such a family
>    app allowed, and which model terms that you flow down (5.2) bar apps used by or with children, so we can exclude
>    those providers with a guardrail?
> 3. Can a guardrail's model allowlist hold `:free` slugs only, and does a key's `limit_reset: monthly` reset on the
>    1st (UTC)?
> 4. Does the DPA apply to a sole trader's organisation account without a signature? Do children's drawings (no names,
>    no metadata) count as "Sensitive Data" requiring ZDR-only routing? How does the CSAM screening treat drawings?
> 5. Is there a limit on the number of keys per organisation?
> 6. Do you offer any way for an app's end users to pay you directly, or to get credits through our app, other than
>    OAuth PKCE with their own account?
> Thank you!

**To Google Play (developer support)**
> Hello, I'm a German individual developer preparing a family app (parents and children aged 0–12 use it together;
> the parent is the user) that sends photos of drawings to a third-party AI after parental consent. 1. Please confirm
> the service fee for an app first published after 30 June 2026 in the EEA: auto-renewing subscriptions 10 % + 5 %,
> one-time in-app products 20 % + 5 %. 2. Under the Families policy, may an app whose target audience includes
> children send images of children's drawings (no faces, metadata removed) to a third-party AI over HTTPS (no SDK)
> after a parent's consent behind a parental gate, and what must the Data safety form say? Thank you!

**To Apple (App Review or developer support)**
> Hello, I'm preparing a family app: parents photograph their children's drawings and the app makes a puppet show with
> AI-written stories; drawings go to a third-party AI only after a parent's explicit consent behind a parental gate
> (5.1.2(i)). 1. Under 3.1.1 and 3.1.2(a), may an auto-renewing subscription include a monthly allowance of story
> credits that resets each period (unused credits don't carry over), as long as purchased credit packs never expire?
> 2. Given 1.3 and 5.1.4 (which lists drawings as personal information), could such an app be in the Kids Category
> at all, or should it be in a general category with a 4+ rating? 3. As a German individual with the small-business
> VAT exemption, do I need to send Apple invoices for EU sales, or are the payout reports enough? Thank you!

## Question 6: drawings, personal data and the Kids Category
### The code: metadata is removed
- **Confirmed in the code.** Every image the app sends is decoded to pixels and encoded again with OpenCV, which writes
  no EXIF or location: the straightened paper (`straightenSync` in
  `lib/features/drawings/scanning/data/imaging/opencv_paper.dart`: "Re-encoding drops all metadata (EXIF, location)");
  the AI's copy of the paper and of each figure (`aiImageSync` in
  `lib/features/drawings/ai_scan/data/imaging/opencv_ai_image.dart`: "encoded as a JPEG … without metadata"; used by
  the scan, the parts and "Ask the AI again"); and the stage set's contact sheet
  (`lib/features/drawings/rendering/data/imaging/opencv_contact_sheet.dart`, `cv.imencode`). Only the straightened
  paper area is sent, never the raw photo.
- **No test pins it.** `test/features/drawings/scanning/opencv_paper_test.dart` and the analyzer tests check sizes and
  content, not the absence of EXIF or GPS. Proposed `TASKS.md` line (added): a unit test that feeds a JPEG with EXIF
  (GPS, device model) through `straightenSync`, `aiImageSync` and the contact sheet and asserts the output has no APP1
  (EXIF) segment and no XMP.

### Is a drawing without metadata personal data?
- **GDPR** (*unverified*: EUR-Lex served an empty page on 2026-12-21; the wording is the regulation's well-known text,
  for the **[lawyer]**): personal data is "any information relating to an identified or identifiable natural person"
  (Art. 4(1)); identifiability takes into account "all the means reasonably likely to be used" (Recital 26). A drawing
  of a castle, without metadata, usually doesn't identify the child: it is then not personal data (*judgement*). It
  is personal data when its content identifies: a **written name** (children often sign their drawings), a recognisable
  **self-portrait with a name**, an address or school; in the photo's crop a **face, hand or room** that identifies
  someone. And the request always carries personal data around it: the device's **IP address** (personal data under
  CJEU C-582/14, Breyer, *unverified*) and with Kritzel AI a **per-install key**, a pseudonymous identifier.
- **Apple:** 5.1.4 names apps "that collect, transmit, or have the capability to share personal information (such as
  name, address, email, location, photos, videos, **drawings**, the ability to chat, other personal data, or persistent
  identifiers used in combination with any of the above) from a minor"; they need a privacy policy and must comply
  with children's privacy laws. 1.3: "Kids Category apps may not send personally identifiable information or device
  information to third parties", including "any device, network, or other information that could be used directly or
  combined with other information to identify users and their devices"
  ([guidelines](https://developer.apple.com/app-store/review/guidelines/), *verified*). So in Apple's own terms a
  child's drawing is personal information, whether or not its metadata is clean.
- **COPPA** (US): personal information includes "A first and last name", "A persistent identifier that can be used to
  recognize a user over time" (an IP address or device identifier), "A photograph, video, or audio file where such
  file contains a child's image or voice", and information collected from the child "combine[d] with an identifier"
  ([16 CFR 312.2](https://www.law.cornell.edu/cfr/text/16/312.2), *verified*; whether this copy reflects the 2025
  amendments isn't shown on the page). A drawing isn't listed; a written full name, a photo crop showing the child, or
  the drawing combined with the install id would be. COPPA applies to services "directed to children" (subject matter,
  animated characters, child-oriented activities count) or with actual knowledge; a "mixed audience" service must
  screen age neutrally before collecting (same page, *verified*). **[lawyer]**, and only if the app is offered in the US.

### Images derived from photos, and the crop
- **Sending images derived from photos to a third-party AI is allowed** outside the Kids Category: Apple 5.1.2(i) asks
  for disclosure and explicit permission (*verified*); Google's Families policy asks to disclose personal and sensitive
  information collected from children (camera data is named) and to answer the Data safety form; it says nothing on
  AI, and in apps that solely target children forbids SDKs not approved for children
  ([Families](https://support.google.com/googleplay/android-developer/answer/9893335), *verified*). The app sends over
  HTTPS, not through an SDK. Google's AI-generated content policy asks for in-app reporting of offensive AI output
  ([AI-generated content](https://support.google.com/googleplay/android-developer/answer/14094294), via search,
  *unverified*); Apple 1.2 asks the same of "AI content creation apps" (*verified*).
- **Precedent:** "Draw to Life: AI Art for Kids" (App Store, rated 4+, primary category Photo & Video, shown "Made for
  Ages 6–8") says in its notes that a feature "sends a small copy of the drawing to Google Gemini"; it sells
  subscriptions and credit packs ([listing](https://apps.apple.com/app/id6752760587), read 2026-12-21, *verified* as
  shown; whether it is in the Kids Category and how review judged it: *unverified*). Other AI drawing and story apps for
  children found by search sit in Education or Entertainment (*unverified*). One approved app is no rule.
- **The on-device crop** helps a lot against faces, rooms and hands (the paper area only, straightened), and the
  re-encoding removes device and location data. It does **not** remove what is drawn or written on the paper. A hint
  in the send notice ("names on the drawing go to the AI too") or a later on-device check for writing would close most
  of the remaining gap (*judgement*, a product decision).

### Recommendation for decision 6
**Not in the Kids Category.** Apple lists drawings as children's personal information (5.1.4) and bars sending it to
third parties in the Kids Category (1.3); every AI path does that. Instead: a general category (Entertainment or
Education), age rating 4+, the parent gate on AI, purchases, links and settings (as built), the consent naming the
project and OpenRouter (5.1.2(i)), a privacy policy, in-app reporting of AI output. **Note 2.3.8:** apps outside the
Kids Category "cannot include any terms in app name, subtitle, icon, screenshots or description that imply the main
audience for the app is children" (*verified*): the store texts speak to families and parents ("for families", "for
you and your child"), not "for kids". On Google Play: a target audience including children puts the app under the
Families policy; answer Data safety honestly. Keep treating every AI request as personal data (it costs nothing extra).
Revisit only if Apple answers the Apple message's question 2 with a yes.

## Question 8: selling credits or a subscription in Germany
### Business registration
- **Gewerbe, not freiberuflich.** § 18 EStG lists freelance professions ("wissenschaftliche, künstlerische,
  schriftstellerische …" activity, engineers and "ähnlicher Berufe"); it doesn't mention software
  ([§ 18 EStG](https://www.gesetze-im-internet.de/estg/__18.html), *verified*). Individually designed software can be
  freelance; selling a finished product or licences is usually commercial (guides, *unverified*). Selling story credits
  or a subscription to consumers through the stores is selling a product and a service bought in from OpenRouter:
  a Gewerbe (*judgement*, **[StB]**: the tax office decides borderline cases). Registration: "Wer den selbständigen
  Betrieb eines stehenden Gewerbes … anfängt, muss dies der zuständigen Behörde gleichzeitig anzeigen"
  ([§ 14 GewO](https://www.gesetze-im-internet.de/gewo/__14.html), *verified* in its first part); the Gewerbeamt of the
  place of business, then the tax questionnaire in ELSTER ([IHK Konstanz](https://www.ihk.de/konstanz/starthilfe/gruendung/existenzgruendung/gruenden-im-nebenerwerb-7145074),
  *verified*). Fee set by each town, typically 15–65 EUR (guides, *unverified*). A free app without sales needs none
  (*judgement*).
- **The "Ich-AG"** was the Existenzgründungszuschuss for unemployed founders (2003 to mid-2006); it was replaced in
  2006 by the Gründungszuschuss (sources differ on 30 June or 1 August 2006, *unverified*). It was a grant, never a
  legal form. **Today** the Gründungszuschuss (§ 93 SGB III) is for people who end their unemployment by a full-time
  ("hauptberuflichen") self-employment, with at least 150 days of unemployment benefit left, a viability statement and
  the needed skills, and it "kann geleistet werden" (discretionary) ([§ 93 SGB III](https://www.gesetze-im-internet.de/sgb_3/__93.html),
  *verified*). **Not for you as an employee.** A sole trader (Einzelunternehmen) with a Gewerbe is the usual form; a
  UG or GmbH only if liability or partners call for it (**[StB]**).
- **Side business while employed:** whether you must notify or get consent "hängt zunächst vom Arbeitsvertrag ab";
  consent can matter when the side business competes with the employer (IHK Konstanz, *verified*). Common guidance:
  inform in writing even without a clause (IHK pages, *unverified*). Also check the contract's IP clause: software an
  employee writes "in Wahrnehmung seiner Aufgaben oder nach den Anweisungen seines Arbeitgebers" belongs to the
  employer (§ 69b UrhG, *unverified*); keep the app clearly outside work time, tools and duties. Health insurance: a
  side business usually adds no contributions; the Krankenkasse decides (IHK Konstanz, *verified*). **[lawyer]** if the
  clause is unclear.
- **IHK:** a Gewerbe makes you a member; natural persons not in the commercial register pay no contribution while the
  trade profit is at most 5,200 EUR, and a new founder (no business income in the five years before) pays none in the
  first two years and only the base fee in years three and four, up to 25,000 EUR
  ([§ 3 IHKG](https://www.gesetze-im-internet.de/ihkg/__3.html), *verified*). **Gewerbesteuer:** an allowance of
  24,500 EUR of trade income for natural persons ([§ 11 GewStG](https://www.gesetze-im-internet.de/gewstg/__11.html),
  *verified*): none at this size.

### Tax
- **Kleinunternehmer (§ 19 UStG):** turnover "ist steuerfrei, wenn der Gesamtumsatz … im vorangegangenen Kalenderjahr
  25 000 Euro nicht überschritten hat und im laufenden Kalenderjahr 100 000 Euro nicht überschreitet"
  ([§ 19 UStG](https://www.gesetze-im-internet.de/ustg_1980/__19.html), *verified*; the 2025 version, as the IHK page
  confirms). Store sales are supplies to Apple's and Google's Irish companies (below), whose place of supply is Ireland;
  whether they count towards the German Gesamtumsatz at all: **[StB]**.
- **Reverse charge on what you buy:** when a foreign business supplies a service taxable in Germany, the recipient owes
  the VAT "wenn er ein Unternehmer … ist", also when its own sales are exempt under § 19 (§ 13b Abs. 5
  [UStG](https://www.gesetze-im-internet.de/ustg_1980/__13b.html), *verified*). So OpenRouter credits, Cloudflare and
  the developer fees can make you owe 19 % German VAT that a Kleinunternehmer can't deduct, with a VAT return for it
  (*judgement*, **[StB]**). Small amounts at this size.
- **Recapitulative statement (ZM):** not for Kleinunternehmer: "Die Absätze 1 bis 3 gelten nicht für Unternehmer, die
  § 19 Absatz 1 anwenden" ([§ 18a Abs. 4 UStG](https://www.gesetze-im-internet.de/ustg_1980/__18a.html), *verified*).
- **Numbers:** the Steuernummer from the tax office (questionnaire); a **USt-IdNr** from the BZSt if the adviser wants
  it for the stores or EU suppliers (*unverified*); the **Steuer-ID** you already have.
- **Income tax:** profit by **EÜR** (Einnahmenüberschussrechnung) with the yearly return (Anlage G); the stores' payout
  reports are the income records (*unverified*, **[StB]**).

### Duties towards the public and the families
- **Impressum** (§ 5 DDG): providers of "geschäftsmäßige, in der Regel gegen Entgelt angebotene digitale Dienste" give
  name, the address "unter der sie niedergelassen sind", e-mail and, if they have one, the USt-IdNr or W-IdNr
  ([§ 5 DDG](https://www.gesetze-im-internet.de/ddg/__5.html), *verified*). For the app (in its settings and the store
  listing's link) and the website.
- **DSA trader details:** an individual trader enters "Address or P.O. Box, Phone number, Email address" for display on
  the EU product pages; both validated; "if you have a legal status associated with a business activity, that would
  suggest you may be a trader" ([App Store Connect help](https://developer.apple.com/help/app-store-connect/manage-compliance-information/manage-european-union-digital-services-act-trader-requirements),
  via search, *unverified* wording; the requirement itself was *verified* on 2026-12-20). Google shows trader details
  too (*unverified*).
- **Verpackungsgesetz:** not relevant: it covers physical packaging; the app sells nothing physical.
- **Consumer law:** for digital content not on a physical medium the 14-day withdrawal right expires when performance
  starts with the consumer's express consent, their acknowledgment that they lose the right, and a confirmation under
  § 312f ([§ 356 Abs. 6 BGB](https://www.gesetze-im-internet.de/bgb/__356.html), *verified*). Since 2026-06-19 online
  contracts with a withdrawal right need a withdrawal button (§ 356a BGB; [IHK Braunschweig](https://www.ihk.de/braunschweig/beratung-und-service/rechtsthemen/wirtschaftsrecht-von-a-bis-z/internet-und-recht2/widerrufs-button-verpflichtend-seit-juni-2026-7103310),
  *verified*). In-app purchases are bought from the store, which runs the checkout and refunds (below); whether the
  developer still owes the consent wording, the confirmation or a withdrawal function for store purchases: **[lawyer]**.
  Subscriptions are cancelled in the store's subscription settings (*unverified*).
- **Terms (AGB):** not required by law, but short terms for credits (what a credit is, no cash value, what happens on a
  refund or when the AI service changes) are advisable (*judgement*, **[lawyer]**).
- **Privacy:** a privacy policy (Art. 13 GDPR) for the app and the key service; a **record of processing activities**
  (Art. 30; the under-250-staff exemption doesn't apply to regular processing, *unverified*); the **DPA** with
  OpenRouter comes with an organisation account (V4) and with Cloudflare through its terms (*unverified*); whether a
  **DPIA** (Art. 35) is needed for children's drawings sent to AI: **[lawyer]**.

### What Apple and Google cover, and what is left
| Area | Apple | Google | Left for us |
|---|---|---|---|
| Seller to the family | Apple's companies sell as your commissionaire (Apple Distribution International in the EU per the agreement's exhibits, *unverified*: the Schedule 2 PDF couldn't be read) | Google sells; it "is responsible for determining, charging, and remitting VAT for all Google Play Store purchases" ([Play tax](https://support.google.com/googleplay/android-developer/answer/138000), *verified*) | You supply the store (B2B, **[StB]**) |
| EU VAT on the purchase | "Apple administers tax on behalf of developers in over 70 countries" ([Apple, 2023-10-31](https://developer.apple.com/news/?id=2s2oe3qf), *verified*) | "You don't need to calculate and send VAT separately for purchases by EU customers" (*verified*) | Your own VAT position (Kleinunternehmer, reverse charge) |
| Receipts to families, payments, currencies, price tiers | yes | yes | choose the products and tiers |
| Refunds | Apple decides and refunds; it notifies the server (App Store Server Notifications V2, *verified* 2026-12-20) | Google refunds; voided purchases through RTDN (*verified* 2026-12-20) | lower the key's limit on the notice |
| Subscription management (renew, cancel, billing retry) | yes | yes | grant and end the allowance on the notices |
| Invoices between you and the store | self-billing only for Australia and Ireland; hard-copy invoices only from Irish VAT-registered developers ([Apple invoices](https://developer.apple.com/help/app-store-connect/manage-tax-information/manage-invoices-and-other-tax-documents), *verified*) | payout reports (*unverified*) | what the tax office needs: **[StB]** (asked in the Apple message) |
| Contracts and forms | Paid Applications Agreement, bank, tax forms, DSA | payments profile, DSA, 12 testers for 14 days for a new personal account ([testing](https://support.google.com/googleplay/android-developer/answer/14151465), *verified*) | you sign and fill them |
| Purchase checks, credit ledger, restore, support, store texts, privacy labels | – | – | the app, the key service and you |

### Subscriptions or consumables
Nothing above changes with the product type: the Gewerbe, the tax rules, the Impressum, the DSA details and the privacy
duties are the same. What changes: **fees** (Google 15 % vs 25 % for new installs; Apple 15 % for both with the Small
Business Program), the **expiry rule** (purchased credits may never expire; a subscription's allowance: V7), the
**ledger** (a pack adds credits once; a subscription grants an allowance per period from the renewal notices), and
**consumer law** (a subscription is a continuing contract: cancellation through the store; **[lawyer]** for the
wording).

## Updated recommendations for decisions 5–8
- **5. Purchases:** the **subscription first** (e.g. 2.99 EUR a month for an allowance of about 200 credits): Google's
  fee is 15 % instead of 25 %, the allowance can reset monthly if Apple agrees (V7), and the ledger stays simple. Word
  it as a monthly allowance ("up to 200 stories a month"), not as bought credits. Packs later as an add-on that never
  expires. Built in the batch, sandbox only until the public release. *Was:* packs first.
- **6. Kids Category:** **no**, for the reasons above; general category, 4+, family wording in the store texts (2.3.8),
  the metadata test pinned, a hint about names on drawings in the send notice.
- **7. Lawyer:** unchanged timing (before the public release, not for a private TestFlight beta), with a longer list:
  privacy policy, consent text, controller and processor roles, Art. 8 GDPR and, if offered in the US, COPPA; terms for
  credits and the subscription; the withdrawal wording and button for store purchases; a DPIA; the record of
  processing; the employment contract if unclear. **Suggestion:** offer the paid app in EU storefronts first and add the
  US after the lawyer has checked COPPA (*judgement*).
- **8. Business steps:** as in the checklist: employer first, the vendor messages, a Steuerberater, then the Gewerbe
  (sole trader) with the Kleinunternehmer rule, the tax questionnaire, the store agreements with a publishable address,
  the OpenRouter organisation account. No "Ich-AG", no company needed at this size (**[StB]**). These are the owner's
  steps; no plan does them.

## The target countries UK and Switzerland (added 2026-12-21, checked 2026-12-25)
The owner set the target countries on 2026-12-21: the UK, Germany, Austria, Switzerland and Ireland ("let's aim for
those and the see the effort and barriers etc."; FIRST_DRAFT.md, "Easy AI access: the owner's decisions"). Germany,
Austria and Ireland are EU members and covered above. This section began as a first desk pass on the two non-EU
countries, done in planning (0 USD, public sources); plan [privacy-and-store-texts](../plans/m5-easy-ai-access-content-safety-8-privacy-and-store-texts.md)
checked every *unverified* point in its primary source on 2026-12-25 (T0) before writing the texts. *Verified* now
means read in the primary source on 2026-12-25 (or 2026-12-21 where the row says so); where the primary source refused
the fetch (the ICO's and some of Ofcom's pages answer 403 to automated reads), the row stays *unverified* with that
reason. Not legal or tax advice; **[lawyer]** and **[StB]** as above.

| Topic | Finding | Status | What it means for the app |
| --- | --- | --- | --- |
| UK GDPR | The UK GDPR applies to the processing of personal data of people in the UK by a controller not established in the UK where it relates to "the offering of goods or services, irrespective of whether a payment … is required, to such data subjects in the United Kingdom" (Art. 3(2)(a)) | *verified* ([UK GDPR Art. 3](https://www.legislation.gov.uk/eur/2016/679/article/3)) | Once the app is offered in the UK store, the processing for Kritzel AI (the key service's hashes, the requests through the project's OpenRouter account) falls under the UK GDPR. The privacy policy names the UK GDPR, UK residents' rights and the ICO |
| UK representative | Where Art. 3(2) applies the controller "shall designate in writing a representative" in the UK (Art. 27(1)); the exemption (Art. 27(2)(a)) needs processing that is **occasional**, not large-scale for special category or criminal offence data, and unlikely to be a risk. Law firms read "occasional" as outside the regular course of business | law *verified* ([UK GDPR Art. 27](https://www.legislation.gov.uk/eur/2016/679/article/27)); the reading of "occasional" *unverified* (law firms' summaries in search; the ICO's page on UK representatives answered 404/403) | **Changed:** the first pass said "likely exempt". Kritzel AI's processing is regular (every registration, every request), so the exemption is unlikely to fit (*judgement*, **[lawyer]**). Before the app is offered in the UK store with Kritzel AI: appoint a UK representative (a service, a yearly fee) and name it in the privacy policy, or leave the UK out of the storefronts (an **owner question**). The beta (Germany only) is not affected; the F-Droid build (own key only, no processing by the project) isn't either |
| ICO Children's Code (Age Appropriate Design Code) | The code covers "relevant information society services which are likely to be accessed by children" that process personal data to which the UK GDPR applies (DPA 2018 s. 123); 15 standards: best interests, DPIA, age-appropriate application, transparency, detrimental use, policies and community standards, default settings, data minimisation, data sharing, geolocation, parental controls, profiling, nudge techniques, connected toys and devices, online tools. The ICO says it covers non-UK companies that process UK children's data | s. 123 *verified* ([DPA 2018 s. 123](https://www.legislation.gov.uk/ukpga/2018/12/section/123)); the 15 standards *verified* ([GOV.UK, child online safety: data protection and privacy](https://www.gov.uk/guidance/child-online-safety-data-protection-and-privacy)); the ICO's own wording on non-UK companies *unverified* (ICO pages answer 403; seen in search) | The app is "likely to be accessed by children" even with parents as the users; with the UK store it is in scope. It meets most standards by design (no profiling, no analytics, no geolocation, everything on the device, settings behind the parent gate). [`docs/legal/childrens-code.md`](../legal/childrens-code.md) maps each standard; the DPIA (standard 2) is still open (**[lawyer]**, owner step) |
| Online Safety Act 2023 | A user-to-user service is "an internet service by means of which content that is generated directly on the service by a user … may be encountered by another user" (s. 3(1)), counted when the functionality exists (s. 3(2)); it is regulated when it has links with the UK: a significant number of UK users, or the UK as a target market (s. 4(5)), or a material risk of significant harm (s. 4(6)). Ofcom: AI-generated content is covered only when it is user-generated (shared between users) or search content | ss. 3–4 *verified* ([s. 3](https://www.legislation.gov.uk/ukpga/2023/50/section/3), [s. 4](https://www.legislation.gov.uk/ukpga/2023/50/section/4)); Ofcom's statement *unverified* (its page answered 403; seen in search); Schedule 1 not needed (the app is no user-to-user service to exempt) | Without sharing between families the app is neither a user-to-user nor a search service, so the Act does not apply (*judgement*). **The online sharing spike after the beta would make it a user-to-user service with UK links** (the UK as a target market): illegal-content and children's risk assessments, reporting and moderation duties; that spike must assess it (`TASKS.md`) |
| Swiss revFADP (in force since 2023-09-01) | A foreign private controller needs a Swiss representative only if all four hold: an offer of goods or services in Switzerland, large scale, regular, and a high risk to the data subjects' personality, judged before the controller's own measures (Art. 14 and the FDPIC's guidance). The information duty (Art. 19) asks at least for the controller's identity and contact details, the purpose, the recipients or their categories and, for a disclosure abroad, the state and the safeguards (Art. 16(2)) | Art. 14 *verified* ([FDPIC](https://www.edoeb.admin.ch/en/representatives-in-accordance-with-article-14-fadp)); Art. 14 and 19 *verified* ([FADP, English, status 2023-09-01](https://www.fedlex.admin.ch/filestore/fedlex.data.admin.ch/eli/cc/2022/491/20230901/en/html/fedlex-data-admin-ch-eli-cc-2022-491-20230901-en-html-5.html)) | Not "large scale" for a small family app (*judgement*, **[lawyer]**): no representative for now; to be looked at again if the Swiss audience grows. The privacy policy covers Art. 19 (controller, purposes, recipients, the USA with the safeguards: OpenRouter's and Cloudflare's standard contractual clauses with their Swiss amendments, Cloudflare's Swiss-US Data Privacy Framework certification) and names the FDPIC |
| VAT, Google Play, UK | Google determines, charges and remits the VAT for paid apps and in-app purchases to UK customers using Play's billing | *verified* (2026-12-21 and 2026-12-25, [Play tax and VAT](https://support.google.com/googleplay/android-developer/answer/138000)) | Nothing to do beyond the EU case |
| VAT, Google Play, Switzerland | The developer is "responsible for determining, charging, and remitting VAT" on Play sales to Swiss customers. A foreign business becomes liable to Swiss VAT from a worldwide turnover of CHF 100,000 a year from taxable supplies, and registering needs a Swiss tax representative. The 2025 platform rule (the platform as the deemed supplier) covers goods, not services | Play *verified* (same page); threshold and representative *verified* ([ESTV, VAT liability of foreign companies](https://www.estv.admin.ch/en/vat-liability-foreign-companies)); the platform rule *verified* for goods ([ESTV, platform operators](https://www.estv.admin.ch/en/vat-registration-for-platform-operators)) | A barrier only above CHF 100,000 of worldwide turnover: a Kleinunternehmer at this size is not liable (**[StB]** to confirm). Until confirmed, the Play subscription can leave Switzerland out of its countries (an owner choice in the Play Console; purchases are off in the beta anyway) |
| VAT, App Store, UK and Switzerland | Apple Distribution International Ltd. is the developer's commissionaire for end users in, among others, Switzerland and the United Kingdom (Exhibit A, section 2), and Apple collects and remits the taxes for sales to end users there (Exhibit B; the exception for local developers concerns other regions) | *verified* ([Exhibits to Schedule 2 and 3, English UK](https://developer.apple.com/support/downloads/terms/exhibits/Exhibits-to-Schedule-2-and-3-English-UK.pdf), the current version on 2026-12-25) | Nothing to do beyond the EU case; still read the exhibits shown when signing the Paid Applications Agreement (owner step) |
| Trader details | The UK's Electronic Commerce Regulations 2002 (reg. 6(1)) ask an information society service for its name, the geographic address where it is established, an e-mail address and, if its activity is subject to VAT, the VAT number; Switzerland's UWG Art. 3(1)(s) asks an online seller for clear and complete details of its identity, a contact address and an e-mail address, plus the steps to a contract, a way to correct input errors and a confirmation of the order. No UK or Swiss counterpart to the DSA's trader rules in the stores was found | reg. 6 *verified* ([legislation.gov.uk](https://www.legislation.gov.uk/uksi/2002/2013/regulation/6)); UWG *verified* through SECO ([SECO, Onlinehandel](https://www.seco.admin.ch/de/onlinehandel); the law's own text on fedlex needs JavaScript); the stores *unverified* (not found, not proven absent) | The Impressum with a postal address and e-mail covers both, in English and German, on the website and the About page. The contract steps, corrections and confirmation are the stores' checkout |
| Consumer rights | UK: for digital content not on a tangible medium the 14-day cancellation right is lost once supply begins with the consumer's express consent and acknowledgement (Consumer Contracts Regulations 2013, reg. 37); Switzerland has no general withdrawal right for online purchases | UK *verified* ([reg. 37](https://www.legislation.gov.uk/uksi/2013/3134/regulation/37)); Switzerland *unverified* (memory, not looked up) **[lawyer]** | The allowance terms carry the UK wording beside the § 356 BGB one; refunds and cancellation stay with the stores |
| OpenRouter's data processing agreement | OpenRouter, Inc. (USA) processes request content as the customer's processor, with Module 2 of the EU standard contractual clauses, the UK Addendum and Swiss amendments built in; without prompt logging it deletes inputs and outputs promptly ("Zero Data Retention"), but may keep outputs up to 48 hours for the customer account unless the customer turns that off ("Temporary Output Storage"); it processes "Transaction Data" (account and key data, usage metadata such as timestamps, IP addresses, models and token counts) as an independent controller | *verified* ([DPA](https://openrouter.ai/assets/data-processing-agreement.pdf), last updated 2026-12-02, effective 2027-01-10) | The policy names OpenRouter as Kritzel AI's processor and the transfer safeguards, and says that OpenRouter is a controller of its own for the request metadata. **Owner step:** turn off Temporary Output Storage in the organisation account when it is opened |
| Cloudflare's data processing agreement | Cloudflare, Inc. (USA) as processor, with the EU standard contractual clauses, the UK Addendum, Swiss provisions, and a Data Privacy Framework certification (EU-US, UK-US, Swiss-US) | *verified* ([Cloudflare customer DPA](https://www.cloudflare.com/cloudflare-customer-dpa/), version 6.4, effective 2026-04-03) | The policy names Cloudflare as the key service's processor and the safeguards |
| Store availability | Both stores let a developer choose countries per app and per product | *unverified* (memory; not looked up: an owner step in the consoles) | The owner picks DE, AT, CH, GB and IE in App Store Connect and the Play Console (owner step e), with the UK depending on the representative question above |

**Effort and barriers, in short (judgement, updated 2026-12-25):** the UK adds a privacy-policy section, a Children's
Code table (mostly already met, the DPIA open) and a cancellation wording, later the Online Safety Act for online
sharing, and **a UK representative before the UK store offers Kritzel AI** (the one with a running cost; changed from
"likely exempt"). Switzerland adds a revFADP section and, on Google Play only, the Swiss VAT question, which matters
only above CHF 100,000 of worldwide turnover. Neither blocks the beta (Germany only).

**What T0 changed in the texts:** the privacy policy names the UK GDPR, the ICO, the revFADP and the FDPIC, the USA as
the processors' country with their safeguards, and OpenRouter as a controller of its own request metadata; it names
no UK or Swiss representative (none appointed; the UK one is an owner question); the allowance terms carry the UK
cancellation wording; the Impressum shows the e-mail address (reg. 6 and UWG) and, once the owner has one, the VAT
number.

## Sources
All read on 2026-12-21; status per fact above.
- OpenRouter: [terms](https://openrouter.ai/terms), [DPA](https://openrouter.ai/assets/data-processing-agreement.pdf),
  [OAuth PKCE](https://openrouter.ai/docs/guides/overview/auth/oauth),
  [management API keys](https://openrouter.ai/docs/guides/overview/auth/management-api-keys),
  [guardrails](https://openrouter.ai/docs/guides/features/guardrails),
  [user tracking](https://openrouter.ai/docs/guides/administration/user-tracking),
  [register an end user](https://openrouter.ai/docs/api/api-reference/end-users/register-an-end-user),
  [trust centre](https://trust.openrouter.ai/).
- Apple: [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/),
  [invoices and tax documents](https://developer.apple.com/help/app-store-connect/manage-tax-information/manage-invoices-and-other-tax-documents),
  [understanding taxes](https://developer.apple.com/help/app-store-connect/making-payments-to-apple/understanding-taxes),
  [tax news 2023-10-31](https://developer.apple.com/news/?id=2s2oe3qf),
  [DSA trader requirements](https://developer.apple.com/help/app-store-connect/manage-compliance-information/manage-european-union-digital-services-act-trader-requirements),
  [Draw to Life listing](https://apps.apple.com/app/id6752760587).
- Google: [Play service fees](https://support.google.com/googleplay/android-developer/answer/112622),
  [Play tax and VAT](https://support.google.com/googleplay/android-developer/answer/138000),
  [Families policy](https://support.google.com/googleplay/android-developer/answer/9893335),
  [testing requirements](https://support.google.com/googleplay/android-developer/answer/14151465),
  [AI-generated content](https://support.google.com/googleplay/android-developer/answer/14094294).
- UK and Switzerland, checked 2026-12-25 (T0 of plan privacy-and-store-texts):
  [UK GDPR Art. 3](https://www.legislation.gov.uk/eur/2016/679/article/3),
  [UK GDPR Art. 27](https://www.legislation.gov.uk/eur/2016/679/article/27),
  [DPA 2018 s. 123](https://www.legislation.gov.uk/ukpga/2018/12/section/123),
  [GOV.UK, child online safety: data protection and privacy](https://www.gov.uk/guidance/child-online-safety-data-protection-and-privacy),
  [Online Safety Act 2023 s. 3](https://www.legislation.gov.uk/ukpga/2023/50/section/3) and [s. 4](https://www.legislation.gov.uk/ukpga/2023/50/section/4),
  [Electronic Commerce Regulations 2002 reg. 6](https://www.legislation.gov.uk/uksi/2002/2013/regulation/6),
  [Consumer Contracts Regulations 2013 reg. 37](https://www.legislation.gov.uk/uksi/2013/3134/regulation/37),
  [FADP (English, status 2023-09-01)](https://www.fedlex.admin.ch/filestore/fedlex.data.admin.ch/eli/cc/2022/491/20230901/en/html/fedlex-data-admin-ch-eli-cc-2022-491-20230901-en-html-5.html),
  [ESTV, VAT liability of foreign companies](https://www.estv.admin.ch/en/vat-liability-foreign-companies),
  [ESTV, platform operators](https://www.estv.admin.ch/en/vat-registration-for-platform-operators),
  [SECO, Onlinehandel](https://www.seco.admin.ch/de/onlinehandel),
  [Apple, Exhibits to Schedule 2 and 3](https://developer.apple.com/support/downloads/terms/exhibits/Exhibits-to-Schedule-2-and-3-English-UK.pdf),
  [OpenRouter DPA](https://openrouter.ai/assets/data-processing-agreement.pdf),
  [Cloudflare customer DPA](https://www.cloudflare.com/cloudflare-customer-dpa/);
  not readable by an automated fetch (403/404): the ICO's pages on UK representatives and the Children's Code, Ofcom's
  statement on generative AI.
- UK and Switzerland (2026-12-21): [FDPIC, representatives under Art. 14 FADP](https://www.edoeb.admin.ch/en/representatives-in-accordance-with-article-14-fadp),
  [Play tax and VAT](https://support.google.com/googleplay/android-developer/answer/138000) (UK and Switzerland),
  [ICO, Age appropriate design code](https://ico.org.uk/for-organisations/uk-gdpr-guidance-and-resources/childrens-information/childrens-code-guidance-and-resources/age-appropriate-design-code/)
  (not fetched: 403), [Ofcom, overview of regulated services](https://www.ofcom.org.uk/siteassets/resources/documents/online-safety/information-for-industry/illegal-harms/overview-of-regulated-services.pdf)
  (seen in search).
- US law: [16 CFR 312.2](https://www.law.cornell.edu/cfr/text/16/312.2).
- German law: [§ 18 EStG](https://www.gesetze-im-internet.de/estg/__18.html),
  [§ 14 GewO](https://www.gesetze-im-internet.de/gewo/__14.html),
  [§ 93 SGB III](https://www.gesetze-im-internet.de/sgb_3/__93.html),
  [§ 19 UStG](https://www.gesetze-im-internet.de/ustg_1980/__19.html),
  [§ 18a UStG](https://www.gesetze-im-internet.de/ustg_1980/__18a.html),
  [§ 13b UStG](https://www.gesetze-im-internet.de/ustg_1980/__13b.html),
  [§ 3 IHKG](https://www.gesetze-im-internet.de/ihkg/__3.html),
  [§ 11 GewStG](https://www.gesetze-im-internet.de/gewstg/__11.html),
  [§ 5 DDG](https://www.gesetze-im-internet.de/ddg/__5.html),
  [§ 356 BGB](https://www.gesetze-im-internet.de/bgb/__356.html).
- IHK: [founding as a side business (Konstanz)](https://www.ihk.de/konstanz/starthilfe/gruendung/existenzgruendung/gruenden-im-nebenerwerb-7145074),
  [withdrawal button (Braunschweig)](https://www.ihk.de/braunschweig/beratung-und-service/rechtsthemen/wirtschaftsrecht-von-a-bis-z/internet-und-recht2/widerrufs-button-verpflichtend-seit-juni-2026-7103310).
- Project: [easy AI access](easy-ai-access.md), the code files named in question 6.
