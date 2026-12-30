// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the page of [item], whoever owns it (ADR-0033).
typedef OpenItem = Future<void> Function(
    BuildContext context, ResourceRef item);

/// A small picture of [item], built by its owner.
typedef ItemPreview = Widget Function(ResourceRef item, {double size});

/// The two doors from `stories`' pages to a thing's page, whoever owns it (ADR-0033): a stage
/// set's pictures and stories, a story's stage sets, figures and pictures. The app shell fills
/// them (`lib/app/item_links.dart`); unwired, a row shows the title without a picture and does
/// not open. Declared in the `stage_sets` part, which every part with screens may use.
final class ItemLinks {
  const ItemLinks(
      {required OpenItem this.open, required ItemPreview this.preview});

  /// Nothing is wired: no pictures, nothing opens.
  const ItemLinks.unwired()
      : open = null,
        preview = null;

  final OpenItem? open;
  final ItemPreview? preview;

  /// The name of the route that shows [item]'s page: every owner's opener gives its page's
  /// route this name, so the shell finds a page that is already open below.
  static String routeName(ResourceRef item) =>
      'item/${item.kind.name}/${item.id}';

  /// The settings of [item]'s page route ([routeName]).
  static RouteSettings routeOf(ResourceRef item) =>
      RouteSettings(name: routeName(item));
}

/// `stories`' doors to the things' pages; the app shell wires them
/// (`lib/app/app_overrides.dart`).
final storiesItemLinksProvider =
    Provider<ItemLinks>((ref) => const ItemLinks.unwired());
