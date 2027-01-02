---
type: Design system
title: "Design system: themes, drawing media and audience presets"
description: "The app's look as decided in design rounds 3 and 4 and the Flutter look check (owner, 2026-12-22 to 2026-12-24): three themes (Zeichenblock, Bilderbuch, Nachtmarker), four launch media painted by the app (finger paint, coloured pencil, graphite as line and shaded, neon), four audience presets that choose theme, medium, fonts and icon forms together, writing and icons that draw in with the medium's stroke, motion, sound, reduced motion and text scale rules, the components and the screens that use them, what carries over from the look check as code and what is rebuilt, and the usability findings the design solves. Built by the batch 'Themes & design'; status: specified, being built (plan themes-module: the definitions, the choice and the fonts)."
tags: [design, themes, media, presets, audience, fonts, icons, motion, sound, accessibility, components, m5]
status: draft
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-24T20:00:00Z }
---

# Design system: themes, drawing media and audience presets

**Status:** specified 2026-12-24, revised 2026-12-25 after usability round 5; being built: the module `themes` with
the definitions of sections 2 to 4 (`assets/themes/`), the rules of section 6 that need no painter, the family's choice
and the fonts of section 13 with their licences exist since plan
[themes-module](plans/m5-themes-design-1-themes-module.md) (2026-12-28), the painter of sections 4 to 6 since plan
[media-painter](plans/m5-themes-design-2-media-painter.md), and the components of section 9 with the look on the whole
app (the scope around `MaterialApp`: colours, reading font, fields, sheets and dialogs) since plan
[theme-components](plans/m5-themes-design-3-theme-components.md) (2026-12-29); the screens move onto the components in
plans 10 to 13; a family chooses its look since plan
[look-setting](plans/m5-themes-design-5-look-setting.md) (2026-12-29: the first-start question and Settings → Look). The batch "Themes & design"
builds it ([plans](plans/index.md), `m5-themes-design-*`, 15 plans, approved by the owner on 2026-12-25); the module
that owns it is `themes` ([ADR-0031](architecture/adr/0031-themes-module.md), accepted). When a plan changes a value here, it updates this page.

**Sources.** The owner's notes on design rounds 3 and 4, the answers to the look check and the answers after the
iPhone run (2026-12-22 to 2026-12-24; recorded in [FIRST_DRAFT.md](../FIRST_DRAFT.md), "UI design, rounds 3 and 4").
The canvases are private and the look check lives on a local branch that is never pushed, because both show cut-outs
of real drawings. This page describes only what the app paints itself and made-up figures; it holds no picture.

## 1. The three layers
A **preset** is what a family chooses. It names a theme, a medium, two fonts and an icon form. Screens never choose
a theme; they only ask for components.

| Layer | What it decides | Launch set | Extending it |
|---|---|---|---|
| **Theme** | The ground, how surfaces and buttons are shaped, how screens change | Zeichenblock, Bilderbuch, Nachtmarker | a definition plus, for a new shape language, a renderer |
| **Medium** | How a line, a fill and a written word are painted | finger paint, coloured pencil (filled), graphite (line only, shaded), neon | a definition for a known renderer; a new renderer is code |
| **Preset** | Theme + medium + fonts + icon form + palette + pace, for an audience | little ones, kids, teens, grown-ups | a definition only |

Rules (owner, 2026-12-22):
- One theme for the whole app; no theme change per screen.
- A medium change per screen only where a preset has more than one medium variant. Today that is the grown-ups'
  graphite (line only, shaded).
- All four presets can be chosen by a parent for anyone. No age is stored.
- The parents' area behind the parent gate (settings) always shows the grown-ups' look with graphite as line only,
  whatever look the family chose (the round-4 settings sketch: "this area always looks the same"; asked again with
  the batch, question 5).
- The look is not the AI audience. "Who are the stories for" is a separate, parent-gated setting of `ai_access`.
  Only the first start sets both with one choice (owner, 2026-12-29); in the settings choosing a look never changes
  the audience by itself (ADR-0031 with its amendments of 2026-12-27 and 2026-12-29). The story audiences are
  four and carry the presets' names ("For the little ones", "For kids", "For big kids and teens", "For grown-ups";
  ADR-0039), so both settings read the same.

## 2. Presets
| | Little ones | Kids (default) | Teens and up | Grown-ups |
|---|---|---|---|---|
| Id | `little` | `kids` | `teens` | `grown` |
| German name | Für die Kleinsten | Für Kinder | Für Große | Für Erwachsene |
| Theme | Bilderbuch | Zeichenblock | Nachtmarker | Zeichenblock |
| Medium | finger paint | coloured pencil, filled | neon | graphite: line only and shaded |
| Reading font | Chewy | Schoolbell | Permanent Marker | Playpen Sans (fallback Coming Soon) |
| Pen font (written text) | Hershey Sans 1-stroke | EMS Tech | EMS Osmotron | Relief SingleLine |
| Icon form | round paint blobs, icon first | pencil drawings with a label | street-art marks with a written label | fine pencil sketches |
| Home logo | owl, in paint | owl, in pencil | owl, in neon | easel with a drawing block ("for now") |
| Ground | `#FFF9EC` | `#FBF8EF` | `#0D0D11` | `#F4F2EC` |
| Ink (reading text) | `#33264D` | `#2B2433` | `#F2F2F7` | `#25252A` |
| Palette | `#E8452C` `#F7B500` `#2F7FD1` `#3AA655` `#F27AA0` | `#D9432F` `#EE7D2B` `#2F7FD1` `#3F9B52` `#8A57B8` | `#39FFB0` `#FF3DF0` `#FFE14A` `#3FD0FF` | `#141418` |
| Pen width (written text, at 1×) | 7.5 | 3.8 (two passes) | 3.2 | 2.8 |
| Icon pace, first visit | 150 px/s | 140 px/s | 110 px/s | 130 px/s |
| Motion character | flaps, tabs, page turn; slow | rip, lay down, tear in | flicker, slow draw-in | short and plain |

- The grown-ups' graphite has four settings: line only, shaded, alternating by content (line on working screens,
  shaded where a picture is the point: home, library covers, the theater frame) and alternating at random (one draw
  per visit to a screen, the same for everything on it). **Default: random** (owner, 2026-12-23: "I prefer random").
- No two presets share a font (owner, round 4).
- **Choosing a preset** (plan [look-setting](plans/m5-themes-design-5-look-setting.md), as built): a new install is
  asked once, before home, "Who is the app for?" / "Für wen ist die App?": four cards, each in its own look with its
  logo, its name and a second line with theme and medium ("Zeichenblock · Buntstift"; the grown-ups' card says
  "Bleistift" for both pencil variants), and "Later" / "Später", which keeps the kids' look. No ages. An install that
  already has drawings or stories is not asked. Afterwards: Settings → Look / Aussehen, with the same cards, a preview
  tile in the chosen look, the pencil choices for the grown-ups only ("Lines only", "Shaded", "Depending on the
  screen", "Now one, now the other"), "Less motion" and "Sounds". A change is there at once, without a fade.
- **The first start sets the look and the story audience** (owner, 2026-12-29): the hint under the question says
  so ("Your choice sets the look and who the stories are written for. You can change each of them later in the
  settings."). The little ones' and the kids' stories are set directly; big kids and teens' and the grown-ups' only
  after the parent gate, and a gate that was left keeps the picked look and the stories as they were, with one line
  that says so. "Later" keeps the kids' look and the kids' stories. No sheet follows the first start.
- **In the settings the matching partner is offered, never set**: after a look was picked under Settings → Look, one
  sheet asks "Make the stories for the little ones too?" with "Yes" and "Keep"; after the story audience was
  changed, one sheet asks "Also change the look?" with "Change" and "Keep". Each once, and only once the parent has
  left the screen where the change was made.
- Build order: kids, teens, little ones, grown-ups. Every component is finished for the kids' preset first.

## 3. Themes
| | Zeichenblock | Bilderbuch | Nachtmarker |
|---|---|---|---|
| Idea | a drawing block: torn paper strips lie on the sheet | a picture book: pages, flaps and tabs | marker and neon on a dark wall |
| Ground | paper with a fine tooth | thicker, warmer page | near black, no texture |
| Primary action | a torn paper strip, label on two lines | a tab that slides out of the page edge | written neon label, **no box** |
| Secondary action | a smaller strip or a drawn icon with a label | a flap | a drawn mark |
| Screen change | the sheet is torn off or laid down | a page turn, only from a tab or the page corner | a short flicker, then the new screen draws in |
| A figure outside the theater | soft shadow; a white rim is optional | soft shadow; rim optional | **sticker edge**: a rounded white rim of about 3 % of the figure's height |
| Sheets and dialogs | a sheet of paper laid on top | a fold-out page | a dark panel with a neon line at the top |

No button has an outline rule: a button is a piece of paper, a tab, or just written and drawn. Touch targets stay at
least 48 × 48 points, and 64 points high for primary actions.

## 4. Media
Every medium is painted by the app's own painter from seeded random numbers; nothing is a picture file. The same
seed gives the same picture, so a golden test is stable. Media must look real: no hatch lines, no visible repeats.

| Medium | How it is built | Decided details |
|---|---|---|
| Finger paint | thick, opaque, round strokes with a darker rim of pushed paint and round ends | accepted as on the round-4 board; large fills may look ropey, accepted |
| Coloured pencil, filled | a fill in two passes through the paper's tooth | icons get an outline in the fill's own colour, pressed harder; loose lines are blue; nothing above about 96 points has an outline; never black lines |
| Graphite, line only | the same shapes with the fill left out | written text pressed harder: `#141418`, 2.8 points |
| Graphite, shaded | lines plus soft shading through the tooth | |
| Neon | a bright core with a glow made of three wider strokes (no blur filter: as soft, and faster) | "basically perfect", kept |

- **Grain is sized in screen points**, not device pixels, so it looks the same at pixel ratios 2, 2.6 and 3.
- Waiting for later, each as a definition with its own check (owner's notes kept in the round-4 "later" list):
  watercolour (wet-on-wet, controlled washes), chalk, oil, acrylic, wax crayon, coloured pencil as lines only.

## 5. Type
- **Reading text** (body, lists, settings, captions) uses the preset's reading font as a normal font.
- **Written text** (screen headings, button labels, the app's name) is drawn stroke by stroke from the preset's pen
  font, which is stored as stroke data, in the preset's medium.
- The dots of ä ö ü i are a short dab of the pen (the fonts' own dots vanish at phone size). A written text's box is
  measured from its strokes, so capital umlauts are not cut.
- Gaps to close in the batch: no pen font has the capital ẞ (ß is written), three of four lack „ “ (straight quotes
  are written), and Permanent Marker has capitals only, so ß reads SS.
- Button labels may take two lines at full size; they are never squeezed onto one.
- Text scale up to 2.0: reading text doubles; written text grows to what its place allows and wraps; nothing is cut
  or overlaps.

## 6. Motion
| Rule | Value |
|---|---|
| Writing speed, first visit | 220 px/s; no heading longer than 5 s, pen lifts and travel included (longer text writes faster) |
| Writing speed, later visits | 440 px/s; at most 2.5 s |
| Icons, first visit | the preset's pace; at most 3 s an icon, 5 s a logo; they overlap so a screen is done in a few seconds |
| Icons, later visits | twice as fast; at most 1.5 s an icon, 2 s a logo |
| "First visit" | the first time a screen is shown since the app started, per screen; nothing is remembered across starts |
| Coming back to a screen | headings and icons draw in again at the later pace |
| The pen tip | shown only where drawing is the event: the logo at app start and the first heading after the first start |
| Touch | a button can be tapped while it is still being drawn |
| Reduced motion | everything is simply there: no drawing in, no rip, no page turn, no flicker. It follows the device's setting, and the app's own switch "Less motion" turns it on as well |
| Screen changes | Zeichenblock: the new sheet comes down from above and is laid on (380 ms), and is torn off upwards on leaving, its lower edge torn while it moves. Bilderbuch: the page turns from the tab or the page corner that was taken (420 ms; the lower outer corner where none is named), never from a swipe across the content. Nachtmarker: two flickers and a cut (180 ms). None is longer than 450 ms; the old screen can't be tapped meanwhile |
| Going back | the system's ways back move the same change with the finger: Android's predictive back, and on iOS a swipe from the screen's leading edge |

As built (plan [motion-and-sound](plans/m5-themes-design-4-motion-and-sound.md)): a screen counts its visits once it
has a `ScreenHeading` (by its screen id: the route's name, else its title); closing a sheet, a dialog or a menu is no
coming back. The grown-ups' graphite "at random" draws once per visit, the same for everything on the screen. The
screen changes are the Material theme's page transitions (`LookPageTransitionsBuilder`), so a screen opened with a
plain `MaterialPageRoute` changes the same way; `themedRoute(builder, origin:)` names where a page turn starts.

## 7. Sound
**Off by default** (owner, 2026-12-29: the seven generated sounds are "all terrible"; they stay as placeholders
behind the switch "Sounds" until the audio spike's sounds replace them: realistic, clear but soft, picked by ear,
`TASKS.md`). The aim stays: quiet, never obnoxious (owner, round 3). One short sound per kind of event: a pencil stroke while a
heading is written, a paper rip, a page turn, a tab sliding, a soft marker squeak, a finger-paint dab, a plain tap.
- They follow the device's mute switch and the app's switch "Sounds" (Settings → Look), which is off until the
  family switches it on.
- They never play over a spoken hint, a recording, dictation or a show: the app's one sound focus decides.
- Their level is well below speech. The files are generated by a script in the repository or are CC0 recordings
  whose source is recorded; nothing else.

As built (plan [motion-and-sound](plans/m5-themes-design-4-motion-and-sound.md)):
- Seven sounds, made by `tool/themes/sounds/make_sounds.py` from filtered noise and short envelopes (no recording):
  `pencil`, `rip`, `pageTurn`, `tabSlide`, `marker`, `dab`, `tap`; AAC in `.m4a`, mono, 0.07 to 0.52 s, 5 to 8 KB,
  peaks at −14 dBFS or lower (limits: 1.5 s, 40 KB, −12 dBFS; a test checks them). They are played at half their
  level, about 18 dB under a voice at full level; there is no volume setting, only the switch "Sounds".
- `assets/themes/sounds.json` says which sound a kind of event makes, by medium, then theme, then the event's own:

| Event | Zeichenblock (coloured pencil, graphite) | Bilderbuch (finger paint) | Nachtmarker (neon) |
|---|---|---|---|
| a heading or label starts being written | pencil | dab | marker |
| one screen changes to the next | rip | page turn | marker |
| a tab is chosen | tab slide | tab slide | marker |
| a filter mark is set or removed | rip (the tape) | tab slide (the ribbon) | marker |
| anything else is tapped | tap | tap | tap |

- Never more than one sound in 80 ms. A plain tap waits 40 ms and gives way to what it set off, so a button that
  opens a screen is heard as the screen's change. With reduced motion a screen change and writing make no sound
  (there is no rip and no writing to hear); taps, tabs and filter marks still do.
- A look sound never takes the sound focus: it plays only while nobody holds it and stops when somebody claims it.
- Android: the sounds are interface sounds, which follow the ringer mode (silent and vibrate mute them) and leave
  music playing. **iOS: no look sounds yet**: the app's one audio session is in the playback category for shows and
  hints, where a sound would ignore the silent switch and stop the family's music (`TASKS.md`, follow-up).

## 8. Accessibility
- A written heading is one heading for the screen reader with its text, announced once; its strokes are hidden.
  A drawn button is one button with its label.
- Contrast: reading text at least 4.5 : 1 on its ground, written labels and icons at least 3 : 1. Neon colours are
  used for strokes on the dark ground only, never as text on a light ground.
- Reduced motion and text scale as above. Colour never carries meaning alone.

## 9. Components
All live in `themes`; a screen takes them from the module's entry and passes its own texts and callbacks.

| Component | What it is | Used by |
|---|---|---|
| `KritzelThemeScope` | the chosen preset for the widget tree, and a Material `ThemeData` built from it (colours, reading font, shapes of fields, sheets and dialogs) | the app shell, once |
| `ParentAreaScope` | the fixed look of the area behind the parent gate | the settings hub and its pages |
| `PaperGround` | the theme's ground behind a screen | every screen |
| `ScreenHeading` | a screen's written title, with the back mark | every screen with a title |
| `WrittenText` | a short written text in the medium | headings, button labels, the app's name |
| `DrawnIcon` | an icon by id in the preset's form and medium. The icons a family sees most (home, the library's tabs and doors, the scan's steps, "Create a story", the theater's controls) have four forms; the rest have one common form drawn in the preset's medium; an unknown id shows a plain glyph | every icon in the app |
| `DrawnLogo` | the preset's logo | home, first start, about |
| `KritzelButton` | the theme's primary and secondary action (strip, tab or neon label), label on up to two lines | every primary and secondary action |
| `DrawnTile` | an icon or picture with a label, for grids and choosers | home, "Create a story", choosers, library tabs' doors |
| `CutOutFrame` | a figure with the theme's shadow or sticker edge | library grids, choosers, home decoration |
| `showPaperSheet`, `PaperDialog` | the theme's sheet and dialog surfaces with their actions in one row or one column, never mixed | every sheet and dialog |
| `PaperRow`, `PaperSection`, `ParentPage` | a list row on the look's card (icon, title, hint, a chevron where it opens something), a card with a headline around a section, and a page behind the parent gate (the parents' area's look, the written title, one scrolling column of at most 720 points) | the settings hub and every page reached from it |
| `DrawnTabs` | the library's tabs as paper tabs, book tabs or neon words | the library |
| `themedRoute` | the theme's screen change, honouring reduced motion; the Material theme gives every page route the same change, `themedRoute` also names where a page turn starts | navigation in the app shell and the modules |
| `VisitPace` | says whether a screen is on its first visit, and gives the grown-ups' graphite variant for it | every screen, through `ScreenHeading` |
| `FilterBar` | one search field that reads several things at once, a small button at its end for the search targets, the filter button with the number of filter groups in use, the sort button, the tab's door | every library tab, the library trip, the choosers |
| `FilterSheet` | the filter groups with counts and "Group by"; a bottom sheet in phone portrait, a side panel in phone landscape and on tablets | every library tab |
| `FilterMark` | a filter in use, removable, in the theme's form | under the bar |
| `SortButton` and its dialog | the sort key in use and the choice of key and direction | every library tab, the choosers |
| `CountBadge` | a small number on a button or tile | the filter button, tabs, rows |
| `FindBar` | the `FilterBar` with its sheet, sort dialog, marks and a quick mark, from one set of plain values (`FindValues`) | every library tab, the trip, the choosers |
| `NothingFound` | "Nothing fits", the one thing to drop that brings results back, and "Show all" | every library tab, the choosers |
| `PickBar` | the one bar of pick mode: count, all, none, done and the actions handed in; its buttons shrink to icons where one line has no room | every library tab, the trip |
| `PaperScreen` | a whole screen: the ground, the heading with its actions, the body in the safe area | every converted screen with a title |
| `PaperCard` | the look's card, tappable, with a chosen state | grids and rows of the library |
| `IconAction` | an action shown as its drawn icon alone, with its label for the screen reader | headings, cards, rows |
| `LinkTile` | one thing in a row of links: its picture or mark and its name | `RelationRow`, "Made together", "What next" |
| `showNote` | a short note at the top edge, with at most one action; one at a time | every "saved", "nothing found", "undo" |
| `askToLeave` | "Save", "Discard" or "Cancel" before unsaved work is left | the review, the scan, the editors |
| `OverlayMark`, `OverlayColours` | a mark or line drawn over a picture in one of the look's two overlay colours, over a light or dark under-stroke; no paper piece, no taps | the paper crop's handles, the review's split and AI marks and outlines, the figure chooser |
| `PaperNote` | a screen's instruction as a paper note under the heading (`PaperScreen.note`) | the scan's steps |
| `StickerPiece` | a piece of paper cut with scissors in a colour of the look | the "Cover the name" step (not built yet) |
| `WaitingMark`, `Redrawing` | "something is being made": a drawn icon that is drawn again every 2.8 seconds (still with reduced motion); `KritzelButton` and `IconAction` show it in their icon's place while `busy`, and take no tap | every wait of the stories' screens and the editors, a running `StepRow`, the playbill |
| `ItemPage` | one thing's page in three zones (what it is, what it belongs to, what you can do); zones under the picture when narrow, beside it when wide | the pages of a picture, figure, stage set, story and sound |
| `RelationRow` | "Made from" or "Made into" as a row of the real things | item pages, the story review |
| `StepRow` | one step of a chain: waiting, running, done, already there, partly, failed or open with its action | one tap, "Made together" |
| `CaptionPlate`, `SpeechBubbleFrame` | the theater's subtitle plate and speech bubble in the preset's medium, in a day and a night tone, with a see-through fill under an opaque outline; `captionTextStyleOf` gives the caption text style | the theater's captions (plan 13, revision 3) |

**As built** (plan [theme-components](plans/m5-themes-design-3-theme-components.md), 2026-12-29; module page
[themes](modules/themes.md)): every row above exists; `themedRoute` and `VisitPace` since plan
[motion-and-sound](plans/m5-themes-design-4-motion-and-sound.md) (sections 6 and 7, "As built"). What was
settled while building:

- **Sizes.** Components are drawn for a phone and grow with the screen's shorter side, up to 1.7 times
  (`componentScaleOf`); Material's own text sizes are unchanged. A primary action is at least 64 points high, every
  other target at least 48.
- **Labels.** Zeichenblock and Nachtmarker write their actions in the pen font; Bilderbuch's labels and every tab's
  label are in the reading font. Both kinds take two lines at full size before they shrink, and never break a word.
- **The reading fonts' size.** Each preset names its reading font's size factor (`readingFontSizeFactor` in `presets.json`: Chewy 0.96,
  Schoolbell 1.11, Permanent Marker 0.89, Playpen Sans 0.97), so the small letters are as high in every look;
  captions use it.
- **Written lines** are as high as their pen font needs (the font's scale plus 0.2 of the size), so the dots of Ä, Ö
  and Ü keep clear of the line above.
- **Colour.** A palette colour too light for a written word on its ground is darkened in its own hue until it has
  3 : 1 (on a dark ground: lightened); reading text keeps 4.5 : 1. A test checks every bundled preset.
- **Count.** In finger paint a filled dot with the number; in the other media a disc of the ground with a drawn ring
  and the number in ink, so it reads on a strip, a tab or the wall.
- **Icons.** 141 ids (`KIcons`), one per meaning. The common form draws all of them; the four forms each draw the
  twenty ids of the look check (home, the library's tabs, "Create a story", the scan, the theater's first controls);
  the rest of the forms is plan 14's. An id without any drawing shows a Material glyph in the ink.
- **The filter bar's search** is the app's one search field with the look's marks: its X clears it.
- **Captions.** "Solid" is a fill of 0.94, "Soft" 0.60 on a paper plate and 0.70 on a dark one, "Text only" no plate
  and an outline of a tenth of the letter size in the plate's colour. A light look's night tone is its ink as the
  plate with the ground as the text; the dark look has one tone.
- **Cut-outs.** The soft shadow lies under the figure, a little below it; the sticker edge is a white rim of 3 % of
  the figure's height (the theme's `stickerRim`). Both are made once per figure and size.

The finding and page components take plain values (ids, labels, counts, callbacks). What a tab can be searched,
filtered and sorted by is its owner's; the query's shape is `resources`'
([ADR-0032](architecture/adr/0032-one-query-shape-for-the-library.md)).

Finding things in the three themes:

| | Zeichenblock | Bilderbuch | Nachtmarker |
|---|---|---|---|
| Search field | a field with a drawn underline | a rounded field | an underline only |
| Targets button | a small drawn arrow at the field's end | the same, on the field's rim | a small neon arrow |
| Filter and sort buttons | small torn strips with the drawn funnel and the drawn sort mark | tabs at the bar's end | written words with a drawn mark, no box |
| A filter in use | a scrap of tape with a drawn × | a bookmark ribbon | an underlined neon word |
| Count | a drawn dot with the number | the same | the same, in the second neon colour |
| Sheet | paper laid on top; a side panel when wide | a fold-out page | a dark panel with a neon line |

## 10. Screens
| Group | Screens and surfaces | Plan |
|---|---|---|
| Home and library | home with "Carry on", the library with its five tabs (Stories, Pictures, Figures, Stage sets, Sounds), their bar, marks, grids, cards and doors, the item pages, "Find parts" from a picture, "Made together"; the shared widgets in `lib/core/widgets` | 10 (built by 6, 7 and 9; **in the look since plan 10**) |
| Scan | scan, paper crop, review, find parts, the AI's results, the consent and "Send to the AI" surfaces, their sheets and hints, "What next" | 11 (built by 7 and 8; **in the look since plan 11**) |
| Stories | "Create a story", one tap, "Make a story", story review, translation, stage set editor, stage set from an image, the way sheet, "What the AI asked for", "Made together" | 12 (built by 8 and 9; **in the look since plan 12**) |
| Editor | the story editor, its record sheet and add-scene dialog | 12 (**in the look since plan 12**) |
| Settings | the settings hub, the look, sound and speech, AI settings and the model picker, stage settings, the parent gate, licences | 13 |
| Theater | the frame around the stage, its controls, captions in the preset's reading font, "Try on stage", the end of a show | 13 |

Three kinds of screen (usability round 5): a **tab** is for finding, an **item page** is for one thing and what it
belongs to, a **flow** makes something and ends on the page of what it made.

The stage itself (figures, sets, effects) is not themed: a story looks the same in every preset.

**Converting a screen** (plan [design-home-library](plans/m5-themes-design-10-design-home-library.md), which did
home and the library; plans 11 to 13 follow the same steps and checks):

1. The `Scaffold` with its `AppBar` becomes a `PaperScreen` with the screen's id (its visits are counted) and its
   title as the written heading; a heading's `IconButton`s become `IconAction`s.
2. Every `Icons.x` becomes a `DrawnIcon(KIcons.x)`; a meaning without an id gets one, with a common drawing and a
   fallback glyph. A shared widget of `lib/core/widgets` uses a `Glyph`.
3. Filled, outlined and text buttons become `KritzelButton`s: one primary action per screen, the rest secondary.
4. Cards and tiles become `PaperCard`, `DrawnTile` or `LinkTile`; a figure is shown in a `CutOutFrame`.
5. Sheets open with `showPaperSheet`, dialogs are `PaperDialog`s, snack bars become `showNote`, routes are
   `themedRoute`s.
6. Material stays where the theme already gives it the look and the control has no drawn counterpart: text fields,
   chips, switches, check boxes, segmented buttons, popup menus, progress marks.
7. Keys stay; a test finds a written label by its semantics label, a drawn icon by its id, an icon action by its
   label.

Checks: widget tests at 390 × 844 and 1024 × 1366, both ways round, in German and English, at text scale 1.0 and
2.0, without overflow and with targets of at least 48 points; goldens of the screen at phone and tablet size in the
kids' preset and of the main screen in every other preset; the screen in the bench's list
(`tool/themes_gallery/bench_screens.dart`) for plan 15's speed check; no `Icons.` and no `AppBar` left in the
converted file.

**Home, as built:** three primary strips ("Play a story", "Create a story", "Library"), two secondary ones under
them ("Scan a picture", "Play the sample show"); the logo beside the name; the family's three newest acting figures
as decoration, which wave at a tap; held sideways the title stands left and the actions right, so "Library" is on
the first screen (U13); a tablet held sideways draws the five actions a little smaller until all stand on the
first screen (with enlarged text they keep their sizes and scroll). **The library, as built:** the tabs stand as a rail at the side on a phone held sideways, so
the grid keeps at least 60 % of the height (U13).

**The scan and the review, as built** (plan [design-scan](plans/m5-themes-design-11-design-scan.md)): a child's
drawing is never tinted, textured or framed; it lies on a neutral mat (`DrawingMat`), and everything drawn over it
is an `OverlayMark` or a line in one of the two overlay colours with its under-stroke. Each scan step has its own
written title and its instruction as a paper note under the heading; the corner handles are drawn rings with a
56-point hit area inside the picture area (U7). In the review, marks that only say something (the split mark, the
AI mark, the numbers) have no paper piece and take no taps; the tools are `DrawnTile`s and the actions
`KritzelButton`s (U8); "Undo", "Redo" and "Save" stand beside the heading where there is room and under it on a
phone. Held upright on a tablet the canvas takes the full width, the tools are a strip at the bottom and the chosen
figure's panel a fifth of the screen's height above it (U34). A number badge in the figure chooser sits inside its own
figure, or beside it with a lead line when the figure is smaller than the badge (U33). Figures that are new in the
review lift once like cut paper, for at most 600 ms each, together when there are more than six, not at all with
reduced motion; no sound. "Not a figure" is always a labelled button, never an icon alone. Material stays for the
review's menu, the text fields, switches and the parts' check boxes (step 6 above).

**The stories' screens and the editors, as built** (plan
[design-stories-editor](plans/m5-themes-design-12-design-stories-editor.md)): "Create a story" shows its ways as
`DrawnTile`s with their sentence under each, in a row when held sideways. A wait is the `WaitingMark` over its
message as a written title, never a spinner; the playbill's "Stop waiting" is a secondary button, always in view. A
button whose work runs shows the mark in its icon's place (`busy`). "Make a story" and one tap keep Material for
their fields, chips, switches and the language choice (step 6 above); the dictation and the record buttons are a
`StickerPiece` with an `IconAction` on it, 72 and 88 points. The stage of the stage set editor and the preview of
"stage set from an image" lie on the neutral `DrawingMat`, like every drawing; a figure's role is a
`LookChoiceTile`; "Save" and the show's mark stand beside the heading where there is room. The way sheet (U12)
starts with nothing chosen, shows the repeating piece three times side by side as soon as one is chosen, and its
length as one frame per scene with a minus and a plus. The story editor's lines are cards that open the line's
sheet; "Undo", "Redo" and "Save" stand beside the heading or under it; a phone held sideways puts the scenes, the
view switch and "Play" in one row so the lines keep the height. The record sheet draws the microphone's level as a
bar in the look's colour. Layouts are chosen by the screen's shape, never by the room the keyboard leaves. No new
sound.

**"My own lines"** (plan [own-lines-speakers](plans/m5-single-own-lines-speakers.md), ADR-0044; no new component):
each line is a paper note (`SurfaceKind.note`) with its speaker as a chip in the top row (the figure's cut-out or a
drawn icon: `stories` for the narrator, `group` for "one of", `surprise` for anyone), then `up`, `down`
and `delete` as `IconAction`s of 48 points: an arrow moves the line one place (greyed out at the list's ends) and
dragging by the arrows moves it anywhere; below, the words in a Material field (step 6) beside the row's dictation sticker. "Add a line" is a secondary `KritzelButton`. The
speaker picker is a paper sheet (`showPaperSheet`: from below on a phone, at the side on a tablet) with a written
title and `DrawnTile`s in the library's grid, the title scrolling with the tiles so a low sheet keeps room for
them; "One of these …" ticks tiles in place, with "Back" and "Done" kept in view. A row whose figure left the story
says so in the error colour beside the warning icon. No new sound.

**The settings and the theater's frame, as built** (plan
[design-settings-theater](plans/m5-themes-design-13-design-settings-theater.md)): the hub and every page behind the
parent gate are `ParentPage`s, so they always wear the grown-ups' look with graphite as line; the hub's entries are
`PaperRow`s with a drawn icon each, a page's sections `PaperSection`s; the licences are a page of the app's own (one
row per package, which opens its texts) instead of Material's licence page. Links that leave the app carry the
forward arrow. Material stays for switches, radio rows, the language's segmented button, chips and text fields
(step 6 above). The parent gate's question sits on the look's dialog paper, in the look of the place that asks;
its number pad stays one grid of equal Material keys in the look's theme, "Cancel" is the look's secondary action;
on a phone or a 16:10 tablet held sideways the pad lies beside the texts. The theater's frame stays black; its close mark and "Play
again" are overlay marks that fade three seconds after the last touch (never for a screen reader, never at the end);
the ways on at a show's end are the look's buttons below the stage where the frame has room; "Turn the device" is a
paper note. The stage settings show the caption fonts written in themselves and the stage's preview in the family's
own look inside the parents' area. On a wide screen a note at the top edge keeps clear of the heading's actions: it lies
over the title, between the back mark and the actions (the owner's feedback on plan 12); on a phone it stays in the
middle, the back mark's place free on both sides. No new sound.

**Captions and speech bubbles** (built by plan 13; specified 2026-12-26, the owner's answers of the same day folded in; the rules, numbers and sources are in
[plan 13](plans/m5-themes-design-13-design-settings-theater.md), "Captions and speech bubbles"):

| | Little ones | Kids | Teens and up | Grown-ups |
|---|---|---|---|---|
| Subtitle plate | a rounded tab | a torn paper strip | a dark panel with a neon line along its top | a plain slip with a fine graphite line |
| Speech bubble | a round blob with a finger-paint rim | a paper bubble with a wobbly blue pencil outline and a bent tail | the dark panel with a neon outline | a paper bubble with a fine graphite line |

- Fill: 60 % for paper-coloured plates, 70 % for dark ones ("Soft", the default), 94 % ("Solid"); the text is opaque
  with a halo in the plate's colour; the text on its plate keeps at least 4.5 : 1 over any picture. "Text only" (an
  option, not the default) has no plate and no bubble fill: the letters carry an opaque outline of 0.10 of the font
  size; it hides the least and is harder to read.
- In a night or pitch-black scene the light looks show the dark plate with light text.
- A subtitle has at most two lines of about 42 characters and a bubble three; a longer line is shown in pages.
- The subtitle hangs under the picture, in the black frame where there is room; a bubble takes the place that covers
  the fewest figures and faces, its tail toward the speaker's mouth.

## 11. From the look check
The look check (`tool/look_check_main.dart` on the local branch `spike/look-check`, about 6,200 lines) proved the
look in Flutter on an iPhone, an iPad simulator and Android emulators, and ran at a steady 60 frames a second in
every preset on an iPhone 12 Pro Max in a profile build (first visit and later visits; build p90 at most 2.4 ms,
raster p90 at most 1.5 ms).

| Carries over, reworked into `themes` | Rebuilt |
|---|---|
| the seeded random numbers, noise and paper tooth (`kz/base.dart`) | the string specs (`"icon|n=kids/play|s=46"`) become typed values and definition files |
| the four media painters (`kz/media.dart`) | the global switches and the global cache become a scoped cache with a byte budget |
| stroke fonts, text layout with pen lifts, the icon path format, drawing in at a pace (`kz/ops.dart`, `kz/kz.dart`) | drawing in adds only the new strokes to a kept picture per frame (the check repainted the growing picture) |
| the icon and logo drawings (`kz/icons_data.dart`: the designer's own drawings), the easel logo | the presets as definition files instead of Dart constants |
| the sticker edge (made once per figure from its outline, kept in memory; the stored cut-out is untouched) | every component in section 9 except the painted element itself |
| the tests of writing time, reduced motion, text scale and what the screen reader hears | the themes' shape languages: strips and rips, page turns, flaps and tabs, the neon labels. They exist only in the browser prototypes |
| the measuring page (`pages/perf_page.dart`), as the frame-time check | sounds: there are none yet |

**As built** (plan [media-painter](plans/m5-themes-design-2-media-painter.md), 2026-12-28; module page
[themes](modules/themes.md)): the first three rows of the left column are the part `themes/media`, ported stroke for
stroke (`seeded.dart` and `tooth.dart`; one renderer class per medium behind `MediaPainter`; `pen_font.dart`,
`writing_layout.dart`, `icon_path_format.dart`, `element_steps.dart`), and the right column's first three rows are
built: typed `Drawable` values with `DrawStyle`, a `PictureCacheScope` with a 48 MB budget, and a kept picture that
gains only a frame's new strokes (`DrawnElement`). What changed against the check: the icon sets' numbers are
settings of the medium in `media.json`; an icon's pen lifts count towards its time limit, and an element ends at its
limit on the clock; ẞ and „ are the project's own strokes where a pen font lacks them; neon's blur alternative is
gone (three added strokes only); the paper's grain is laid in screen points. The icon and logo drawings are sample
data of the developer gallery's painter pages (`tool/themes_gallery/sample_icons.dart`); the measuring page is the
gallery's bench, with its numbers in [design speed](evaluations/design-speed.md).

Plan [theme-components](plans/m5-themes-design-3-theme-components.md) (2026-12-29) took the fourth and fifth rows
of the left column and the right column's fourth and fifth: the icon and logo drawings are definition files
(`assets/themes/icons/`, `assets/themes/logos.json`: the look check's twenty ids in four forms and four logos, and
a common form for every id the app uses, drawn new from the round-5 icon page); the sticker edge and the shadow are
`CutOutFrame`'s, baked once per figure and kept in the picture cache; every component of section 9 is new, and so
are the shape languages (strips and rips, tabs and pages, neon labels), built from the browser prototypes'
descriptions on the media painter. The tests of text scale, reduced motion and what the screen reader hears are
`test/features/themes/components/`.

Never carried over: the local file with packed fonts and real cut-outs (`local/local_assets.g.dart`). The gallery and
the tests use made-up figures from `test/fixtures/drawings/photos/`.

## 12. Usability findings the design solves
From the [usability review](evaluations/usability-review.md) and the
[UI/UX exploration](evaluations/ui-exploration-story-spike.md):

| Finding | Solved by | Plan |
|---|---|---|
| U7 (**built**) scan corners: the up-arrow badge overlaps the instruction and is cut off after "Turn"; the title falls back to "Scan picture" | the instruction sits in the heading area as a paper note, the corner handles are drawn marks with their own hit area inside the picture, one `ScreenHeading` per step | 11 |
| U8 (**built**) the split badge looks like a button | indicators are drawn marks without a paper piece; only actions are strips, tabs or labels | 11 |
| U12 (**built**) the way sheet: no preview of the repeating strip, "Paper" preselected, "1 stage set long" unexplained | a drawn preview strip that repeats the tile, nothing preselected, the length shown as a picture | 12 |
| U13 (**built**, the parent gate's part is plan 13's) phone landscape: sheets show two items, the library's header and tabs take 60 % of the height, "Library" below the fold on home, the parent gate's "Cancel" touches the hold circle; the "saved" note covers "Library" | `PaperSheet` in landscape is a side panel with the full height; `DrawnTabs` move to the side rail in phone landscape; home in landscape puts the title left and the three strips right; notes appear at the top edge and, on a wide screen, keep clear of the heading's actions; the parent gate is a paper dialog with the pad beside the texts in landscape (**built**, plan 13) | 10, 13 |
| U31 (**built**) repeated main colour labels | colour swatches drawn in the medium, one per distinct colour, the name once | 10 |
| U32 (**built**) leave dialogs stack their buttons oddly on a phone | `PaperDialog`: actions in one row when they fit, else all in one column, the safe choice last; "Save" is the primary action, "Discard" and "Cancel" secondary ones | 10 |
| U33 (**built**) Find parts: a number badge sits on the neighbouring figure | badges anchor inside their figure's outline, with a lead line when it is too small | 11 |
| U34 (**built**) iPad portrait review: small canvas, large empty side panel | the review's tools become a bottom strip in portrait; the canvas takes the width; the chosen figure's panel is a strip of a fifth of the screen's height | 11 |
| U35 Android: the first system back only dismisses the full-screen hint | not a look question: checked again with the theater frame; fixed there if the frame's own back mark does not cover it | 13 |

From usability round 5 (2026-12-25; the owner's decisions in [FIRST_DRAFT.md](../FIRST_DRAFT.md), "Usability round 5"):

| Finding | Solved by | Plan |
|---|---|---|
| R5-03, R5-10, R5-12, R5-15, R5-17, R5-18: no tab can be searched or sorted, narrowing and picking differ per tab, the tab order follows no use | one bar, one filter sheet, one sort control and one pick mode on every tab; the order Stories, Pictures, Figures, Stage sets, Sounds; everything kept for the app run (built: `FindBar`, `NothingFound`, `PickBar`) | 6 |
| R5-04, R5-08, R5-09, R5-13, U24, U28: the picture has no page, links run one way, flows end somewhere unrelated | one page per kind of thing, "Made from" and "Made into", flows end on what they made with "What next" | 7 |
| R5-05: removing a wrong figure has three forms and two gate rules | "Not a figure" wherever a cut-out shows, one wording, a question without the parent gate; the plates that hid it are painted again | 7 |
| R5-01, R5-11: one tap starts only from new photos | one tap from saved pictures or a stage set, skipping what is there (built: "Story in one tap" on a picture's and a stage set's page, the pick bar and "What next?", "From my pictures" and "From a stage set" in the chooser; every step a `StepRow`, ticked "already there" when skipped, a done row opens what it made) | 8 |
| R5-06, R5-14: the family cannot say that every figure must play | "Everyone plays", single figures left out by a tap, a note above six (built: the switch, the row "Who plays" with struck-through names, "6 can have a role; the others stay in the picture" with the six named, "… is not in the story" with "Write again" in the review) | 8 |
| R5-02, R5-16: a run leaves no trace, home has no way back into unfinished work | "Made together" read from what is stored; "Carry on" on home (built: the page of `StepRow`s with the done steps' things as tiles and one action per open step, the row "Made together" on the four things' pages, a one-tap run and a stored story's show end there, "Carry on" in home's app bar for the newest draft or picture with an open step; still Material beside the `StepRow`s until plans 10 and 12) | 9 |
| R5-07: the library switch is on by default | off by default | a small fix before the batch |

## 13. Fonts and other third-party material
| Item | Use | Licence | Shipped as |
|---|---|---|---|
| Chewy, Schoolbell, Permanent Marker, Coming Soon | reading fonts | Apache-2.0 | font files |
| Playpen Sans | reading font, grown-ups | OFL-1.1 | font file |
| EMS Tech, EMS Osmotron, Relief SingleLine | pen fonts | OFL-1.1 | stroke data made from the fonts; the data stays under OFL-1.1 |
| Hershey Sans 1-stroke | pen font, little ones | the Hershey fonts' terms: free use with a credit line | stroke data |
| Icons and logos | | the project's own drawings | definition files |
| Reference photos of real media (Wikimedia Commons CC0 and public domain; four Flickr photos CC BY 2.0) | measured only: stroke width, coverage, rim against middle | not embedded, not traced, not in the repository | nothing |

- **OFL-1.1 is allowed for fonts** (owner, 2026-12-22: "yes"). It is a font licence: bundling is allowed, the fonts
  are not sold on their own, and a changed font may not use a reserved font name.
- Every font file and stroke file sits beside its licence text and credit; the app's licences page lists them; a test
  fails when one is missing. `scripts/check_licenses.sh` covers Dart packages only, so this test is the guard.
- No real child's drawing, and nothing made from one, is in the gallery, the golden files or this page.
