---
type: Plan
title: "M5 · Single plan · Website, stage 2"
description: "The website in the app's look, after the batch 'Themes & design' (owner, 2026-12-26: 'yes plan the website as proposed'): kritzeltheater.app as a sheet of the drawing block (paper ground, torn strips, coloured-pencil headings; the night-marker colours in dark mode) with the made-up sample figures as decoration; a new home page (what the app does, four steps, the privacy promise, the audiences), help with questions and answers, a small press page, the legal pages kept at their addresses; screenshots and a 30-second clip of a sample show captured by a script from the app with the made-up sample pack, with a music-box tune of our own that a script in the repository writes (revision 2, owner 2026-12-26); store badges behind a switch; self-hosted fonts, a Content-Security-Policy, Open Graph images, and check_website.py extended with budgets, alt texts, contrast and media sources. Still plain HTML and CSS without scripts. 0 USD."
tags: [plan, website, design, themes, privacy, accessibility, store-badges, screenshots, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-26T03:00:00Z }
contract_version: 3
plan_id: website-stage-2
milestone: M5
batch: "Single plan"
revision: 2
mode: detailed
baseline: fdb34199
approved: "owner, 2026-12-26 ('yes plan the website as proposed'): the scope of the TASKS.md line 'Website, stage 2'; revision 2 after the owner's answers of 2026-12-26 ('w2. can you add some music? free or generated? something that fits the content? the rest as recommended'): the clip gets music, questions 1 and 3 to 6 as recommended"
---
# M5 · Single plan · Website, stage 2

Ticket: none. `TASKS.md`, M5: "Website, stage 2 (after the UI design)". Source: the owner's question on 2026-12-26
whether the design plans also rework the web page, the answer given ("the new look for the site is its own task,
'Website, stage 2 (after the UI design)': the page in the app's look (paper, crayon outlines, figures as decoration),
screenshots or a short clip of a show, store badges; planned right after 'Themes & design', so it reuses the finished
design system") and the owner's reply.

**Approval:** approved by the owner 2026-12-26 ("yes plan the website as proposed"), scope = the proposal quoted
above. The owner answered the plan's six questions the same day: "w2. can you add some music? free or generated?
something that fits the content? the rest as recommended". Revision 2 records that: questions 1 and 3 to 6 are decided
as recommended, and the clip gets music (Decision 7, Design 8 and 9, T5); see "The owner's answers".

**Addition (owner, 2026-12-30), if the web stage spike works:** "if the webplayer works, plan its integration into the
website with the best 6 stories into our next web page work. That should be the design/theme update right?" So, once
the spike ([web-stage-spike](m5-single-web-stage-spike.md)) reports that the stage plays entirely in the browser, this
plan takes up a page section with the web stage and six demo stories (made-up drawings only). Before it runs, it is
revised for that, and that revision goes to the owner, because it changes what the site is today (plain HTML and CSS, no scripts):
scripts and WebAssembly on the site, the site's privacy text (local voices only, nothing sent), the CI web build the
owner tied to a deployed site, and which six stories (story-quality plan 11's T0 demo stories if they exist by then,
otherwise the best six made-up-set stories of the evaluation runs, swapped later). If the spike fails, this addition
falls away.

**Mock-up (private, never shared):** <https://claude.ai/artifact/Rzzpxd4LvsVBUZkzVC1TKg>, the new home page in
German, light (drawing block) and dark (night marker) by the viewer's setting. It shows only cut-outs of the made-up
sample pack (`assets/samples/drawings/`: two knights, the dragon, the octopus, the sailing boat, the elephant and a
balloon). Its yellow notes are not part of the page; its fonts come from Google Fonts, which the real site must not
do (Decision 3); its screenshots are placeholders.

Mode **detailed**: a public page's look, third-party fonts and store artwork with their own terms, a media pipeline,
and new rules in a CI check. No app module, no app screen, no story format and no module dependency changes.

**When and where:** after the batch "Themes & design" is closed (its plan 15 merged) and after the change on the
branch `fix/impressum-from-secrets` is merged; before the beta preparation, so the store listings link to the new
site. Its own worktree `../kritzel-theater-website`, branch `feat/website-stage-2`, created from `origin/main`. The
drawing and layout work is done by a session running on Fable (`CLAUDE.md`, "UX and design work"); the executing
session hands it this plan, the mock-up and the design system, and checks its result before the owner sees it.

## Outcome and scope
- **Outcome:** a parent who follows a link from a store listing or a friend sees in a few seconds what the app does,
  that the pictures stay on the device, and how it looks; the site looks like the app; nothing on it tracks anyone.
- **Acceptance:**
  1. Pages, each in `de/` and `en/` with the same content: home, help (with questions and answers), press, privacy,
     terms, imprint; a language chooser at `/`; a `404.html`. The eight addresses the app and the store texts link
     to (`website/README.md`, "Pages the app and the store texts link to") are unchanged and still served.
  2. Home has, in this order: the headline and one paragraph, the main action (the beta note, or the store badges
     once switched on), a still of a show that starts the clip only when pressed, four steps, the privacy promise
     in plain words with a link to the policy, the three audiences and the extra rules, four screenshots, the two
     ways to the AI in one short paragraph, the footer.
  3. Every picture on the site comes from the made-up sample pack, the made-up fixture set or a capture of the app
     showing only those; the check proves it from a manifest (Design 5). No real child's drawing, nor anything made
     from one.
  4. No script, no cookie, no request to another server; fonts, pictures and the clip are files of the site; every
     page carries the Content-Security-Policy of Design 6.
  5. The budgets of Design 7 hold, and `scripts/check_website.py` fails when one is broken.
  6. Text contrast is at least 4.5 : 1 (3 : 1 for headings of 24 px and more) in light and dark; every picture has
     an `alt` attribute (empty only for decoration); the clip has controls, never starts by itself, plays its quiet music only after the visitor presses play, has no spoken sound
     track and has its lines as text beside it; with "reduce motion" nothing moves; the page reads in order with
     CSS off; every link and the clip can be reached and used with the keyboard, with a visible focus mark.
  7. Each page has a title, a description, `og:title`, `og:description`, `og:image` (1200 × 630), `og:url`,
     `og:locale`, a canonical address and `hreflang` links to its other language.
  8. Store badges appear only when their link is set in `website/site.json`; with no link set, no badge file is in
     the built site and the beta note stands in their place.
  9. The media can be made again with one documented command per language and device kind, from the app at a named
     commit.
- **Non-goals:** a web version of the app or a demo that runs in the browser; a blog, a newsletter, a contact
  form, comments, a search; analytics of any kind, also "privacy-friendly" ones; the figures' voices in the clip; an `<audio>` player or background music on the page; the final logo
  and its press downloads (the `TASKS.md` line "Logo, app icon and store graphics"); store screenshots and the Play
  feature graphic (same line; the capture script of T5 can be reused for them later); the redirect domains; new legal
  wording (the legal pages keep their text; only header, footer and stylesheet change); a change to how the
  Impressum's values reach the build (`fix/impressum-from-secrets`); a site generator, Node tooling or a template
  language.

## Repository and architecture
**Evidence (at the baseline):**
- `website/`: 11 HTML pages and `style.css`, stage 1; `website/README.md` holds the owner's steps.
- `scripts/build_website.py`: copies `website/` to `build/website/`, fills `{{field}}` and keeps
  `<!--if:FIELD-->…<!--end:FIELD-->` blocks only when FIELD is not empty (`fill`), today from
  `assets/legal/impressum.json`. An unknown field is an error.
- `scripts/check_website.py`: builds into a temporary folder and checks it (`check_site`); forbids `<script>`,
  `<iframe>`, event handlers and inline styles; outside links only to `LINK_ALLOWLIST` (the stores are already in
  it); `PAGE_PAIRS` names the page pairs. Both scripts have `--self-test`; `ci.yml` (job `checks`) and
  `.github/workflows/pages.yml` run them.
- `.github/workflows/pages.yml`: builds on every change under `website/**`, deploys `main` once `PAGES_ENABLED` is
  set. GitHub Pages sets no custom response headers.
- The look: `docs/design-system.md` (sections 2, 3, 5, 8 and 13) and, once the batch has run, `assets/themes/`
  (definitions; fonts in `assets/themes/fonts/<Family>/` with `LICENSE.txt` and `credits.txt`, plan
  [themes-module](m5-themes-design-1-themes-module.md)) and the provisional app icon's render script (plan
  [audience-icons-logos](m5-themes-design-14-audience-icons-logos.md), which leaves the website out).
- Made-up pictures: `assets/samples/` (pack 2: 8 drawings with cut-outs `sample-<name>-<n>.png`, 9 stage sets, 11
  stories in German and English) and `test/fixtures/drawings/photos/` (CC0, `LICENSE-images.md`).
- Screenshots from the app: `IntegrationTestWidgetsFlutterBinding.takeScreenshot` through
  `test_driver/integration_test.dart`, which writes `$SCREENSHOT_DIR/<name>.png`;
  `integration_test/support/start_app.dart` starts the app with `appOverrides()`; the app's language is
  `appLanguageProvider` (`lib/app/app_language.dart`). `.github/scripts/write_test_entry.sh` takes only
  `integration_test/*_test.dart`, so a file in a subfolder is never part of the CI suite.
- On the owner's machine: `cwebp` is installed; `ffmpeg` and `fonttools` are not (Authority).

**Design.**

1. **Still plain HTML and CSS.** No script on any page, as in stage 1; the check keeps forbidding it. Shared
   header and footer stay written out in each page (11 → 15 pages; a template step would have to touch
   `build_website.py`'s filling, which another change is editing). The executor may add **one** inclusion step to
   `build_website.py` (`<!--include:NAME-->` replaced by `website/_parts/<lang>/NAME.html`, before `fill`) if
   writing the header out fifteen times proves error-prone; then `_parts/` is not copied to the output and the
   self-test covers it.
2. **The look** (the mock-up is the reference for layout and tone, the design system for values):
   - light: the kids' preset (theme Zeichenblock, coloured pencil): ground `#FBF8EF`, ink `#2B2433`, the five
     palette colours; dark (`prefers-color-scheme: dark`): the teens' preset's colours (Nachtmarker): ground
     `#0D0D11`, ink `#F2F2F7`, the four neon colours, used for strokes and large headings only;
   - all colours are custom properties in one `:root` block of `website/style.css` plus one dark block; the check
     compares `--ground`, `--ink` and the palette tokens with the presets' definition files in `assets/themes/`
     (as plan themes-module delivered them), so the site can't drift from the app unnoticed;
   - primary action: a torn paper strip (a white shape with a torn edge by `clip-path`, slightly turned, a soft
     shadow, no outline rule), at least 64 px high; in dark a written neon label on a dark strip;
   - headings in the kids' reading font, each main heading with a drawn pencil line under it; the paper's tooth, the
     pencil line and the pencil fill are made by SVG filters (turbulence), not by picture files, and not by the
     app's painter (the site has no code to run it): a look-alike, said so in the README;
   - figures lie on the page with the theme's soft shadow; in dark with the sticker edge (a white rim);
   - steps are slips of paper lying slightly askew; the privacy promise is a sheet held by a scrap of tape;
   - the legal pages use the same header, footer, fonts and ground, and nothing else: one column of at most 70
     characters, no figures, no turned elements;
   - motion: only the figures on the hero's still sway a little; off with `prefers-reduced-motion: reduce`.
3. **Fonts**, files of the site, never from another server:
   - headings and labels: **Schoolbell** (Apache-2.0); running text: **Playpen Sans** (OFL-1.1), 400 and 600;
   - made by `tool/website/subset_fonts.py` from the files in `assets/themes/fonts/` as WOFF2 subsets (Basic Latin,
     Latin-1, `ẞ`, `„ “ ” ‚ ‘ ’ – … ·`), committed in `website/fonts/` with each font's licence text and credit
     beside it; `font-display: swap`; a system fallback stack with a rounded hand-like face first;
   - if a font's licence header declares a Reserved Font Name, the subset (a changed font under OFL-1.1) carries
     our own family name inside the file and in the CSS, and its credit names the original;
   - the footer of the imprint page credits both fonts with their licences.
4. **The switch for the stores:** `website/site.json`:
   ```json
   { "appStore": "", "googlePlay": "", "fdroid": "", "beta": "1" }
   ```
   `build_website.py` adds these four values to the fields it fills, so `<!--if:appStore-->…<!--end:appStore-->`
   keeps a badge only when its link is set, and `<!--if:beta-->` keeps the beta note. A field name that the
   Impressum also has is an error. This plan adds a second source of fields and changes nothing about where the
   Impressum's values come from. Badge files (`website/badges/<store>-<lang>.svg`) are copied to the output only
   when their store's link is set.
5. **Media and where each picture comes from:** `website/media/media.json` lists every picture, clip and font file
   of the site: path, kind (`figure`, `screenshot`, `poster`, `clip`, `og`, `icon`, `texture`, `badge`, `font`),
   width and height, bytes, and its `source`: for a figure the sample pack file (`assets/samples/drawings/…`); for a
   capture the capture's name, language, device and the app's commit; for a badge the store. The check fails on a
   media file that is not listed, on a `source` outside `assets/samples/`, `test/fixtures/drawings/photos/`,
   `capture`, `own` (drawn for the site, e.g. the paper texture), `themes` (fonts, the icon) or `store`, and on a
   figure whose source file does not exist. This is the site's guard for "no real drawings".
6. **Content-Security-Policy**, as the first element after `<meta charset>` on every page (GitHub Pages can't send
   it as a header; `frame-ancestors` and reporting don't work from a `<meta>`, which the README says):
   ```html
   <meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'self'; img-src 'self'; media-src 'self'; font-src 'self'; base-uri 'none'; form-action 'none'">
   <meta name="referrer" content="no-referrer">
   ```
   So no `data:` picture and no inline style anywhere: the paper texture and the SVG filters live in files or as
   inline `<svg>` elements styled from `style.css`.
7. **Budgets** (bytes of the built site; checked):

   | What | Limit |
   |---|---|
   | one HTML page | 100 KB |
   | `style.css` | 40 KB |
   | fonts, all files together / one file | 150 KB / 60 KB |
   | a decoration figure / all of them | 25 KB / 200 KB |
   | a phone screenshot (720 px wide) / a tablet screenshot (1440 px wide) | 120 KB / 220 KB |
   | the clip's still (960 × 540) | 80 KB |
   | an Open Graph picture (1200 × 630, JPEG) | 200 KB |
   | a clip file (960 × 540, at most 30 s, 24 frames a second), its music included | 2.5 MB |
   | the music inside a clip file (mono, about 64 kbit/s: Opus in WebM, AAC in MP4) | 300 KB |
   | home without the clip: the page, the stylesheet, the fonts and every picture it names | 900 KB |
   | any other page, the same sum | 350 KB |
   | the whole built site | 15 MB |

   Pictures are WebP (the Open Graph picture JPEG, crawlers read little else); every `<img>` has `width`, `height`
   and `alt`; pictures below the first screen have `loading="lazy"`.
8. **The clip:** `<video controls preload="none" poster="…" width="960" height="540">` with a WebM (VP9) and an
   MP4 (H.264) source, no `autoplay`, no `loop`; its only sound is the music of Design 9; one clip per language, because the captions are in
   the picture; under it the lines of the clip as text in a `<details>` element, and one sentence saying that the
   app speaks the lines aloud.

9. **The clip's music** (owner, 2026-12-26): a light music-box tune of our own, written by a script.
   - `tool/website/music_box.py` (Python's standard library only: `wave`, `math`, `struct`, a fixed seed) writes
     `build/website-media/music.wav` from a list of notes in the script: an **original** melody of the clip's
     length in a major key at a walking pace, a music-box voice (a sine with a few quickly fading overtones and a
     soft pluck at the start of each note), a second quieter glockenspiel line, nothing else; no existing tune is
     quoted, also no folk song or lullaby. The same run gives the same file, byte for byte.
   - It fits the clip, not the other way round: the tune is as long as the clip (at most 30 s), fades in over 1 s
     and out over the last 2 s, and does not loop. Level: quiet, peaks at most −6 dBFS, about −23 LUFS, so it sits
     below a phone's usual media level; no words, no voices.
   - The music is in the clip's files only (one mono track); the page has no `<audio>` element and nothing that
     plays without the visitor pressing play on the video's own controls. Under the clip one sentence says that it
     has quiet music and that in the app the figures speak their lines.
   - Licence: the tune and its recording are the project's own and dedicated to the public domain under CC0 1.0,
     like the made-up drawings; `tool/website/music_box.py` carries the repository's licence. The WAV is not
     committed; the script and the clips are.
   - Manifest: `media.json` gets one entry of kind `music` (source `own`, `script: tool/website/music_box.py`,
     `licence: CC0-1.0`, seconds, the WAV's SHA-256), and each clip entry names it in `music`. The check
     (T1) fails on a clip without a `music` entry or with one whose licence is not `CC0-1.0`, `public-domain` or
     `CC-BY-4.0`; a `CC-BY` entry also needs `attribution` and `licenceUrl`, and that attribution's text on the
     press page and the imprint. So a later swap to a recorded track stays checked.

```mermaid
flowchart LR
  pack["assets/samples (made-up pack)"] --> cap["integration_test/capture/website_media.dart (new)"]
  themes["assets/themes: definitions, fonts"] --> sub["tool/website/subset_fonts.py (new)"]
  cap --> med["scripts/website_media.py (new): convert, crop, encode, manifest"]
  pack --> med
  sub --> site["website/ (changed): pages, style.css, fonts, media, media.json"]
  med --> site
  cfg["website/site.json (new): store links, beta"] --> build["scripts/build_website.py (changed): second field source"]
  imp["Impressum values (unchanged mechanism)"] --> build
  site --> build
  build --> check["scripts/check_website.py (changed): budgets, alt, contrast, sources, CSP"]
  build --> pages["pages.yml (unchanged) → kritzeltheater.app"]
```

## Decisions
| # | Decision | Choice | Why / alternative rejected | Source |
|---|---|---|---|---|
| 1 | Technology | Plain HTML and CSS, no script, the two existing Python scripts extended | The privacy promise is easiest to keep and to check when no script exists; a generator (Astro, Eleventy, Jekyll) would bring Node or Ruby tooling and a second licence check for 15 pages | repo, owner's proposal ("keep the build and check scripts") |
| 2 | Which look | Light = the kids' preset (the app's default), dark = the Nachtmarker colours; no look chooser | A chooser needs a script or four copies of each page; the default preset is what most families see | design system §2 |
| 3 | Fonts | Schoolbell for headings, Playpen Sans for running text, both self-hosted subsets | Schoolbell alone tires on long legal pages; Playpen Sans is the app's reading font for grown-ups, has every German letter and two weights. The app's rule "no two presets share a font" is about presets, not the site. Rejected: system fonts only (the site would not look like the app) | design system §2, §13; this plan |
| 4 | How the look is painted | SVG filters and CSS, a look-alike of the coloured pencil | The app's painter is Dart; pre-rendered heading pictures would need one per language and text change and hide text from readers | this plan |
| 5 | Figures as decoration | Cut-outs of the sample pack, listed in the manifest with their source | They are the app's own output on made-up drawings; drawings made only for the site would look like the app less | owner ("made-up figures"), hard rule |
| 6 | Screenshots and clip come from | a capture target run by a script on this machine's iOS simulators (an iPhone and an iPad), committed as files | The simulator gives a clean status bar (`simctl status_bar override`) and a video recording (`simctl io recordVideo`); CI's Android emulators are too slow for an even clip, and the integration tests' screenshots show test states, not presentable ones. Rejected: capturing in CI (macOS runners only nightly, and slow) | repo, `CLAUDE.local.md` |
| 7 | The clip's sound | Quiet music of our own, a music-box tune written by `tool/website/music_box.py`, dedicated CC0; no voices; captions in the picture and the lines as text beside it | The owner asked for music that fits, free or generated. A tune written by a script is fully ours, so no licence can turn out different than read, it is made again by one command, costs nothing, and its length and mood are cut to the clip; the app's own sounds are made the same way (design system §7). Rejected: a public-domain or CC0 recording from a free library (FreePD and the like): each track's licence page must be read and kept as evidence, such sites have changed their terms and addresses before, and the track must be cut to 30 s; no candidate was checked for this plan. Rejected: CC-BY tracks (a credit on the site forever), AI music services (accounts, money, unclear rights). The voices stay out: the simulator's recording has no sound | owner (2026-12-26), this plan |
| 8 | Store badges | The stores' official artwork, unchanged, behind `site.json`; added by the owner once a listing exists | The owner asked for official badges; their rules forbid changing them, so they are not drawn in the site's style. Until then the beta note is the main action | owner's proposal |
| 9 | Press | A small page: what the app is in three sentences, facts (platforms, languages, licence, who makes it, beta state), the screenshots and the clip to download, the contact address; no logo download until the final logo | It costs little once the media exist and answers what a journalist or blogger asks first | this plan |
| 10 | Help | The existing help page grows a questions-and-answers part with `<details>` elements (no script), same address | The store listings link to it; one place for help | repo |
| 11 | Favicon | The provisional owl icon from plan audience-icons-logos, as `favicon.svg` or 32 px PNG and a 180 px touch icon | The site should not ship without one; the final one comes with the final logo (its `TASKS.md` line) | this plan |
| 12 | Media in git | The made media are committed in `website/media/`; made again only when the look changes | Pages builds on Linux without simulators; the budget keeps the site at 15 MB, so each remake adds at most that to the history | this plan |
| 13 | CSP | By `<meta>`, as strict as Design 6 | GitHub Pages sends no custom headers; moving the site to a host that does is not worth a new account | repo |
| 14 | Sitemap | `sitemap.xml` with every page and its language pair, and `robots.txt` naming it, both checked against the pages | The store listings and search engines find both languages | this plan |

## Tasks
Each task ends with a commit on the branch and a line in the execution notes (`CLAUDE.md`, "stays resumable").
Adjacent tests, the scripts' self-tests and generated files may change with every task.

### T0 — Start
- Behavior: confirm the batch "Themes & design" is closed and `fix/impressum-from-secrets` is merged; create the
  worktree and the branch from `origin/main`; read `build_website.py` and `website/README.md` as they are then and
  adapt the tasks below to them (record each adjustment in the notes); read Apple's "App Store Marketing
  Guidelines" and Google's "Google Play badge guidelines" and F-Droid's badge page as they are that day and note the
  rules that differ from T7's.
- Check: `python3 scripts/check_website.py` and both self-tests pass before any change.
- Stop if: the themes batch is not closed (no `assets/themes/fonts/`), or the Impressum change is not merged.

### T1 — The check's new rules, first
- Behavior: `scripts/check_website.py` gets the rules below, each with a self-test case that fails without it; the
  rules that the stage-1 pages can't meet yet are switched on by the task that makes them true (a list
  `PENDING_RULES`, empty at the end of T8).
  - references: `srcset`, `poster`, `<source src>`, `<video src>`, `<use href>` count as resources; `<meta
    http-equiv="refresh">` and `<base>` are forbidden; `data:` and `blob:` addresses are forbidden; absolute
    addresses of the site's own origin (`https://kritzeltheater.app/`) are allowed only in `canonical`, `hreflang`
    links, `og:url`, `og:image` and the sitemap, and must point at a file that exists;
  - the CSP `<meta>` of Design 6, word for word, right after the charset; the referrer `<meta>`;
  - every `<img>`: `alt` present, `width` and `height` present and equal to the file's size or the same ratio;
    an `<img>` inside `<figure>` or with the class `shot` has a non-empty `alt`;
  - every `<video>`: `controls`, `preload="none"`, `poster`, at least one `<source>`; no `autoplay` and no
    `loop`; a `<details>` with its lines follows it; no `<audio>` element anywhere;
  - music: the manifest rules of Design 9 (kind `music`, licence, attribution), with self-test cases for a clip
    without music, an unknown licence and a `CC-BY` entry without its credit on the site;
  - head: `description`, `canonical`, `hreflang` to the other language and back, `og:title`, `og:description`,
    `og:image`, `og:url`, `og:locale`;
  - `PAGE_PAIRS` gains `presse.html`/`press.html`; `404.html`, `robots.txt` and `sitemap.xml` exist, and the
    sitemap lists exactly the pages;
  - budgets of Design 7 (a table `BUDGETS` in the script);
  - the manifest of Design 5 (every media file listed, sizes and bytes true, sources allowed and existing);
  - contrast: a table `CONTRAST_PAIRS` (text token, ground token, least ratio) checked with the WCAG formula on the
    values of the light and the dark block of `style.css`; a colour used in `style.css` outside the two token blocks
    fails;
  - the preset comparison of Design 2 (tokens against `assets/themes/`); if the definitions can't be read by a
    plain script, the values are a table in the check and the notes say so;
  - CSS: any `animation` or `transition` needs a `prefers-reduced-motion: reduce` block that switches it off; no
    `@font-face` outside `website/fonts/`; `:focus-visible` is styled;
  - stores: a set link is `https` on its store's host; its badge files exist in both languages; the trademark lines
    of T7 are in the footer; with no link set, no badge file is in the built site.
- Paths: `scripts/check_website.py`.
- Check: `python3 scripts/check_website.py --self-test` → every case ok; `python3 scripts/check_website.py` → 0
  problems (pending rules off).

### T2 — Fonts
- Behavior: `tool/website/subset_fonts.py` (Design 3) writes the subsets, their licence texts and credits and the
  fonts' manifest entries; it is run once and its output committed; the script prints the glyph list and fails if a
  German letter or a listed mark is missing from a font.
- Paths: `tool/website/subset_fonts.py`, `website/fonts/**`, `website/media/media.json`.
- Check: the script's second run changes nothing; the font budget rule passes.

### T3 — Stylesheet and page frame
- Behavior: `website/style.css` rewritten along Design 2 with the tokens, both themes, the strip, slip, sheet,
  stage, shot and legal-page styles, focus marks, print styles for the legal pages (no ground texture, black on
  white); header and footer on every page (brand, the pages, the language link to the same page in the other
  language, the footer's legal links, the source link, the "no cookies" sentence, the font credits link); the CSP
  and head tags of T1 on every page. The legal pages' main text is not edited.
- Paths: `website/style.css`, `website/**/*.html`, `website/media/paper.svg` (or the filter inline).
- Check: `python3 scripts/check_website.py`; a `git diff --word-diff` of the four legal pages per language shows
  changes only in `<head>`, header and footer; the pages at 360, 768 and 1280 px width in light and dark (headless
  Chrome screenshots into `build/website-shots/`, looked at by the executing session; not committed).

### T4 — Decoration figures
- Behavior: `scripts/website_media.py figures` reads `website/media/figures.json` (sample drawing, figure number,
  height in px, a short name) and writes the WebP cut-outs with `cwebp` and their manifest entries. The set: about
  ten figures that read well small on light and dark, chosen by the design session from the sample pack; none whose
  cut-out has a visible mistake.
- Paths: `scripts/website_media.py`, `website/media/figures.json`, `website/media/fig/*.webp`,
  `website/media/media.json`.
- Check: a second run changes nothing; the figure budgets and the source rule pass; `python3
  scripts/website_media.py --self-test`.

### T5 — Screenshots, the clip, the Open Graph pictures
- Behavior:
  - `integration_test/capture/website_media.dart`: starts the app through `start_app.dart` with the sample pack,
    the kids' look, the language from `--dart-define=KRITZEL_CAPTURE_LANG=de|en`, hints and first-run notes off;
    takes the screenshots below with `takeScreenshot`; makes no AI call (the network guard's rule holds: nothing
    leaves the device). It is not a test of the suite (subfolder; `write_test_entry.sh` skips it) and asserts only
    that each screen it captures is the one it means.
  - screens: phone portrait: home; the library's Figures tab; "Create a story"; a figure's page; tablet landscape:
    the stage in the middle of the sample story "knights" with a caption; the library's Stories tab. The home page
    shows three phone screenshots and the tablet stage; the press page offers all six.
  - `integration_test/capture/website_clip.dart`: plays the sample story "knights" (or the shortest sample story
    that shows two figures talking and one move) on the iPad simulator in landscape with captions; prints the
    stage's rectangle and the start and end marks to the log.
  - `scripts/website_media.py capture --lang de|en --device phone|tablet`: picks the simulator
    (`.github/scripts/pick_simulator.py`), sets the clean status bar, runs `flutter drive` with `SCREENSHOT_DIR`
    under `build/website-media/`, for the clip records with `xcrun simctl io <udid> recordVideo --codec=h264`,
    then crops to the stage, cuts to at most 30 s, scales to 960 × 540 at 24 frames a second, drops the
    recording's own sound track, runs `tool/website/music_box.py` for the clip's length and lays its WAV under the
    picture (Opus in WebM, AAC in MP4, mono, about 64 kbit/s, the fades of Design 9), and encodes WebM (VP9) and
    MP4 (H.264, `yuv420p`, `+faststart`) with `ffmpeg`, lowering quality step by
    step until the budget holds; takes the still from the clip; makes the Open Graph picture per language (the
    tablet stage capture cut to 1200 × 630, JPEG); converts screenshots with `cwebp`; writes the manifest entries
    with the app's commit.
  - the outputs are committed; `build/website-media/` is not.
- Paths: `integration_test/capture/*.dart`, `scripts/website_media.py`, `tool/website/music_box.py`,
  `website/media/**`.
- Depends on: T4 (the script), the themes batch's screens.
- Check: `python3 scripts/website_media.py capture --lang de --device phone` (and `en`, `tablet`) finish without
  error on this machine; every budget rule passes; the executing session looks at each screenshot and the clip's
  first, middle and last frame: only sample-pack content, no debug banner, no placeholder name, the right language;
  `python3 tool/website/music_box.py --self-test` (two runs give the same bytes; the peak and the fades are as
  Design 9 says); the executing session measures the clip's loudness with `ffmpeg`'s `ebur128` and notes it. How the
  tune sounds is the owner's to judge (deferred acceptance).
- Stop if: a screen shows anything not from the sample pack, or the clip can't meet 2.5 MB at a quality where the
  captions stay readable (then shorten the clip, and note it).

### T6 — The pages' content
- Behavior, German and English with the same content (the stage-1 wording is the base; German first, then English;
  short, direct sentences; "ihr" in German):
  - **home** along Acceptance 2 and the mock-up; the audiences as three short blocks plus one line on the extra
    rules (the stage-1 table's content, shortened); the two ways to the AI in one paragraph with a link to help;
  - **help** (`de/hilfe.html`, `en/support.html`): the existing content, then questions and answers in `<details>`:
    does it work without the internet; what does the AI see; what does it cost; which devices; my figure was cut
    wrong; the voice sounds odd; how do I delete everything; where is my invite code; how do I report a problem;
    each answer checked against the app and the privacy policy, none promising what the app doesn't do;
  - **press** (`de/presse.html`, `en/press.html`): Decision 9;
  - **root** `index.html`: the language chooser in the new look, both languages on one page, no redirect;
  - **`404.html`**: both languages, links to the two home pages;
  - `sitemap.xml`, `robots.txt`; the favicon and touch icon (Decision 11).
- Paths: `website/**`.
- Check: `python3 scripts/check_website.py`; `flutter test test/app/about_screen_test.dart` and `python3
  scripts/check_store_texts.py` still pass (the linked addresses exist); each page read aloud once by the executing
  session with VoiceOver or checked with the accessibility tree of headless Chrome: headings in order, the clip's
  controls named, decoration silent.

### T7 — The store switch and the badge slots
- Behavior: `website/site.json` and its reading in `build_website.py` (Design 4), with self-test cases (a set link
  keeps its block and copies its badge; an empty one drops both; a clash with an Impressum field fails). On home and
  in the footer of the home pages: one block per store with `<a href="{{appStore}}"><img src="../badges/app-store-de.svg" …></a>`
  and the like. Rules built into the layout and the check, to be confirmed against the guideline pages read in T0
  (they win where they differ):
  - official artwork only, in the page's language, unchanged in colour, shape and proportion;
  - clear space of a quarter of the badge's height on every side; at least 40 px high; all badges shown at the same
    height; the Google Play badge never smaller than another store's;
  - each links to the app's own listing in that store;
  - the footer carries the trademark lines when a badge shows: "Apple and the Apple logo are trademarks of Apple
    Inc. App Store is a service mark of Apple Inc." and "Google Play and the Google Play logo are trademarks of
    Google LLC.", in the wording the guideline pages give for each language;
  - `website/badges/README.md`: the files are the stores' property under their own terms, not under the
    repository's licence; where each was downloaded and when.
  The badge files themselves are not added by this plan (owner's step 2).
- Paths: `scripts/build_website.py`, `website/site.json`, `website/de/index.html`, `website/en/index.html`,
  `website/badges/README.md`, `scripts/check_website.py` (store rules on).
- Depends on: the Impressum change merged; T1.
- Check: both scripts' self-tests; a local build with a made-up link and a placeholder file in a temporary copy
  shows the badge and drops the beta note's lead position; the committed state builds with no badge.
- Stop if: reading the fields needs a change to how the Impressum's values arrive.

### T8 — Docs and close
- Behavior: `website/README.md` rewritten for stage 2 (build, check, how to remake fonts, figures, captures and the
  clip, the media rules, the CSP's limits, the owner's steps below); `CLAUDE.md` "Build & test" gains the
  `website_media.py` line; `TASKS.md`: this line ticked, the owner's steps added under the beta steps, the favicon
  note on the logo line; `docs/log.md`; `document-with-okf` as an impact check (the architecture's context view
  names the website; update what it finds); `PENDING_RULES` is empty.
- Paths: `website/README.md`, `CLAUDE.md`, `TASKS.md`, `docs/**`.
- Check: the OKF validator and every gate under Verification.

### T9 — Deliver
- Behavior: `/code-review` at medium effort on the branch, confirmed findings fixed; PR `feat(website): the site in
  the app's look (stage 2)` with the description from `pr-summary` (what was delivered, decisions, deviations,
  checks, the owner's steps, screenshots of home in both themes at phone and desktop width); CI green; merge with a
  merge commit; the `Done` line as in `CLAUDE.md`. The merge to `main` deploys the site if `PAGES_ENABLED` is set:
  that is the existing workflow's doing and is expected.
- Check: after the deploy, `curl -sI https://kritzeltheater.app/de/` → 200, and the eight linked addresses → 200.

## Verification
- Gates: `python3 scripts/build_website.py --self-test`, `python3 scripts/check_website.py --self-test`, `python3
  scripts/check_website.py`, `python3 scripts/website_media.py --self-test`, `python3 scripts/check_spdx.py` (the
  new scripts and Dart files carry the header), `python3 scripts/check_store_texts.py`, `python3
  scripts/check_release_texts.py`, `python3 scripts/check_boundaries.py`, `dart format --output=none
  --set-exit-if-changed lib test integration_test test_driver`, `flutter analyze`, `flutter test`
  (the capture files must analyze; the no-real-drawings guard must pass), the OKF validator on `docs`.
- CI: `checks` and `Pages` (build job) green on the PR; the platform run is the usual one (the capture files are
  compiled by `flutter analyze` only, never run in CI).
- By eye, by the executing session: T3, T5 and T6's looks; in the PR as screenshots.
- Deferred to the owner: reading both home pages on a phone and a desktop in light and dark; the clip on an iPhone
  and an Android phone, and whether its tune fits (a changed note list is a small follow-up, no new revision); a link preview (paste the address into a messenger) once deployed.

## Owner's steps
1. Before the run: nothing. The plan installs two development tools on this machine
   (Authority).
2. Once a store listing exists: download that store's official badge in German and English from Apple's App Store
   marketing resources, Google's Play badge page or F-Droid's badge page (accepting the store's terms is the owner's
   act), save them as `website/badges/app-store-de.svg`, `app-store-en.svg`, `google-play-de.svg`, … , enter the
   listing's address in `website/site.json`, and push; the check tells what is missing. When the public release
   replaces the beta, set `"beta": ""`.
3. After the trademark search: the final logo replaces the favicon and joins the press page (the logo line in
   `TASKS.md`).
4. Unchanged from stage 1: the Impressum's values, Pages and the DNS records.

## Risks
| Risk | What limits it |
|---|---|
| The themes batch delivers other names, files or screens than this plan assumes | T0 adapts the plan to what was delivered and records it; the tokens' check reads the delivered definitions |
| The site's look-alike pencil looks cheaper than the app's painter | The design session compares both side by side; where a filter fails (Safari renders SVG filters slower and a little differently) the heading keeps a plain coloured line, which still passes every rule |
| SVG turbulence filters cost time on old phones | Filters only on small elements (lines, numbers, one floor shape), the paper tooth as one small tiled file; checked on a throttled headless run in T3 |
| A capture shows something that must not be public | Only the sample pack is installed in the capture; the session looks at every file; the manifest names each source; the guard test and the source rule run in CI |
| Remade media bloat the repository | Budgets; remake only on a look change; one commit per remake |
| The tune sounds thin or childish in the wrong way | A second voice and soft overtones; the PR links the WAV as a build artifact for the owner to hear before the merge; the notes are a list in one script, quick to change |
| The clip does not play on an old browser | Two formats and the still; the lines as text; nothing on the page depends on the clip |
| A store's badge rules differ from T7's | T0 reads them first; they win; the owner adds the artwork himself |
| A subset font breaks OFL's naming rule | Design 3's rename when a reserved name is declared; licence and credit beside each file |
| The CSP as `<meta>` breaks something GitHub Pages injects | Pages injects nothing into static files; T9's check after the deploy; the policy is one line to relax |
| The Impressum change lands differently than expected | T0 reads it first; T7 stops instead of touching it |
| Long German words break the torn strips and slips at 320 px | T3 checks 360 px and the text scale of 200 %; strips take two lines |

## Authority
Edits to `website/**`, `scripts/build_website.py`, `scripts/check_website.py`, `scripts/website_media.py` (new),
`tool/website/**` (new), `integration_test/capture/**` (new), `website/README.md`, `CLAUDE.md` ("Build & test"),
`TASKS.md`, `docs/**`, and adjacent tests; the listed local checks and their ordinary outputs under `build/`.
Budget **0 USD**: no AI call, no paid service, no larger runner.

Agreed extensions (covered by the approval of this revision):
- **Installs on this machine, development tools that never ship:** `brew install ffmpeg` (crop and encode the
  clip; a GPL build, used as a tool only, nothing of it is in the site) and `.venv/bin/pip install fonttools
  brotli` (MIT; font subsets). No dependency of the app changes; `pubspec.yaml` and the lockfiles stay as they are.
- **Remote reads:** the three stores' badge guideline pages (T0); `curl` of the deployed site (T9).
- **Local simulators:** an iPhone and an iPad simulator on this machine for T5; keep 10 GB of disk free.
- **VCS and delivery:** branch `feat/website-stage-2`, commits, push, a pull request, merge once green, as in
  `CLAUDE.md` ("Batch pipeline"); the merge triggers the existing Pages deploy.

Not authorized: store accounts or listings, downloading or committing store artwork, DNS or repository settings,
secrets, the Impressum mechanism, a new host, any analytics.

Blocking questions: none.

## The owner's answers (2026-12-26)
"w2. can you add some music? free or generated? something that fits the content? the rest as recommended"

1. Two tools installed on the Mac (`ffmpeg` by Homebrew, `fonttools` in the repository's `.venv`): **yes**.
2. The clip: **with music** instead of silent: Decision 7 and Design 9 (a music-box tune of our own, written by a
   script, CC0). Still no voices; a clip with the figures' voices would need a real-device recording and can follow
   later without changing the page.
3. Fonts: Schoolbell for headings and Playpen Sans for text, as in the mock-up: **yes**.
4. A small press page, no logo download until the final logo: **yes**.
5. Official store artwork in the public repository, marked as the stores' property: **yes**.
6. Dark mode in the night-marker colours: **yes**.

## Review
Revision 1 — self-review against the plan contract (stranger test); scope approved by the owner 2026-12-26.
Revision 2 (2026-12-26) — the owner's answers recorded; the clip gets music (Decision 7, Design 9, the budgets,
T1, T5); self-review again. The music's route was decided without reading any music library's licence pages: the
chosen route needs none. Not independently reviewed. No architecture
check with `isaqb-software-architect`: no module, interface, data ownership or ADR is touched.
