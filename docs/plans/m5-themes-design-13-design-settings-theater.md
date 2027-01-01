---
type: Plan
title: "M5 · Themes & design · 13/15 · The look on settings and around the stage"
description: "Ninth plan of the batch: the last screens. The settings hub and its pages (sound and speech, AI settings with the model picker, stage settings, licences, the developer page), the parent gate, and the theater: the frame around the stage, its controls, the show choice, 'Try on stage', and captions in the preset's reading font with a stage setting to override it. Revision 3: bottom subtitles and speech bubbles in the look, see-through (soft, solid or text only), at most two lines (bubbles three) with longer lines in pages, the subtitle hanging under the picture in the black frame where there is one, bubbles placed off figures and faces, a caption background setting. The stage itself stays unthemed. Looks at U35 again."
tags: [plan, themes, design, settings, theater, ai_access, audio, captions, speech-bubbles, accessibility, usability, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-24T20:00:00Z }
contract_version: 3
plan_id: design-settings-theater
milestone: M5
batch: "Themes & design"
revision: 3
mode: detailed
baseline: 06016929
approved: "owner, 2026-12-25 (batch questions 1 to 6 and OFL-1.1: yes); revision 2 of the batch approved by the owner 2026-12-26 ('7. till 8. as recommended'; ADR-0032 to ADR-0035 accepted, story format v7); revision 3 (captions and bubbles in the look, 2026-12-26): its four questions answered by the owner 2026-12-26 (C1 'its not terrible, add it as an option', C2 'yup', C3 'yes', C4 'okay')"
---
# M5 · Themes & design · 13/15 · The look on settings and around the stage

Ticket: none. `TASKS.md`, M5, batch "Themes & design", line 13. Inputs: the [design system](../design-system.md)
(sections 9, 10 and 12), plans 1 to 12 as delivered (plan 10's "Conversion steps for a screen" and "Checks for a
converted screen" hold here), [ADR-0007](../architecture/adr/0007-theater-stage.md) (the fixed stage),
`docs/modules/theater.md` (stage settings, the caption style), the
[UI/UX exploration](../evaluations/ui-exploration-story-spike.md) (U35), and the batch "Easy AI access & content
safety" as merged (the AI settings' audience section, the maths parent gate, Kritzel AI and the subscription
pages, "About and legal").

Mode **detailed**: two new stage settings (persisted preferences, no story format) and the theater's frame on every
device. No diagram: the settings are read by one overlay; the rest takes existing components.

**The owner's feedback on captions (2026-12-26, verbatim):** "the subtitles in the theater should not hide too much of
the scene and also ideally be in the style of the ui theme. the speech bubble style and font should fit the theme and
bottom subtitles too. Both should probably also have a transparent background so as not to hide too much of the scene.
put fable on it". Revision 3 answers it in [Captions and speech bubbles](#captions-and-speech-bubbles-revision-3),
Decisions 5 to 12 and T4; the mock-up is a private page of the owner's (not in the repository; it shows only the
made-up drawings of `test/fixtures/drawings/photos/`).

**When and where:** after plan 12 is merged; worktree `../kritzel-theater-next`, branch
`feat/design-settings-theater`. Open layout questions go to a session running on Fable, as in plan 10.

## Outcome and scope
- **Outcome:** no screen of the app is plain Material any more. The parents' area behind the gate is calm and
  always looks the same; the theater has a frame that belongs to the look, and its captions use the preset's font.
- **Acceptance:**
  - the settings hub and every page reached from it (Look, Language, Stage, Sound and speech, AI with the model
    picker, the audience and the provider pages that exist by then, "What the AI asked for" entry, About and legal,
    Licences, Developer in developer builds) use `ScreenHeading`, drawn icons and themed lists inside
    `ParentAreaScope` (Decision 3); long explanations in the reading font;
  - the parent gate's maths question sits on a `PaperDialog`, usable in phone landscape with the number pad open;
  - the theater: the frame around the stage stays black (`#000000`, plan lights-quick-wins; the owner on question
    C2, 2026-12-26: "yup"; revision 1's line that the letterbox bars carry the theme's ground is dropped), the
    controls (play, pause, skip, close, captions) are drawn icons that fade after three seconds, the "turn the
    device" hint on an iPad in portrait is a drawn note; nothing of the frame overlaps the 1600 × 900 stage;
  - revision 2: the end of a show offers "Play again", "Edit" and "Made together" (plan 9) as drawn actions on
    the frame, outside the stage;
  - captions use the preset's reading font by default; Stage settings → "Caption font" offers "As the look" and
    each bundled reading font; a `child`-audience or any other story plays with the same captions' size rule as
    today (5 % of the stage height, the system text size counted up to 1.3 times); the caption style's existing
    choice (bottom band or speech bubble, `theater.caption`) keeps working. (Revision 2 named "size, background"
    as existing options; the code has neither. Revision 3 adds the background.)
  - revision 3, captions and bubbles in the look (the rules in
    [Captions and speech bubbles](#captions-and-speech-bubbles-revision-3)):
    - a bottom subtitle is as wide as its text, at most 20 units of text wide (a unit is 5 % of the stage height; 56 %
      of the stage, about 42 characters) and two lines high; a bubble at most 14 units wide and three lines high; no text is ever cut:
      a longer line is shown in pages;
    - with the default background a paper-coloured plate or bubble is 60 % opaque and a dark one 70 %; the text
      is fully opaque and has a halo in the plate's colour; "Solid" is 94 %; "Text only" has no plate and no bubble fill: the letters carry an
      opaque outline in the plate's colour, 0.10 of the font size on each side, and a soft shadow of the same
      colour behind it, and a bubble keeps its outline and tail; the device's high-contrast setting gives
      "Solid" whatever is chosen;
    - contrast, tested by computing it for each bundled preset in both tones: the text against its plate laid
      over pure black and over pure white is at least 4.5 : 1 (expected worst case 4.62 : 1); with "Text only" the text against its own outline is at
      least 13 : 1 in each preset and tone, and the outline is at least 0.10 of the font size wide (no promise
      about the picture beyond the outline: "Text only" trades readability for cover);
    - a light look shows the dark plate with light text in a scene whose time is night or pitch black; the
      Nachtmarker look always shows the dark plate;
    - the subtitle's top edge is 0.4 units below the picture's bottom edge when the black frame below is high
      enough, otherwise its bottom edge is 0.4 units above the screen's safe bottom edge; measured in widget
      tests: on 844 × 390 it lies on the picture, on 1180 × 820 a one-line subtitle covers at most 1 % of the stage's height and
      a two-line one at most 8 %, on 820 × 1180 any subtitle covers 0 %; the "turn the device"
      note sits below the subtitle's two-line slot;
    - the typical sample line (47 characters, with the speaker's name) covers at most 8 % of the stage as a
      subtitle on a phone in landscape (today 10.0 %), the longest page at most 11 % (today 22.2 %);
    - a bubble takes the place, among five, that covers the least of the figures on stage, heads counting four
      times; its tail points at the speaker's mouth when the figure has one, else at the head, and ends 0.25
      units outside the figure's box; it stays inside the stage box and may lie on the black beside a picture;
    - each preset's plate and bubble have the shapes of the table below, drawn by `themes` (plan 3, revision 3);
    - Stage settings → "Caption background" offers "Soft" (default), "Solid" and "Text only" with the live preview, which
      shows the family's look, not the parents' area's;
  - the figures, sets, effects and looks on the stage are pixel-identical before and after the plan (the theater's
    existing stage tests pass unchanged);
  - U35 checked on the Android phone emulator: with the frame's own close mark visible, the first system back
    either leaves the show or the remaining platform hint is documented as Android's own with a screenshot-free
    description in the PR; fixed if the fix stays inside the frame;
  - the checks of plan 10, "Checks for a converted screen"; the theater's bench (`KRITZEL_LAB=bench-all`, plan
    tablet-effects) is not slower with the frame than before the plan, on the Android tablet emulator.
- **Non-goals:** a text style stored in a story (a `TASKS.md` line: "ideally settable in the story", a format
  change); stories rendered in a preset's medium or a dark style (the owner's later idea, its own `TASKS.md` line);
  curtains (dropped by the owner, 2026-12-19); the store pages' texts.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Caption font | A stage setting `theater.captionFont` (`look` by default, or a bundled font's family name; an unknown value reads as `look`), owned by `theater` with its other stage settings; `theater`'s caption overlay asks `themes` for the preset's reading font | Owner, Q13: follows the preset, can be overridden; the stage settings own the caption style already | owner, theater module |
| 2. The stage is not themed | Only the frame outside the 16:9 stage and the overlay controls change | A story must look the same for everyone it is shared with | design system §10 |
| 3. The parents' area | Everything behind the parent gate (the settings hub and its pages) always shows the grown-ups' look with graphite as line only, whatever look the family chose, through plan 3's `ParentAreaScope`; the Look page's preview tile shows the chosen look | The round-4 settings sketch says "this area always looks the same" and the owner left that board without a note; FIRST_DRAFT's "two zones". It is not a theme per screen: it is the one fixed area behind the gate. Asked as batch question 5 | round-4 settings board, batch question 5 |
| 5. See-through by default | A new stage setting `theater.captionBackground`: `soft` (default: 60 % for a paper-coloured plate, 70 % for a dark one), `solid` (94 %) or `textOnly` (no plate, no bubble fill; the owner on question C1, 2026-12-26: "its not terrible, add it as an option"); an unknown value reads as `soft`; the device's high-contrast setting gives `solid` whatever is stored. One value for subtitles and bubbles | Owner: "a transparent background so as not to hide too much of the scene". 60 % and 70 % are the lowest steps of five at which the plate alone still gives 4.5 : 1 over any pixel (computed for the four presets: 4.62 to 5.00 for the light looks' paper plates at 60 %, 6.56 for Nachtmarker's panel and 5.06 to 5.26 for the light looks' night tone at 70 %; 50 % gives 3.3 to 3.6, a dark plate at 60 % 3.7 to 4.6). Xbox guideline 104 asks for an adjustable background, the Captioning Key prefers a translucent box. Rejected: a slider from 0 to 100 % (a setting nobody needs twice; two named values can be tested); text with an outline only as the default (thin handwriting over a busy picture; it is an option, not the default) | owner, research |
| 13. "Text only" | The letters are opaque and carry an opaque outline in the plate's colour of 0.10 of the font size on each side (painted behind the letters, so they are not thinned), then a soft shadow of the same colour (0.14 of the font size, 90 %); the tone follows the scene as in Decision 7; the subtitle keeps its width, lines, pages and place; a bubble keeps its opaque outline and tail with no fill; the name keeps its underline. In the black frame it is drawn the same. It trades readability for cover: the contrast holds between a letter and its outline (13 : 1 and more), not against the picture beyond it, and the thin handwriting fonts are the hardest to read this way over a busy picture; the setting's row says so in one line ("Hides the least, harder to read") | Owner, C1. The outline is as wide as the Captioning Key's rim shadow and the game guidelines' outline suggest and wide enough to count as the letters' background under WCAG. Rejected: a shadow alone (vanishes on a mid-grey picture); a wider outline (closes the counters of Chewy and Permanent Marker) | owner, research |
| 6. Text stays opaque, with a halo | The text is never see-through. It carries a halo in the plate's colour (0.07 of the font size, four passes, no blur filter) | The plate guarantees the contrast; the halo keeps letter edges clean where the picture shows through. WCAG counts a wide halo as the letters' background | WCAG 1.4.3 |
| 7. The tone follows the scene's light | A light look (little ones, kids, grown-ups) shows its paper plate with ink text by day and the dark plate (the look's ink colour) with paper-coloured text when the scene's time is night or pitch black; Nachtmarker always shows its dark panel. Decided from the scene's look data (`SceneTime`, `NightStrength`), never from pixels; it changes only at a scene change | A paper slab at 60 % in a pitch-black scene is the brightest thing on the stage and ruins the dark (batch "Lights & stage", plan 4). Data, not pixels: the same on every device, testable. Rejected: always dark plates (ignores the look by day); sampling the picture behind the plate (flickers, costs a read-back) | "Lights & stage", owner |
| 8. Two lines, then pages | A subtitle shows at most two lines of at most 20 units, a bubble three of at most 14. A longer line is split into pages at sentence ends, else at clause marks, else between words, lines balanced; each page is shown for its share of the line's characters of the line's expected length (a recording's length, else `lineLength`), the last page until the line ends. Nothing is cut and no line falls back from the bubble to the band for its length. The owner on question C4, 2026-12-26: "okay" | Netflix: 42 characters, two lines; game guidelines and Xbox 104: 40 characters, two lines, three in exceptional cases; today three lines of about 66 characters are cut with "…". The sample stories' lines: median 47 characters, nine in ten at most 69, the longest 129; the format allows 2000. Rejected: a third line (covers 22 % again); a smaller font (unreadable on a phone) | research, repo |
| 9. Under the picture, in the black frame | The subtitle hangs under the picture: top edge 0.4 units below the bottom of the stage opening (the picture's rectangle, else the stage box) when the black below is high enough, else bottom edge 0.4 units above the screen's safe bottom. A part of the plate that lies on black is drawn `solid` (it hides nothing). The overlay moves from the stage box to the screen's stack for this; the stage's own pixels are unchanged | Owner (task): "position within the black frame where possible". Phones in landscape have black only at the sides (844 × 390: two bars of 75 points), so the plate lies on the picture there; a 4:3 tablet has 78 points below (one line fits), a portrait tablet 359. Rejected: subtitles in the side bars (a column of four words); always on the stage (wastes the frame on tablets) | owner, plan lights-quick-wins |
| 10. Bubbles avoid figures | Five places (above; above, shifted left; above, shifted right; left of the head; right of the head), each clamped into the stage box; the score is the covered area of every figure's box on stage plus three times the covered area of each box's top 40 % (the head), plus the clamp's shift; the lowest wins, earlier places win ties. Chosen when a line or a page starts; kept while the speaker moves less than one bubble width, then chosen again. The tail aims at the mouth (`FigureImage`'s mouth box) or the head and ends 0.25 units outside the speaker's box | Captioning Key: captions cover no faces or mouths; comic lettering: the tail points at the mouth and ends short of the head. Today the bubble is always centred above the head, whatever stands there. Rejected: free placement by search (jumps); a tail that touches the face | research |
| 11. Who draws what | `themes` draws the plate and the bubble in the preset's medium and gives the caption text style (plan 3, revision 3: `CaptionPlate`, `SpeechBubbleFrame`, `captionTextStyleOf`); `theater` decides size, pages, tone, place and tail tip and passes plain values. The bubble's outline is painted once per size and kept; only its place and tail change per frame | ADR-0031: `theater` may use `themes`, `themes` knows no module; the media painters are `themes`' | ADR-0031, plan 3 |
| 12. Names and the narrator | A role's subtitle starts with its name and a colon, underlined with the look's line colour (bold where the font has a bold cut); a bubble shows no name; the narrator's line has no name and no slanted text (three of the four reading fonts have no italic; a computed slant looks broken). The narrator, an off-stage speaker and a speaker who just left keep the subtitle in bubble mode | Xbox 104: name the speaker, colour never alone; design system §8 | research, design system |
| 4. Pages from the batch before | Whatever pages "Easy AI access & content safety" added are converted here by the same steps; the list is taken from `main`, not from this plan | The batch runs before this one | repo |

## Captions and speech bubbles (revision 3)
### Today, measured in the code
A unit is the caption font size: 5 % of the stage height (`StageGeometry.captionFontFraction`). The stage is the
largest 16:9 box on the screen, so every share below is the same on every device; only the points differ.

| | Bottom band | Speech bubble |
|---|---|---|
| Width | always the stage less 0.4 units a side: 97.75 % | up to 45 % of the stage (16 units) |
| Lines | up to 3 of about 66 characters, then "…" | up to 3 of about 29 characters, else the band |
| Height | 10.25 %, 16.5 % or 22.75 % of the stage for 1, 2 or 3 lines; 28.4 % at the largest counted system text size (1.3) | up to 22.25 % plus a tail of 5.5 % |
| Stage covered | 10.0 %, 16.1 % or 22.2 % | up to 10.0 % |
| Background | paper `#FFF8E7` at 94 %, a soft shadow | paper at 96 %, ink outline at 35 %, a shadow |
| Font | the system font, ink `#2B2118`; name bold, narrator italic | the same, no name |
| Place | on the stage's bottom edge | centred above the head, below it when there is no room |
| Options | band or bubble (`theater.caption`); nothing else | |

| Device (points) | Stage | Font | Black below the stage | Black beside it |
|---|---|---|---|---|
| Phone, landscape, 844 × 390 | 693 × 390 | 19.5 | 0 | 75 a side |
| Tablet, landscape, 1180 × 820 | 1180 × 664 | 33.2 | 78 | 0 |
| Tablet, landscape, 1280 × 800 | 1280 × 720 | 36.0 | 40 | 0 |
| Tablet, landscape, 1366 × 1024 | 1366 × 768 | 38.4 | 128 | 0 |
| Tablet, portrait, 820 × 1180 | 820 × 461 | 23.1 | 359 | 0 |

A 4:3 picture leaves 12.5 % of the stage black on each side (`StageOpeningMask`), never below.

### Research
- **Plate or outline.** The Captioning Key prefers a translucent box and asks for a drop or rim shadow on the letters;
  the game accessibility guidelines ask for a solid or semi-opaque background, with an outline or shadow added, and
  say "Art direction should not take precedence over readability"; Xbox guideline 104 asks that players can set the
  background's opacity. Netflix's own player shows outlined text without a plate; it sets no opacity rule.
- **Length and lines.** Netflix: 42 characters a line, two lines, 17 characters a second for children's programmes
  (20 for adults). Game guidelines and Xbox 104: 40 characters, two lines, three in exceptional cases. BBC, through
  the University of California's summary: a subtitle takes at most 68 % of a 16:9 picture's width. Captioning Key:
  130 words a minute for young viewers; spoken lines here run at about 150 words a minute, so a page stays up longer
  than the reading rates ask.
- **Place.** Captioning Key: the bottom two lines, never over faces, mouths or essential graphics, else moved. Xbox
  104: the bottom, clear of important elements at the largest size.
- **Contrast.** WCAG 2.2, 1.4.3: 4.5 : 1 for text (3 : 1 from 24 px, or 18.5 px bold), measured from the colours as
  specified; a wide halo counts as the letters' background.
- **Case.** Game guidelines and Xbox 104: mixed case reads better than capitals (the owner's answer C3: Permanent Marker stays).
- **Bubbles.** Comic lettering (Blambot, "Comic Book Grammar & Tradition"): the tail points at the mouth and ends at
  50 to 60 % of the way to the head; a bubble touches no other line.

Sources: [Netflix, English Timed Text Style Guide](https://partnerhelp.netflixstudios.com/hc/en-us/articles/217350977-English-Timed-Text-Style-Guide);
[Game accessibility guidelines, clear subtitles](https://gameaccessibilityguidelines.com/if-any-subtitles-captions-are-used-present-them-in-a-clear-easy-to-read-way/);
[Xbox Accessibility Guideline 104](https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/104);
[WCAG 2.2, Understanding 1.4.3](https://www.w3.org/WAI/WCAG22/Understanding/contrast-minimum.html);
DCMP Captioning Key, [text](https://dcmp.org/learn/captioningkey/597) and
[presentation rate](https://dcmp.org/learn/captioningkey/601);
[Blambot, Comic Book Grammar & Tradition](https://blambot.com/pages/comic-book-grammar-tradition);
[BBC Subtitle Guidelines](https://www.bbc.co.uk/accessibility/forproducts/guides/subtitles/) (the page could not be
read from the planning session; its 68 % comes from
[the University of California's summary](https://ucop.edu/electronic-accessibility/standards-and-best-practices/ecourse-accessibility-checklist/captioning-best-practices.html)).

### The design per look
| | Little ones | Kids (default) | Teens and up | Grown-ups |
|---|---|---|---|---|
| Font | Chewy | Schoolbell | Permanent Marker | Playpen Sans |
| Text and plate by day | ink `#33264D` on paper `#FFF9EC`, 60 % | ink `#2B2433` on `#FBF8EF`, 60 % | `#F2F2F7` on `#0D0D11`, 70 % | ink `#25252A` on `#F4F2EC`, 60 % |
| At night and in pitch black | paper-coloured text on the ink colour, 70 % | the same | unchanged | the same |
| Subtitle plate | a rounded tab, as the picture book's tabs | a torn paper strip | a dark panel with a neon line along its top, no box line | a plain slip with a fine graphite line |
| Bubble | a round blob with a thick finger-paint rim (`#E8452C`, a darker pushed edge) | a paper bubble with a wobbly coloured-pencil outline in blue (`#2F7FD1`, two passes), a bent hand-drawn tail | the dark panel with a neon outline (`#39FFB0`: a bright core and three wider glow strokes), a straight tail | a paper bubble with a fine graphite line (`#141418`), a straight tail |
| Contrast over any pixel, day / night tone | 4.62 / 5.06 | 5.00 / 5.26 | 6.56 | 4.84 / 5.11 |

- **Size.** 5 % of the stage height as today, times a factor per font so the small letters are equally high in every
  look (`themes` gives the factor with the font; measured from the font files in plan 3); the system text size
  counts up to 1.3 times, as today. Line height 1.25.
- **Widths.** Subtitle: its text's width plus 0.8 units a side, at most 20 units of text; lines balanced. Bubble: at
  most 14 units with 0.7 units a side.
- **Outlines** stay opaque; only the fill is see-through. No shadow under the plate.
- **Night tone's outline:** the look's line colour mixed 45 % toward its paper colour.
- **Reduced motion:** captions never animate, so nothing changes. **Screen readers:** as today.
- Expected cover on a phone in landscape, from the mock-up: the typical line 5.9 to 7.8 % of the stage as a subtitle
  (today 10.0 %) and 4.5 to 6.5 % as a bubble (today 7.2 %), at 60 or 70 % instead of 94 or 96 %.

### The owner's answers (2026-12-26, verbatim)
"The subtitle and bubble design: c1. its not terrible, add it as an option c2. yup c3. yes c4. okay"

1. **C1, "Text only" as a third background** (the plan recommended no): "its not terrible, add it as an option".
   It is the third value of the setting, not the default; "Soft" stays the default (Decisions 5 and 13).
2. **C2, the frame stays black** (plan lights-quick-wins; revision 1 gave the letterbox bars the look's ground):
   "yup". The look shows in the controls, the captions and the notes on the frame; the old acceptance line is dropped.
3. **C3, Permanent Marker, capitals only, stays the teens' look's caption font:** "yes". "Caption font" lets a family
   choose another.
4. **C4, long lines in pages** instead of a third line or a cut: "okay" (Decision 8).

### Follow-ups for `TASKS.md`
- Later: page changes timed by the voice's own word marks where the device's voice reports them (today a share of the
  line's expected length).

## Tasks
### T1 — The settings hub and its pages
- `lib/app/settings_screen.dart`, `sound_and_speech_screen.dart`, `developer/developer_screen.dart`;
  `lib/features/ai_access/settings/presentation/**` and the pages added by the batch before;
  `lib/features/audio/` (`voices/presentation/voice_settings_section`, `personal_voice_card`,
  `dictation/presentation/dictation_setting_card`, `hints/presentation/hint_setting_card`);
  `lib/features/theater/stage/presentation/stage_settings_screen.dart`, `stage_settings_section.dart`.
- Check: plan 10's checks; `ai_settings_test.dart`, `voice_settings_test.dart`, `own_voice_test.dart`,
  `screen_hints_test.dart`.

### T2 — The parent gate
- `lib/core/widgets/parent_gate.dart`: layout only, through Material's theme and its own spacing; its callers are
  untouched.
- Check: widget tests at phone landscape with the keyboard's inset, text scale 2.0; the integration tests' gate
  helper still passes.

### T3 — The theater's frame and controls
- `lib/features/theater/stage/presentation/theater_screen.dart` (frame, controls, the portrait hint),
  `performance/presentation/` (`show_choice`, `try_on_stage_screen`, `story_play`, `stage_set_play`); U35.
- Check: plan 10's checks (goldens of the frame with a made-up stage set); the theater's existing tests unchanged;
  `sample_show_test.dart`, `shadows_test.dart`, `stage_preview_test.dart`; the bench before and after.

### T4 — Captions and speech bubbles (extended in revision 3)
- **T4a, settings.** `theater.captionFont` (Decision 1) and `theater.captionBackground` (Decision 5) in
  `stage/data/stage_preferences.dart` and `stage/domain/stage_style.dart` (`CaptionBackground`: `soft`, `solid`, `textOnly`), their rows in
  the stage settings with the live preview in the family's look; ARB strings (German and English).
  Check: unit tests of both fallbacks (missing, unknown, store unavailable); widget test of the two rows.
- **T4b, rules in the domain.** `stage/domain/caption_rules.dart`, pure Dart: `captionToneFor(look)` (Decision 7),
  `bubblePlace(...)` with its score (Decision 10), `subtitleTop(...)` (Decision 9), `pageTimes(...)` (Decision 8);
  `Caption` gains the line's expected length.
  Check: unit tests: the tone for day, dusk, night and pitch black; the five places with figures in each of them,
  ties, the clamp; the subtitle's place for 844 × 390, 1180 × 820, 1280 × 800, 1366 × 1024 and 820 × 1180 with a
  picture of 4:3, 16:9 and none; page times that add up to the line's length.
- **T4c, the stage's facts.** `TheaterGame` gives the overlay the figures' boxes on stage, the speaker's mouth
  point, the stage opening and the scene's tone as listenables, written after the frame like `speakerHead`;
  `TheaterProbe` gains `captionLayout` (the plate's rectangle, lines, page, tone, the bubble's place).
  Check: the theater's existing stage tests pass unchanged; a test that no listenable is written during a build.
- **T4d, the overlay.** `stage/presentation/caption_overlay.dart` rebuilt on `themes`' `CaptionPlate`,
  `SpeechBubbleFrame` and `captionTextStyleOf`: width from the text, pages (measured with `TextPainter`), tone,
  the place under the picture, the bubble's place and tail; `theater_screen.dart` puts the overlay on the
  screen's stack and the "turn the device" note below the subtitle's slot.
  Check: widget tests in each preset, the three backgrounds and both tones at 844 × 390, 390 × 844, 1180 × 820 and
  820 × 1180, text scale 1.0 and 2.0, German and English: the acceptance's coverage numbers, nothing cut, the
  pages of a 129-character and a 2000-character line, the name's underline, the narrator without a name, high
  contrast gives `solid`, reduced motion changes nothing; the contrast test (each preset, each tone, plate over
  `#000000` and `#FFFFFF`, at least 4.5 : 1; "Text only": letter against outline at least 13 : 1, the outline's
  width, no plate and no bubble fill painted); goldens of a subtitle and a bubble per preset over a bright, a busy,
  a night and a pitch-black made-up scene at phone and tablet size, "Soft" and "Text only"; `speaker_cues_test.dart` adapted.
- **T4e, on devices.** `integration_test/`: the sample show with subtitles and with bubbles on the Android phone
  and tablet, screenshots of a day line, a night line, a paged line and a "Text only" line as artifacts, the probe's `captionLayout`
  checked against the rules; the bench with captions on is not slower than before the plan.

### T5 — Docs and delivery
- `docs/modules/theater.md` (the settings, the frame, "Captions" rewritten: tone, pages, places), `docs/modules/ai_access.md` and `audio.md` where a screen's
  structure changed, the design system (sections 10 and 12), `TASKS.md` (U35's result; the "settable in the story"
  line), `docs/log.md`.
- Batch pipeline; next branch `feat/audience-icons-logos`.

## Verification
All gates of `CLAUDE.md` "Build & test"; CI `checks` and `platform` green. Deferred to the owner: a show on the
iPhone (landscape) and the iPad (landscape and portrait with the hint) in the kids' and the teens' look; captions
with "As the look" and one override; subtitles and bubbles in a day, a night and a pitch-black scene on the iPhone
(on the picture) and the iPad (in the black frame), "Soft", "Solid" and "Text only"; the parent gate on the iPhone in landscape.

## Authority
Repository edits in `lib/app/**`, `lib/core/widgets/parent_gate.dart`,
`lib/features/{ai_access,audio,theater}/**/presentation/**`, the stage settings' store in `lib/features/theater/`
(the two new keys and the caption rules in `stage/domain`), `lib/features/themes/**` (icon ids, small component fixes), `assets/themes/icons/**`,
`lib/core/l10n/*.arb`, `tool/themes_gallery/**`, `test/**`, `integration_test/**`, `docs/**`, `TASKS.md`. No story
format change, no new dependency, no AI spend. VCS writes as the batch pipeline describes. Blocking questions: none
(batch question 5, the parents' area: answered yes by the owner on 2026-12-25). Revision 3's four questions were answered by the owner on
2026-12-26 (below).

## Execution notes (nonbinding)
- 2026-12-31, start: executed on Fable (a design plan), in the worktree `../kritzel-theater-next` on
  `feat/design-settings-theater`. Baseline `06016929` → `72a49b53` (`origin/main` `1be861e7`, plan 12 merged as PR
  #304, plus the coordinator's notes commit of plan 12, which goes up with this branch's first push); working tree
  clean, nothing of the owner's to preserve. Since the plan was written main gained plans 10 to 12 as built (the
  conversion steps and checks of design system section 10 and their components), ADR-0040 (the stage is wired
  through ports; the stage entry's compile closure is guarded), ADR-0041, PR #303 (device tests on a PR only when
  needed) and the stars and drawn sky bodies (PR #299); the plan is adapted to them, each adjustment below. No story
  format is touched, no new dependency, no new sound, 0 USD.
- 2026-12-31, T4a to T4d (captions and speech bubbles) and the frame of T3 built; adjustments and decisions: (1) **the
  stage's dress is a port** (`StageDress`, `stageDressProvider`, ADR-0043): the plan built the overlay on `themes`,
  but since ADR-0040 the stage entry's compile closure holds other modules only through model entries, so the stage
  cannot import `themes`; the stage decides size, pages, tone and place and asks the dress to draw plate, bubble,
  letters, frame marks, end actions and notes; its own `PlainStageDress` is the default (the web stage, the lab), the
  app fills it with `LookStageDress` (`lib/app/stage_dress.dart`, `stageDressOverrides()` in `stageOverrides`). (2)
  The rules are pure Dart in `stage/domain/caption_rules.dart` (tone, subtitle place, five bubble places with the
  score, tail tip, pages and their times); `CaptionStage` gives the overlay the stage's facts after the frame (the
  lesson of the build-time write), each tied to its line so a bubble never shows as a subtitle for a frame. (3)
  `Caption` carries the line's expected `length`; the runner resolves a recording before it shows the caption, so a
  recorded line's pages follow the clip's length. (4) Pages turn at 85 % of their share (`pageLead`): a voice may be
  faster than the estimate, and a page never stays past its words; the name stands on every page of a subtitle,
  underlined, no bold. (5) The tone is read when a line appears and kept for the line (not only at a scene change: a
  night step inside a scene changes it for the next line). (6) A bubble's text is at most 14 − 1.4 units wide (the
  bubble with its padding stays within 14); "Text only" keeps a bubble's line and tail without a fill. (7) **No pause,
  skip or caption switch exists in the code** (the frame has the close mark and the end's actions only); building them
  is new function beyond a design plan: a follow-up in `TASKS.md`. (8) The frame's marks fade three seconds after the
  last touch and come back on any touch; the faded close mark still takes a tap; they never fade with a screen reader
  or at the end. (9) "Nothing of the frame overlaps the stage" holds where the black frame has room: at the end the
  ways on stand in the black under the stage when at least 104 points are free (a phone or tablet held upright), else
  over the covered stage as before (16:9 and 16:10 screens have no frame to stand in); the close mark stays in the
  corner, over the picture only on screens without side bars. (10) Stage settings: the rows "Caption font" and
  "Caption background" (`theater.captionFont`, `theater.captionBackground`, both with safe fallbacks), the preview in
  the family's look inside the parents' area; the tiles are the look's `DrawnTile`. (11) `performance`: "Try on stage"
  on `PaperScreen` with "Play" as the heading's roomy action (always in view; the floating button is gone), notes
  instead of snack bars, `themedRoute`. Size mark: `lib/features/theater/stage` is at 9,148 of 9,000 lines (about
  8,300 before); the named next cut is a part `captions` below `stage` (the rules, the overlay and the dress, about
  1,100 lines), entered in `TASKS.md`. Checks: `flutter analyze` clean, boundaries 0 violations, `flutter test
  test/features/theater test/architecture test/app` green.
- 2026-12-31, **finished on Opus** (the owner, 2026-12-31: "finish plan 13 on Opus"; the Fable session stopped on
  Fable's usage limit, the coordinator saved its uncommitted work as a WIP commit). No redesign: the built look is kept,
  only what checks and the review find is fixed. **T1 and T2 confirmed** from the file state: the hub and every page
  behind the gate (Look, Language, Stage, Sound and speech, AI with the model picker, Kritzel AI and the subscription
  row, "What the AI asked for" in `ParentAreaScope`, About, the app's own Licences page, Developer) are `ParentPage`s
  with `PaperRow`/`PaperSection` and drawn icons; the parent gate takes the look through Material's theme
  (`ParentGateLook`, `lib/core` imports no module; `themes` puts `parentGateLook` into every `ThemeData`), every
  caller and so every gate unchanged; the notes fix (owner on plan 12: a note covered a heading's actions on wide
  screens) via `HeadingActions.onTop`. `full_sheet.dart`, `roomy_title.dart` and their test helpers removed (plan
  12's follow-up, ticked). The WIP commit split into eight Conventional Commits (themes, notes fix, gate, ai_access,
  audio, app, removal, tests) plus the review fix and the docs. Checks on that state: `flutter analyze` clean, `dart
  format` clean, boundaries 0 violations (`PAST MARK` theater/stage 9,148 and stories/writing, as before), SPDX 0,
  full `flutter test` 6,501 passed, 304 skipped (Linux-only golden comparisons), 0 failed. `/code-review` medium: one
  finding, fixed (`captionPages` read a letter of an emptied word: a RangeError in build when a one-letter word or a
  long speaker name filled the plate; now an emptied word is dropped, a page where not even one letter fits takes the
  rest, and a subtitle leaves out a name that alone fills its lines; tests added). T5 docs: ADR-0043 complete and
  linked (architecture §9 list, ADR index), design system, `themes`, `ai_access`, `audio`, `theater` pages updated;
  `TASKS.md`: follow-ups for the missing pause/skip/caption switch (owner 2026-12-31: "plan a pause function soon for
  the player", noted on "Player pause/resume" too) and the `captions` part cut for the size mark.
- 2026-12-31, **paused** at the coordinator's request (tool update). Nothing pushed. My emulator and the APK build
  were stopped (AVDs `plan13_phone`, `plan13_tablet` kept for the resume). **Next step:** finish the docs impact check
  (a sentence in `theater.md` "Pages" on the review fix; a `docs/log.md` entry; stale-reference grep), run the OKF
  validator; then `.github/scripts/write_test_entry.sh` and `flutter build apk --debug --flavor play --target
  integration_test/suite_entry.dart`, cold-boot `plan13_phone`/`plan13_tablet`, run settings, ai_settings,
  about, kritzel_ai, voice_settings, own_voice, screen_hints, story_audience, sample_show, speaker_cues, shadows,
  stage_preview with `android_settle.sh`; U35 check; screenshots to `build/owner-pictures/plan13-*.png`; then
  delivery (merge origin/main, push, goldens.yml, PR via pr-summary, no merge).
- 2026-12-31, resumed on Opus after the tool update. Docs impact check finished: `theater.md` "Pages" names the
  review fix, `docs/log.md` has the plan's entry, no page refers to the removed widgets any more; the OKF validator is
  conformant (5 known warnings). `origin/main` (`65fb943f`, PR #307, the owner's answers on the open reviews) merged
  in, `TASKS.md` and `docs/log.md` resolved by keeping both sides. **Device tests** on my own emulators (cold boot,
  animations off, `android_settle.sh`; AVDs `plan13_phone` 1080 × 2400 and `plan13_tablet` 2560 × 1600, Android 14,
  one after the other, deleted afterwards), the files for these screens: about, ai_settings, kritzel_ai, own_voice,
  sample_show, screen_hints, shadows, speaker_cues, stage_preview, story_audience, voice_settings, look_setting,
  mouths (plus effects_round_2 and lights_rainbow on the phone, which build the theater the same way as shadows).
  They found four things, each fixed: (1) **bug** `LookStageDress` asserted where no look scope is around (the device
  tests that build `TheaterScreen` in a bare `MaterialApp` with the app's stage wiring: shadows, mouths, the lights
  and effects tests); it now wears the plain dress there (`fix(app)`, a unit test); (2) **bug** the parent gate on a
  16:10 tablet held sideways (1280 × 800, about 740 points high) kept the column, so the pad and "Cancel" fell below
  the paper's edge; a screen at least 1000 points wide and less than 900 high now takes the side-by-side layout like
  a phone held sideways (`fix(core)`, the fit test gained 1280 × 740, which failed before the fix); (3) and (4) tests
  only: the settings hub scrolls on a tablet held sideways and the German AI page is longer on a phone, so the tests
  scroll to the entry, to "Paste a key" and to the key dialog's confirm (which moves while the keyboard's insets
  arrive). Final results: phone 15 of 15 files passed (ai_settings and shadows after fixes 1 and 3), tablet 13 of 13
  (ai_settings, story_audience after fixes 2 to 4); the phone did not rerun the last two test-only changes (they only
  scroll to what a phone shows already). **U35**, on the phone emulator with the plain app: the first time the show
  goes full screen Android 14 shows its own "Viewing full screen / To exit, swipe down from the top / Got it" window,
  which takes every input, system back included (three backs did nothing, the show played on); after "Got it" the
  first back leaves the show. It is the platform's own confirmation, shown once per app, outside the frame; nothing
  to fix inside the frame. **Not run:** the theater's bench before and after (`KRITZEL_LAB=bench-all` on the tablet
  emulator, T3's check); plan 15 (speed check) measures the frame time over every screen. Owner pictures:
  `build/owner-pictures/plan13-*.png` in the main checkout (40, made-up content, phone and tablet, from the device
  runs and the goldens' local previews) and `plan13-contact-sheet.png`.
- Intent (remote writes): push `feat/design-settings-theater` (with the coordinator's notes commit of plan 12 under
  it), let `goldens.yml` write the new goldens on the pull request, look at them and commit them, then open the pull
  request. No merge by this session.
- 2026-12-31, delivered: `origin/main` merged twice more (`9544f6d3`: the lighting review and two Dependabot bumps;
  `ad05c243`: PR #309, the weather detail's strength), `docs/log.md` both sides kept; analyze clean, boundaries 0
  violations (`PAST MARK` theater/stage now 9,169 with main's fix), full `flutter test` 6,513 passed, 304 skipped
  (before the second merge), then architecture, app, core, json_schema and theater stage, lighting and weather
  tests green. Branch pushed. `goldens.yml` run 52997174686 failed only on reading back the parent gate's goldens:
  the gate asked a random question, so the text differed between writing and reading; the golden test now opens the
  dialog as `confirmByParent` does with a seeded question (`test(themes)`); run 52999414708 green, its 27 new look
  goldens committed (the two one-tap player goldens changed at the pixel level only, look the same; the stage goldens
  unchanged). PR #311 https://github.com/AlSherif/kritzel-theater/pull/311 opened at `3f95992e`, head now
  `349da6a4` (after the second merge); CI 53001967555, Platform 53001967589, Goldens 53001967541. Not merged by this
  session. My AVDs `plan13_phone` and `plan13_tablet` deleted.
- 2026-12-31: the owner confirmed the look decisions as built ("1-6 as recommended").
- Done: PR #311 merged on 2026-12-31 (`44dcfe36`), with the branch of PR #306 (drawn windows give light) in it. Not to be resumed.

## Review
Revision 1: self-review. Submitted with the batch for the owner's approval.

Revision 2 (2026-12-25). Revision 1 was **approved by the owner on 2026-12-25** with the batch (PR #200); the answers as the coordinator recorded them: question 1 (ADR-0031, the module `themes`): yes; question 2 (the look and the AI audience as two settings): yes; question 3 (Hershey Sans with its credit line): yes; question 4 (generated sounds): yes; question 5 (the parents' area always in the grown-ups' look): yes; question 6 (four forms for tier 1 icons only): yes; OFL-1.1 for fonts: yes; on the icon page of usability round 5: "it'S okay for now". Usability round 5 (2026-12-25) is folded in with the owner's answers of the same day (FIRST_DRAFT.md, "Usability round 5"); the batch has 15 plans, the four functional plans 6 to 9 run before the screen plans ("hm ok"). Changes in this plan (was plan 9): the end of a show's three links ("Play again", "Edit", "Made together") get the frame's look (one acceptance line); batch question 5 answered yes.

Revision 2 of the batch **approved by the owner on 2026-12-26** ("7. till 8. as recommended" to the coordinator's question "Approve 'Themes & design' revision 2 (PR #200) … format: (a) story format v7, recommended; (b) no bump; (c) don't save"): the 15 plans as written, ADR-0032 to ADR-0035 accepted, ADR-0035 with option (a), the story storage format v7 for `everyonePlays` and `leftOut`. Order: the batch runs after the batch "Lights & stage" and before plan B "Effect pieces and props"; the basic figure animation and the story-quality round come later, in an order still to be settled.

Revision 3 (2026-12-26, a session running on Fable, after the owner's feedback quoted at the top). Added: the section "Captions and speech bubbles" (today's numbers from the code, the research with its sources, the design per look, four questions), Decisions 5 to 12, the acceptance lines for captions and bubbles, T4 extended into T4a to T4e, the second stage setting `theater.captionBackground` (a preference with a safe default; no story format, no migration). Corrected: the acceptance line that named "size, background" as existing caption options. Plan 3 gets revision 3 for the components this plan draws with. Checked against the module rules by the planning session itself (`theater` uses `themes` through its entry, ADR-0031; the rules are pure Dart in `stage/domain`; `themes` takes plain values and knows no module); the `isaqb-software-architect` check was not run for this revision. The owner answered the four questions on 2026-12-26 (verbatim in "The owner's answers"); folded in the same day: "Text only" as the setting's third value with Decision 13, its acceptance lines and tests (the plan had recommended against it), the frame stays black and revision 1's acceptance line about the letterbox bars is dropped, Permanent Marker stays, pages stay.
