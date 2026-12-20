// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/misc.dart' show Override;

import '../features/editor/editor.dart' show EditorStoryEditing;
import '../features/stories/stories.dart' show storyEditingOverrides;

/// Wires the story editor `stories`' screens open (plan record-in-place, Decision 2;
/// ADR-0023): the `editor` module's [EditorStoryEditing] behind `stories`' `StoryEditing`
/// port, so `stories` doesn't use `editor`. Applied by `lib/main.dart`'s scope and by the
/// integration tests that edit from a `stories` screen, like `stageOverrides()`.
List<Override> editorOverrides() =>
    storyEditingOverrides(const EditorStoryEditing());
