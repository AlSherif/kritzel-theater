---
type: Module
title: editor
description: The story editor - opens a stored story, shows its scenes and lines, edits a line's text, records a line in place, moves and sizes a role's start and swaps figures and backgrounds on a scene's stage, and plays from a scene; owns no data and holds only the session (selection, undo and redo, unsaved changes); every edit is a pure operation of stories' script (ADR-0023).
tags: [module, supporting, editor, story-editing, recordings, stage]
status: draft
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-20T23:00:00Z }
---

# editor
**Responsibility:** the story editor v1 (plans [record-in-place](../plans/m4-story-writing-8-record-in-place.md) and
[manual-adjustment](../plans/m4-story-writing-9-manual-adjustment.md),
[ADR-0023](../architecture/adr/0023-theater-performs-stories-keep-formats.md)): a stored story's scenes as a strip, the
chosen scene's lines as big cards; a tapped line opens large to change its text and to record it in place (`audio`'s
record sheet; the recording plays instead of the voice); the scene's **Stage** shows its start as the show draws it,
with its look (the theater's `SceneStartView`; plan [editor-scene-looks](../plans/m4-single-editor-scene-looks.md):
the colours of its time, season, weather and the story's mood, the drawn lights' glows, the sky bodies by time and the
weather's first frame, still; the look is not edited here; it plays within the story's audience, so a story for the
little ones shows its gentle variants as in the show and the others play as written, plans
[story-audiences](../plans/m5-single-story-audiences.md) and
[review-fixes-easy-ai-access](../plans/m5-single-review-fixes-easy-ai-access.md)): dragging a role moves its start place, pinching sizes it (0.1–3), "Swap figure" lets
another figure play the chosen role in the whole story or in this scene only (a prop is a role too), "Swap background"
puts the scene on another stage set screen or paper; "Play from this scene" plays the story as edited from there;
"Save" stores it; undo and redo; leaving with unsaved changes asks. It composes `stories`, `audio`, the theater's stage
view and `drawings`' figure chooser.
**The look** (plan [design-stories-editor](../plans/m5-themes-design-12-design-stories-editor.md), 2026-12-31): a `PaperScreen` (`storyEditor`) with "Undo", "Redo"
and "Save" beside the heading or under it; the lines are the look's cards and open the line's sheet
(`showPaperSheet`, close mark `editorLineClose`); notes are `showNote`, the questions `PaperDialog`s ("Swap
figure": this scene first, the whole story last); the figure chooser's figures are `DrawnTile`s. The screen does
not resize for the keyboard, and it chooses its layout by the screen's shape: wide puts the stage beside the lines,
a phone held sideways puts the scenes, the view switch and "Play" in one row.
**Owns data:** none. The story stays `stories`' (loaded and saved through `StoryLibrary`), the recordings `audio`'s.
**Public interface:** `lib/features/editor/editor.dart`: `StoryEditorScreen(story:)` and `EditorStoryEditing` (the
editor behind `stories`' `StoryEditing` port; the shell wires it in `lib/app/editor_wiring.dart`, `editorOverrides()`,
applied by both entry points through `runKritzelTheater` and by integration tests that edit from a `stories` screen).
**Depends on:** `stories` (`StoryLibrary`, `Story`, the script model and its edit operations `LinePath`, `linesWithPaths`,
`lineAt`, `setLineText`, `attachRecording`, `removeRecording`, `scriptFromScene`, `moveStart`, `scaleStart`,
`swapRoleFigure`, `swapSceneFigure`, `swapBackdrop`; `storyStageProvider` for "Play from this scene", which the shell
wires to the theater; `playableStoriesProvider` to show a scene's screen as it is now; `showScreenChooser`), `audio`
(`showRecordSheet`, `RecordingTidier`, the editor's `ScreenHint`), `theater` (`SceneStartView`, `theaterImagesProvider`) and `drawings`
(`DrawingFigureChooser`, `DrawingThumbnail`, `figureCatalogProvider`). Allowed besides: `resources`.
**Used by:** `stories`' Stories tab (a card's "Edit") and review ("Edit") through the `StoryEditing` port; the shell
wires it.
**Invariants:** the editor holds no rule of a valid story: every change is one of `stories/script`'s pure edit
operations, which refuse an edit that brings in a blocking issue the script didn't have and say `Unchanged` for a
no-op (the same place, size, figure, screen or fill: no undo step, nothing unsaved; the controller keeps no no-op rule
of its own, review D5); the store validates again on save. It writes nothing but through `stories` and `audio`. Recordings made in a session that no stored story uses are
deleted when the editor closes (`RecordingTidier`), so an unsaved or undone recording leaves nothing behind.
**Internal layout:**
- `domain/editor_session.dart`: `EditorSession(script)`: the script now, undo and redo (`maxHistory` 50), `unsaved`
  (compared with the script last saved, which an undo can reach again), `markSaved`, the scene shown, the recordings
  made (`made`, `madeRecordings`). Pure Dart: it takes the script model from `stories_model.dart`, so its whole
  compile closure is pure (plan [module-model-entries](../plans/m5-single-module-model-entries.md)).
- `presentation/story_editor_controller.dart`: `StoryEditorController` (`ChangeNotifier`): loads the story
  (`EditorLoad` `loading | ready | missing`: gone, newer or unreadable can't be edited), `selectScene`, `setText`,
  `attach`, `remove`, `moveRole`, `scaleRole`, `swapFigure`, `swapFigureInScene`, `swapSceneBackdrop` (on the scene
  shown), `undo`, `redo`, `save` (throws what the store throws), `close` (the tidier), `fromScene`; `shownBackdrop`: a
  scene's screen as `PlayableStories.of` resolves it now (each screen once, paper until then or when it is gone).
- `presentation/story_editor_screen.dart`: `StoryEditorScreen` with the line sheet (`editorLineSheet`) and the stage
  (`editorShowLines` | `editorShowStage`; `editorStage`, role chips `editorRole-<role>`, `editorSwapFigure` with
  `editorSwapWhole` | `editorSwapScene`, `editorSceneFigureBack`, `editorSwapBackdrop`, `editorRoleEntersLater`): keys
  `editorUndo`, `editorRedo`, `editorSave`, `editorScene-<i>`, `editorPlayFromScene`, `editorLine-<n>`,
  `editorLineRecorded-<n>`, `editorLineField`, `editorRecord`, `editorLineDone`, the leave dialog `editorLeave…`. The
  stage sits beside its tools when the space is wider than high, above them otherwise.
- `presentation/figure_chooser_sheet.dart`: `showFigureChooser`: the scanned drawings with figures as a strip
  (`editorFigureDrawing-<id>`), the chosen one in `drawings`' `DrawingFigureChooser` (a tap on `chooserFigure-<id>`
  chooses); it opens on the drawing of the figure playing now, marked.
- `presentation/editor_story_editing.dart`: `EditorStoryEditing` (pushes the screen).

```mermaid
sequenceDiagram
  actor Family
  participant Tab as stories: Stories tab / review
  participant Port as StoryEditing (wired in lib/app)
  participant Ed as editor: StoryEditorScreen
  participant Script as stories/script (edit operations)
  participant Rec as audio: record sheet
  participant Lib as stories: StoryLibrary
  Family->>Tab: Edit
  Tab->>Port: edit(context, story id)
  Port->>Ed: push
  Ed->>Lib: story(id)
  Family->>Ed: tap a line, record
  Ed->>Rec: showRecordSheet(text, speaker)
  Rec-->>Ed: RecordingKept(id, isNew)
  Ed->>Script: attachRecording(script, line, ClipRef(id))
  Script-->>Ed: Edited(script) | Unchanged | EditRefused(reason)
  Family->>Ed: Save
  Ed->>Lib: save(story with the edited script)
```

### The stage (plan manual-adjustment)
```mermaid
sequenceDiagram
  participant E as StoryEditorScreen (editor)
  participant V as SceneStartView (theater)
  participant S as script edit operations (stories)
  E->>V: cast, the scene with its look and its screen resolved, the story's look, mood and style, images, chosen role
  V-->>E: onMove(role, StagePoint) or onScale(role, size)
  E->>S: moveStart or scaleStart (pure, checked)
  S-->>E: Edited(script), Unchanged or EditRefused(reason)
  E->>V: the scene as edited (undo history updated)
```
One finger drags a role, two fingers size it about its foot point (a pinch beside the figures sizes the chosen role);
one gesture is one edit and one undo step. A refused edit says why ("That doesn't fit on the stage") and the figure
goes back. A swap asks where the new figure plays when the role stands on stage at the scene's start; a role that
enters later is swapped for the whole story. Saving stores the story through `StoryLibrary` as always, so `story_uses`
follows the swaps (a figure swapped out is no longer "used in" the story, ADR-0020).

Tests: `EditorSession` (undo, redo, saved state, history bound), the controller (saves in flight, the stage's edits
each one undo step, refusals change nothing, screens resolved once), the screen at phone and tablet sizes in portrait
and landscape with a fake story library, recorder and stage (edit, record, save, undo/redo, leave asks, refused edits,
a failed save, play from a scene, a story that is gone, the tidier), the stage (`story_editor_stage_test.dart`, real
in-memory libraries: drag, pinch, save, undo and redo at four sizes; swaps for the story and one scene and the
background), `integration_test/record_in_place_test.dart` and `integration_test/manual_adjustment_test.dart`.
