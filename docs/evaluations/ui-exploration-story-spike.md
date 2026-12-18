---
type: Evaluation
title: "UI/UX exploration after the M4 batch \"Story spike\""
description: An agent drove every workflow of the app on iPhone and iPad simulators and Android phone and tablet emulators (portrait and landscape, German and English) with Marionette MCP and a fake AI in the debug entry point, checking that every screen, sheet and dialog can be left and everything added can be removed; findings U17–U35 (3 Major, 11 Minor, 5 Polish) and a list of what was checked and fine. Findings only; the owner places them.
tags: [evaluation, usability, ui, marionette, simulators, emulators, i18n, back-navigation, ai-scan, stage-sets]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-18T05:00:00Z }
---

# UI/UX exploration after the M4 batch "Story spike"
Status: run 2026-12-18 by an agent (Claude Code); findings only, nothing fixed. The owner decides where each finding
goes (`TASKS.md`, the UI design exploration, the rest of M4).

The brief is the `TASKS.md` line "After plan 5 (personal-voice), before the rest of M4 is planned: UI/UX exploration by
the agent" (owner, 2026-12-17): test all workflows and functions, and that every screen can be left and everything added
can be removed. The method is the one of the [usability review](usability-review.md); finding numbers continue after its
U1–U16.

## Setup
- **Driver:** Marionette MCP on the debug entry point `tool/marionette_main.dart` (`flutter run -t
  tool/marionette_main.dart`), photos from `REVIEW_PHOTOS` queued with the `review.queuePhotos` extension, so the
  scan's photo picker is bypassed. Screenshots with `xcrun simctl io … screenshot` and `adb exec-out screencap`.
- **Photos:** only synthetic demo sheets (the generators the tests use: separate figures in crayon, pencil, fill-only
  and with holes; touching figures tree + fox, tree + oak), written to `build/ux/photos/` and not committed. The real
  fixture photos were not scanned. One Android phone screenshot (`build/ux/shots/ap-en-lib-land.png`) shows real fixture
  drawings left in the emulator from an earlier session; it stays local and isn't referenced below.
- **Fake AI (new, debug only):** `--dart-define=REVIEW_FAKE_AI=true` overrides `drawingAnalyzerProvider` and
  `stageSetAnalyzerProvider` in `tool/marionette_main.dart` with the fakes the integration tests use (`ai_scan_test`,
  `stage_set_drafts_test`, `figure_parts_test`): the analyzer cuts with the local OpenCV segmenter and names
  "Figur/Figure n", first figure an actor, title "Tiere/Animals", stage set title "Im Zoo/At the zoo"; parts head + tail;
  stage set description "Tiere treffen sich an einem sonnigen Tag." No network, no key; consent and the cost gate run
  as in the app (the cost gate sees the fakes' estimates of 0.001–0.003 USD). No OpenRouter key was typed, read or seen,
  and no paid request was made.
- **Devices** (each flow on at least one phone and one tablet, both platforms and languages somewhere):

| Device | OS | Language | Orientation | AI |
|---|---|---|---|---|
| iPhone 18 Pro simulator | iOS 27.2 | German | portrait; landscape via the show's forced landscape | fake |
| iPad Pro 13-inch (M5) simulator | iOS 27.2 | English | portrait (landscape only in the show) | fake |
| Pixel 7 emulator | Android | English | portrait + landscape | none: the "not connected" path |
| Pixel Tablet emulator | Android | German (per-app locale) | landscape + portrait | fake |

## Severity scale
As in the usability review: **Blocker** (a flow can't be finished, or data is lost), **Major** (finished only with a
workaround or help; wrong or misleading text), **Minor** (friction, unclear wording, layout glitches that don't stop the
flow), **Polish** (visual detail, consistency, ideas for the UI design exploration).

## Findings
No blocker. Screenshots are in the folder `ui-exploration-story-spike/` next to this page (demo drawings or plain UI only).

### Major
- **U17 · Back on the second picture of a multi-picture review leaves the whole scan flow** (iPhone, de, portrait;
  Android phone, en, landscape).
  - Steps: scan two demo photos → "Von der KI analysieren und benennen lassen" (fake) → "Figuren finden" → "Weiter" on
    picture 1 → back arrow (iOS) or system back (Android) on "Figuren: Bild 2 von 2" without changing anything.
  - Actual: the app goes straight home. Picture 2's figures are never saved, "Check the AI's results" and the stage set
    drafts are skipped, nothing says so. "Verwerfen" in the leave dialog (when something changed) does the same. The
    review replaced the scan screen (`pushReplacement`), so there is nothing to go back to.
  - Expected: back goes to picture 1's review (as back in the scan goes to the previous photo since PR #98), or at
    least asks before leaving the remaining pictures.
  - Screenshots: [ip-de-review2-back](ui-exploration-story-spike/ip-de-review2-back.jpg),
    [ap-en-review-land](ui-exploration-story-spike/ap-en-review-land.jpg) (the step before back).
- **U18 · A removed AI part can't be brought back without paying again** (iPhone, de, portrait).
  - Steps: Library → Bilder → an analysed drawing → "KI-Ergebnisse" → a figure page with parts (after "Teile finden")
    → tap × on a part chip.
  - Actual: the part is gone and the parts' undo arrow disappears (the undo exists only while the parts equal the AI's
    answer, `stored_analysis.dart`). The only way back is "Erneut finden", a new paid request.
  - Expected: removing a part can be undone (an undo step, or the undo back to the AI's answer stays).
  - Screenshot: [ip-de-parts-menu](ui-exploration-story-spike/ip-de-parts-menu.jpg).
- **U19 · The cost gate shows a sub-cent limit as "0,00 USD"** (iPhone, de, landscape).
  - Steps: Einstellungen → KI → Kosten → "Vor bezahlten Anfragen einen Erwachsenen fragen" on, limit "0,001" (accepted)
    → analyse a drawing.
  - Actual: the parent gate says the request goes over the daily limit of "0,00 USD": wrong-looking text for a parent.
  - Expected: the limit as typed ("0,001 USD"), or the field refuses limits under one cent.
  - Screenshot: [ip-de-land-costgate-ask](ui-exploration-story-spike/ip-de-land-costgate-ask.jpg).

### Minor
- **U20 · Back while the next photo loads, or from photo 1, leaves the scan session without asking** (iPhone, de,
  portrait).
  - Steps: scan three photos; save photo 2, then press back twice quickly while "Suche das Papier …" shows. Or: save
    photo 1 and 2, go back to photo 1, press back again.
  - Actual: the scan screen closes (it can be popped outside the crop step); the remaining photo is dropped silently;
    the saved drawings stay in the library without review or figures. Not reproduced on the Android phone (system back
    during loading went to the previous photo there).
  - Expected: back during loading is ignored or goes to the previous photo; leaving with unreviewed saved drawings asks
    first ("2 drawings saved, review their figures later?").
  - Screenshot: [ip-de-scan-back-twice](ui-exploration-story-spike/ip-de-scan-back-twice.jpg) (home after the two backs).
- **U21 · "Let the AI describe this stage set": undo has no redo, and undo empties the title** (iPhone, de, portrait).
  - Steps: Kulissen → a saved stage set → "Von der KI beschreiben lassen" (fake) → in the editor's panel, undo on the
    title.
  - Actual: the title becomes empty (the card falls back to "Meine Kulisse"); there is no redo back to the AI's title,
    unlike the drawings' fields since PR #98.
  - Expected: the same undo ↔ redo pair as in "Check the AI's results"; undo goes back to the value before the AI.
  - Screenshot: [ip-de-describe-fields](ui-exploration-story-spike/ip-de-describe-fields.jpg).
- **U22 · "Ergebnisse prüfen" after describing opens the editor at the top** (iPhone, de, portrait).
  - Steps: as U21 → in the result dialog "Ergebnisse prüfen".
  - Actual: the stage set editor opens at the stage; the described fields are far below in the panel, the family must
    scroll to find them.
  - Expected: the editor opens scrolled to (or highlighting) the description fields.
  - Screenshot: [ip-de-describe-check](ui-exploration-story-spike/ip-de-describe-check.jpg).
- **U23 · Phone landscape: the parent gate's hold circle is clipped and the consent dialog hides two of its three
  points** (iPhone, de, landscape).
  - Steps: landscape → Einstellungen (parent gate); KI → "Zustimmung erneut geben".
  - Actual: the hold circle's ring and the "Halten" label are cut at the dialog's edge; the consent dialog shows only
    "Was gesendet wird", "An wen" and "Wann" are below the fold while the buttons are visible, so a parent can agree
    without seeing them.
  - Expected: both dialogs fit or scroll visibly; the consent buttons come after all three points.
  - Screenshots: [ip-de-land-settings](ui-exploration-story-spike/ip-de-land-settings.jpg),
    [ip-de-land-ai3](ui-exploration-story-spike/ip-de-land-ai3.jpg).
- **U24 · The image action sheet has eleven actions; "Bild löschen" needs two scrolls on a phone** (iPhone, de, portrait;
  fits on the tablets).
  - Steps: Library → Bilder → tap an analysed drawing.
  - Actual: Vorhandene Figuren, Vorhandene Kulissen, Mehr ausschneiden, Ausschnitte bearbeiten, Von der KI analysieren
    lassen, KI-Ergebnisse, Teile finden, Auf der Bühne ausprobieren, Kulisse daraus machen, (KI-Figuren ausschneiden),
    Bild löschen.
  - Expected: grouped (look, cut, AI, stage, delete) or a shorter first level; an input for the UI design exploration.
  - Screenshot: [ip-de-image-menu3](ui-exploration-story-spike/ip-de-image-menu3.jpg).
- **U25 · The full-height figure sheet runs under the status bar and has no visible close button** (iPhone, de,
  portrait).
  - Steps: Library → Figuren → tap a figure, drag the sheet up.
  - Actual: the picture and name field sit under the clock/notch; closing needs the small drag handle, a swipe down or
    the system back (Android).
  - Expected: a top safe area and a close button (big touch targets for kids and parents).
  - Screenshot: [ip-de-fig-sheet](ui-exploration-story-spike/ip-de-fig-sheet.jpg).
- **U26 · Part chips' × is a 20 × 20 px target** (iPhone, de, portrait; also iPad).
  - Steps: a figure page with parts in "KI-Ergebnisse" or the figure sheet.
  - Actual: the remove × on each part chip is about 20 px; hard to hit, and easy to hit by mistake next to the chip
    (see U18, no undo).
  - Expected: at least 48 px, as elsewhere.
  - Screenshot: [ip-de-parts-menu](ui-exploration-story-spike/ip-de-parts-menu.jpg).
- **U27 · The stage set editor's "Figuren hinzufügen" filter shows one chip per drawing, all "Bild vom 18. Dez. (n)"**
  (iPhone, de, portrait; Android tablet, de).
  - Steps: Kulissen → new stage set (or "Kulisse daraus machen").
  - Actual: six chips "Bild vom 18. Dez. (1)…(6)" with tiny or empty icons, including drawings without figures; a
    family can't tell which drawing is which.
  - Expected: the drawing's title (the AI's or the family's) and a readable thumbnail; drawings without figures left out.
  - Screenshot: [ip-de-newset](ui-exploration-story-spike/ip-de-newset.jpg).
- **U28 · After saving or discarding a stage set the app lands somewhere unrelated, with no pointer to the result**
  (iPhone, de; iPad, en; Android tablet, de).
  - Steps: (a) Bilder → "Kulisse daraus machen" → Speichern: back on the Images tab. (b) "KI-Ergebnisse prüfen" → last
    page "Make a stage set from these" → save the draft: back home (iPad). (c) as (b) on the Android tablet, then
    system back → "Verwerfen": the Library's Images tab, not the AI results page it came from.
  - Expected: after saving, the new stage set is shown (or a snack bar with "Open"); after discarding, back where the
    flow started.
  - Screenshots: [ip-de-after-save](ui-exploration-story-spike/ip-de-after-save.jpg),
    [at-de-after-discard](ui-exploration-story-spike/at-de-after-discard.jpg).
- **U29 · English names a drawing three ways** (iPad, en).
  - Actual: "Drawing 1 of 2", "2 drawings saved", "Picture 1", tab "Images", "Image 1 of 2", "By drawing", "Drawing from
    Dec 18". German uses "Bild" throughout.
  - Expected: one word (the glossary's), e.g. "picture" or "drawing" everywhere.
  - Screenshot: [ipad-en-scan-done](ui-exploration-story-spike/ipad-en-scan-done.jpg).
- **U30 · Two "Background" plates of one picture look the same; one has a delete button, one doesn't** (iPad, en,
  portrait).
  - Steps: an image used for "Not a figure: back to the background" and "Make a stage set" → Library → Figures.
  - Actual: two tiles named "Background" with the "Background" badge on top; the automatic plate has no delete button
    (by design: it goes with its drawing), the other has one; nothing says why or which picture each belongs to. The
    badge repeats the name.
  - Expected: a name that tells them apart (e.g. "Background of <picture>") and a hint on the automatic plate.
  - Screenshot: [ipad-en-after-del](ui-exploration-story-spike/ipad-en-after-del.jpg).

### Polish
- **U31 · Main colour labels repeat and miss** (iPhone, de): the owl's main colours read "Braun, Braun, …" and a beige
  swatch is labelled "Orange". Screenshot: [ip-de-tobg-dialog](ui-exploration-story-spike/ip-de-tobg-dialog.jpg).
- **U32 · Leave dialogs stack their buttons oddly on a phone** (iPhone, de, portrait): "Änderungen speichern?" shows a
  text "Abbrechen" above an outlined "Verwerfen" above a filled "Speichern". Screenshot:
  [ip-de-review-back](ui-exploration-story-spike/ip-de-review-back.jpg).
- **U33 · Find parts: a number badge sits on the neighbouring figure** (iPad, en): where the oak touches the small tree,
  badge "1" is drawn on the small tree. Screenshot: [ipad-en-findparts](ui-exploration-story-spike/ipad-en-findparts.jpg).
- **U34 · iPad portrait review: small canvas, large empty side panel** (iPad, en, portrait). Screenshot:
  [ipad-en-review](ui-exploration-story-spike/ipad-en-review.jpg).
- **U35 · Android: the first system back in the show only dismisses Android's "Viewing full screen" hint** (Android
  tablet, de): on the first show, back presses don't close the theater while the one-time system hint is up; after
  "Got it", back closes it. The ✕ works throughout. Screenshot:
  [at-de-show-back2](ui-exploration-story-spike/at-de-show-back2.jpg).

### Known, not counted again
The home screen's "Bibliothek" below the fold in phone landscape (U13, UI design exploration); ghosts of cut-out figures
in backgrounds (owner's feedback); the Stories tab still a placeholder without "Generate story" (M4). Duplicate names
"Figure 1" in "Try on stage" come from the fake AI, not the app.

## Checked and fine
- **Leaving:** every screen, sheet and dialog tried could be left with the back arrow, iOS swipe-back or Android system
  back, Cancel or a swipe down, except where U17, U20 and U35 say otherwise; the stage set editor asks "Kulisse
  speichern?" on back (U1 fixed) on iPhone and with Android system back; the review asks "Änderungen speichern?" with
  Cancel; "Duplicate and edit" + back leaves no copy; the AI settings' "Paste a key" dialog closes with Cancel and
  system back (keyboard first, then the dialog), the field is obscured; Android system back closes the image sheet.
- **Removing what was added:** tags on figures and stage sets (add, remove), scenes ("Szene hinzufügen", "Szene löschen"
  with confirmation), placed figures, figures in the Figures tab (parent gate, Cancel keeps it), stage sets (parent
  gate), drawings (parent gate; their figures and the automatic plate go with them), "Not a figure: back to the
  background" (plain confirmation, No keeps it, Yes removes the page, renumbers and paints the figure back into the
  plate), consent (withdraw and give again).
- **Undo:** review rename undo ↔ redo; "Check the AI's results" title undo → redo back to the AI's value; the AI
  results pager's back goes to the previous page, then leaves.
- **Scanning several photos:** back to the previous photo keeps its corners and turn, also back to a skipped photo
  (iPad); saving again replaces the drawing (no duplicates); Android system back on photo 2 goes to photo 1.
- **AI flows with the fake:** send notice with the estimate; parent gate cancel sends nothing; consent dialog; "n
  figures found"; AI names in the review; "Figures saved" snack bar; "Find parts (AI)" from the pager and from the
  image menu with confirmation, result dialog and "Has parts" in the chooser; "Let the AI describe this stage set"
  only for saved sets ("save first" otherwise); drafts from the last AI page with the AI's title; the cost gate's
  switch, the invalid limit "abc" message, the parent gate before a paid send over the limit and Cancel leaving the
  drawing unanalysed; edits in the AI results saved at once (a title survived leaving the flow and the app).
- **Not connected (Android phone, no fake):** each picture shows "No AI account is connected yet" with "Try again" and
  "AI settings" (behind the parent gate); the AI settings show "Not connected" with "Connect with OpenRouter" and
  "Paste a key"; nothing is sent. Screenshot: [ap-en-notconnected](ui-exploration-story-spike/ap-en-notconnected.jpg).
- **Persistence:** cost gate and limit, figures, roles, tags and stage sets survive a hot restart (iOS) and closing the
  app (Android tablet).
- **Theater:** sample show, "Try on stage" with a show, "Nochmal abspielen", close (✕); two-scene play; the iPad "turn
  the device" hint; theater settings (speaker cue tiles, preview, tempo, the premium-voice hint, the voice list).
- **Layouts:** iPhone landscape library, stage set sheet, editor and settings; Android phone review in landscape (tool
  rail on the left); Android tablet in landscape and portrait (library, image sheet, review, AI results, editor);
  German texts fit on all four devices.

## Not covered
- **Real AI and the "Found by the AI" badge:** the fake doesn't report figures the local cut missed, so the cut assist
  ("Cut out the N figures the AI found", the badge in the figure sheet and pager) never triggered. Needs a session with
  the owner's key (PRs #81, #83, #96), as do the model list with prices and the daily-limit message (PR #79).
- **Personal Voice:** hidden on the iOS 27.2 simulators (status `unsupported`, as documented in plan personal-voice);
  needs the owner's iPhone (PR #99).
- **Camera and the system photo picker:** bypassed by `review.queuePhotos`.
- **Real speech output:** the simulators' and emulators' TTS was not listened to.
- **iPhone/iPad free rotation:** the simulators can't be rotated from the command line; landscape on the iPhone came from
  the show's forced landscape, the iPad stayed in portrait outside the show.
- **Real children's drawings:** only demo sheets were scanned.
