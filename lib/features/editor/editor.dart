// SPDX-License-Identifier: AGPL-3.0-or-later

/// editor: the story editor (plan record-in-place; ADR-0023): composed of `stories` (load, save,
/// the script's pure edit operations), `audio` (the record sheet, the recordings) and the theater
/// (play from a scene, through `stories`' `StoryStage`). It owns no data and holds only the
/// session (selection, undo and redo, unsaved changes); every rule of a valid story lives in
/// `stories/script`. `stories`' screens open it through the [StoryEditing] port the app shell
/// wires to [EditorStoryEditing].
///
/// Public entry point of the module: other modules import only this file. See
/// docs/modules/editor.md.
library;

export 'presentation/editor_story_editing.dart' show EditorStoryEditing;
export 'presentation/story_editor_screen.dart' show StoryEditorScreen;
