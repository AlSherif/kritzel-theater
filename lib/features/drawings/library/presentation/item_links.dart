// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/ids.dart' show DrawingId;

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

/// "Story in one tap" from saved [pictures] (plan one-tap-from-anywhere): the stories module's
/// one-tap screen, which skips what each picture already has.
typedef StoryInOneTap = void Function(
    BuildContext context, List<DrawingId> pictures);

/// The door to "Story in one tap" from a picture's page, the Pictures tab's pick bar and the
/// end of a scan; the app shell wires it (`lib/app/app_overrides.dart`). Null: not offered
/// (unwired, or on a trip from the story maker, which starts no other story).
final storyInOneTapProvider = Provider<StoryInOneTap?>((ref) => null);

/// The pictures a one-tap run works on now: deleting one or cutting more out of it waits until
/// the run is over (owner, 2026-12-30), and every place that offers either says so. Who runs
/// what is the stories module's knowledge; the app shell wires it
/// (`lib/app/one_tap_wiring.dart`). Unwired: none.
final picturesInOneTapProvider = Provider<Set<DrawingId>>((ref) => const {});

/// The door to "Made together" (ADR-0033, decision 5; plan made-together): the chain from
/// picture to story of [item], a picture here. The page is the stories module's; the app shell
/// wires this door (`lib/app/made_together_wiring.dart`). Null: unwired, the pages show no
/// such row.
final drawingsMadeTogetherProvider = Provider<OpenItem?>((ref) => null);
