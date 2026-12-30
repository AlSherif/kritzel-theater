// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart'
    show ItemLinks, OpenItem;
import 'package:material_ui/material_ui.dart' show BuildContext;

import '../domain/stage_set.dart' show StageSetId;

// The doors' type is `drawings`' (ADR-0033): `stories` uses `drawings` anyway, and one type
// keeps a file that reads both modules' entries free of a name clash.
export 'package:kritzel_theater/features/drawings/drawings.dart'
    show ItemLinks, ItemPreview, OpenItem;

/// `stories`' doors to the things' pages, whoever owns them (ADR-0033): a stage set's pictures
/// and stories, a story's stage sets, figures and pictures. The app shell wires them
/// (`lib/app/app_overrides.dart`, `lib/app/item_links.dart`); unwired, a row shows the title
/// without a picture and does not open. Declared in the `stage_sets` part, which every part
/// with screens may use.
final storiesItemLinksProvider =
    Provider<ItemLinks>((ref) => const ItemLinks.unwired());

/// "Story in one tap" on the stage set [stageSet] (plan one-tap-from-anywhere): the one-tap
/// screen, which goes straight to the writing.
typedef StoryOnStageSetInOneTap = void Function(
    BuildContext context, StageSetId stageSet);

/// The door to "Story in one tap" from a stage set's page; the app shell wires it
/// (`lib/app/app_overrides.dart`) with the `one_tap` part's screen. Null: not offered
/// (unwired, or on a trip from the story maker, which starts no other story).
final stageSetOneTapProvider =
    Provider<StoryOnStageSetInOneTap?>((ref) => null);

/// The door to "Made together" from a stage set's and a story's page (ADR-0033, decision 5;
/// plan made-together): the chain of a picture or a story. The page is the part `one_tap`'s,
/// above the parts these pages live in; the app shell wires this door
/// (`lib/app/made_together_wiring.dart`). Null: unwired, the pages show no such row.
final storiesMadeTogetherProvider = Provider<OpenItem?>((ref) => null);
