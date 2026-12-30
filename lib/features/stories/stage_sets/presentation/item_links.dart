// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart' show ItemLinks;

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
