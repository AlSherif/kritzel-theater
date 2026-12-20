---
type: Module
title: editor
description: The story editor - opens a stored story, shows its scenes and lines, edits a line's text, records a line in place and plays from a scene; owns no data and holds only the session (selection, undo and redo, unsaved changes); every edit is a pure operation of stories' script (ADR-0023).
tags: [module, supporting, editor, story-editing, recordings]
status: draft
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-20T18:00:00Z }
---

# editor
**Responsibility:** the story editor v1 (plan [record-in-place](../plans/m4-story-writing-8-record-in-place.md),
[ADR-0023](../architecture/adr/0023-theater-performs-stories-keep-formats.md)): a stored story's scenes as a strip, the
chosen scene's lines as big cards; a tapped line opens large to change its text and to record it in place (`audio`'s
record sheet; the recording plays instead of the voice); "Play from this scene" plays the story as edited from there;
"Save" stores it; undo and redo; leaving with unsaved changes asks. It composes `stories` and `audio`; dragging,
sizing and swapping figures come with plan 9 (manual adjustment).
**Owns data:** none. The story stays `stories`' (loaded and saved through `StoryLibrary`), the recordings `audio`'s.
**Public interface:** `lib/features/editor/editor.dart`: `StoryEditorScreen(story:)` and `EditorStoryEditing` (the
editor behind `stories`' `StoryEditing` port; the shell wires it in `lib/app/editor_wiring.dart`, `editorOverrides()`,
applied by `lib/main.dart` and by integration tests that edit from a `stories` screen).
**Depends on:** `stories` (`StoryLibrary`, `Story`, the script model and its edit operations `LinePath`, `linesWithPaths`,
`lineAt`, `setLineText`, `attachRecording`, `removeRecording`, `scriptFromScene`; `storyStageProvider` for "Play from
this scene", which the shell wires to the theater) and `audio` (`showRecordSheet`, `RecordingTidier`). Allowed besides:
`theater`, `drawings`, `resources` (plan 9).
**Used by:** `stories`' Stories tab (a card's "Edit") and review ("Edit") through the `StoryEditing` port; the shell
wires it.
**Invariants:** the editor holds no rule of a valid story: every change is one of `stories/script`'s pure edit
operations, which refuse an edit that brings in a blocking issue the script didn't have; the store validates again on
save. It writes nothing but through `stories` and `audio`. Recordings made in a session that no stored story uses are
deleted when the editor closes (`RecordingTidier`), so an unsaved or undone recording leaves nothing behind.
**Internal layout:**
- `domain/editor_session.dart`: `EditorSession(script)`: the script now, undo and redo (`maxHistory` 50), `unsaved`
  (compared with the script last saved, which an undo can reach again), `markSaved`, the scene shown, the recordings
  made (`made`, `madeRecordings`). Pure Dart.
- `presentation/story_editor_controller.dart`: `StoryEditorController` (`ChangeNotifier`): loads the story
  (`EditorLoad` `loading | ready | missing`: gone, newer or unreadable can't be edited), `selectScene`, `setText`,
  `attach`, `remove`, `undo`, `redo`, `save` (throws what the store throws), `close` (the tidier), `fromScene`.
- `presentation/story_editor_screen.dart`: `StoryEditorScreen` with the line sheet (`editorLineSheet`): keys
  `editorUndo`, `editorRedo`, `editorSave`, `editorScene-<i>`, `editorPlayFromScene`, `editorLine-<n>`,
  `editorLineRecorded-<n>`, `editorLineField`, `editorRecord`, `editorLineDone`, the leave dialog `editorLeave…`.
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
  Script-->>Ed: Edited(script) | EditRefused(reason)
  Family->>Ed: Save
  Ed->>Lib: save(story with the edited script)
```

Tests: `EditorSession` (undo, redo, saved state, history bound), the screen at phone and tablet sizes in portrait and
landscape with a fake story library, recorder and stage (edit, record, save, undo/redo, leave asks, refused edits, a
failed save, play from a scene, a story that is gone, the tidier), and `integration_test/record_in_place_test.dart`.
