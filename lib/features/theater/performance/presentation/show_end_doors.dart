// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/stories/stories.dart' show StoryId;
import 'package:material_ui/material_ui.dart' show BuildContext;

/// The ways on at the end of a stored story's show, beside "Play again" (plan made-together;
/// ADR-0033, decision 5): "Edit" (the story editor, which the theater may not know, ADR-0023)
/// and "Made together" (the stories module's page). Both are doors the app shell fills
/// (`lib/app/made_together_wiring.dart`), so the end of a show has one way for all of them; a
/// null door leaves its button out. Each is called with a context below the theater, after
/// the theater closed.
final class ShowEndDoors {
  const ShowEndDoors({this.edit, this.madeTogether});

  final Future<void> Function(BuildContext context, StoryId story)? edit;
  final Future<void> Function(BuildContext context, StoryId story)?
      madeTogether;
}

/// The doors of this app; unwired, the end of a show offers "Play again" alone.
final showEndDoorsProvider =
    Provider<ShowEndDoors>((ref) => const ShowEndDoors());
