// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/story_script/story_script.dart';

/// A stage set screen as a story plays it now: its flat image (base and fixed figures painted
/// in) and the main colours of the drawing it stands on, for the stage effects.
final class ResolvedScreen {
  const ResolvedScreen(this.flat, {this.palette});

  final DrawingRef flat;

  /// ARGB, most important first; null when unknown.
  final List<int>? palette;
}

/// Finds the screen a [ScreenRef] names (ADR-0022, Decision 9); implemented over the stage sets.
abstract interface class ScreenResolver {
  /// The screen as it is now; null when its stage set or the screen is gone or the reference
  /// is not one this app writes.
  Future<ResolvedScreen?> resolve(ScreenRef screen);
}

/// A script ready to validate and play: its screens resolved, and the colours of the drawings
/// they now stand on.
typedef PlayableScript = ({
  StoryScript script,
  Map<DrawingRef, List<int>> palettes,
});

/// [script] with every [ScreenBackdrop] (scene backdrops and travel tiles) replaced by an
/// [ImageBackdrop] of its screen's current flat image, or by paper when it can't be resolved
/// (a deleted stage set or screen, an import without its stage set, an unreadable file). Each
/// screen is resolved once. A play-time copy: the stored script keeps its references.
Future<PlayableScript> resolveScreens(
    StoryScript script, ScreenResolver resolver) async {
  final found = <String, ResolvedScreen?>{};
  for (final scene in script.scenes) {
    for (final backdrop in [scene.backdrop, scene.travel?.tile]) {
      if (backdrop case ScreenBackdrop(:final screen)
          when !found.containsKey(screen.id)) {
        ResolvedScreen? resolved;
        try {
          resolved = await resolver.resolve(screen);
        } catch (_) {
          resolved = null;
        }
        found[screen.id] = resolved;
      }
    }
  }
  if (found.isEmpty) {
    return (script: script, palettes: const <DrawingRef, List<int>>{});
  }

  Backdrop resolve(Backdrop backdrop) => switch (backdrop) {
        ScreenBackdrop(:final screen) => switch (found[screen.id]) {
            final resolved? => ImageBackdrop(resolved.flat),
            null => Backdrop.paper,
          },
        _ => backdrop,
      };

  return (
    script: StoryScript(
      cast: script.cast,
      mood: script.mood,
      style: script.style,
      scenes: [
        for (final scene in script.scenes)
          Scene(
            id: scene.id,
            transition: scene.transition,
            backdrop: resolve(scene.backdrop),
            onStage: scene.onStage,
            travel: switch (scene.travel) {
              final travel? => Travel(
                  tile: resolve(travel.tile),
                  screens: travel.screens,
                  toward: travel.toward,
                  duration: travel.duration,
                  during: travel.during,
                  travellers: travel.travellers,
                ),
              null => null,
            },
            timeline: scene.timeline,
            stageWish: scene.stageWish,
          ),
      ],
    ),
    palettes: {
      for (final resolved in found.values)
        if (resolved?.palette case final palette?) resolved!.flat: palette,
    },
  );
}
