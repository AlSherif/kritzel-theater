// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import 'story_editor_screen.dart';

/// The editor's side of `stories`' [StoryEditing] port (plan record-in-place, Decision 2): opens
/// [StoryEditorScreen]. The app shell wires it (`lib/app/editor_wiring.dart`).
final class EditorStoryEditing implements StoryEditing {
  const EditorStoryEditing();

  @override
  Future<void> edit(BuildContext context, StoryId story, {LinePath? at}) =>
      Navigator.of(context).push(themedRoute<void>(
        (_) => StoryEditorScreen(story: story, at: at),
      ));
}
