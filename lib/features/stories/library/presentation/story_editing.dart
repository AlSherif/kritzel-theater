// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:material_ui/material_ui.dart';

import '../../script/script.dart' show LinePath;
import '../domain/story.dart';

/// Where the story screens open the story editor (plan record-in-place, Decision 2; ADR-0023):
/// `stories` doesn't use `editor`; the editor implements this port and the app shell wires it
/// ([storyEditingOverrides]), like [StoryStage].
abstract interface class StoryEditing {
  /// Opens the stored story [story] in the editor, with [at] at that line (its scene shown and
  /// the line open to change; plan language-check). Completes when the editor is closed.
  Future<void> edit(BuildContext context, StoryId story, {LinePath? at});
}

/// The editor before the app shell wired one: every call throws `StateError('StoryEditing not
/// wired')`.
class UnwiredStoryEditing implements StoryEditing {
  const UnwiredStoryEditing();

  @override
  Future<void> edit(BuildContext context, StoryId story, {LinePath? at}) =>
      throw StateError('StoryEditing not wired');
}

/// The editor the story screens open; unwired until the app shell overrides it.
final storyEditingProvider =
    Provider<StoryEditing>((ref) => const UnwiredStoryEditing());

/// The override that wires [editing] into the module. The composition root applies it
/// (`lib/app/editor_wiring.dart`); tests that edit from a `stories` screen too.
List<Override> storyEditingOverrides(StoryEditing editing) =>
    [storyEditingProvider.overrideWithValue(editing)];
