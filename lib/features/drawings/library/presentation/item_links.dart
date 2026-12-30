// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the page of [item], whoever owns it (ADR-0033).
typedef OpenItem = Future<void> Function(
    BuildContext context, ResourceRef item);

/// A small picture of [item], built by its owner.
typedef ItemPreview = Widget Function(ResourceRef item, {double size});

/// The two doors from `drawings`' pages to the things of other modules (ADR-0033): a picture's
/// stage sets and stories, a figure's users. The app shell fills them
/// (`lib/app/item_links.dart`); unwired, a row shows the title without a picture and does not
/// open. Declared in the `library` part, so the AI scan reaches a figure's page through it too
/// ("Rename the figure" after the language check; review "Easy AI access & content safety", G9).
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

  /// Whether [settings] are those of a thing's page ([routeName]).
  static bool isItemRoute(RouteSettings settings) =>
      settings.name?.startsWith('item/') ?? false;

  /// The settings of [item]'s page route ([routeName]).
  static RouteSettings routeOf(ResourceRef item) =>
      RouteSettings(name: routeName(item));
}

/// `drawings`' doors to other modules' things; the app shell wires them
/// (`lib/app/app_overrides.dart`).
final drawingsItemLinksProvider =
    Provider<ItemLinks>((ref) => const ItemLinks.unwired());
