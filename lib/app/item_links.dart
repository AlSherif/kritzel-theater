// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:material_ui/material_ui.dart';

import '../features/audio/audio.dart' as audio;
import '../features/drawings/drawings.dart' as drawings;
import '../features/resources/resources.dart';
import '../features/stories/stories.dart' as stories;

/// The pages that are open, bottom first (ADR-0033, Decision 2): the app's navigator reports
/// to it (`lib/app/app.dart`), so [openItem] returns to a thing's page that is already open
/// below instead of opening it a second time.
class ItemRoutes extends NavigatorObserver {
  final _routes = <Route<Object?>>[];

  /// Whether a route named [name] is open.
  bool isOpen(String name) => _routes.any((r) => r.settings.name == name);

  @override
  void didPush(Route<Object?> route, Route<Object?>? previousRoute) =>
      _routes.add(route);

  @override
  void didPop(Route<Object?> route, Route<Object?>? previousRoute) =>
      _routes.remove(route);

  @override
  void didRemove(Route<Object?> route, Route<Object?>? previousRoute) =>
      _routes.remove(route);

  @override
  void didReplace({Route<Object?>? newRoute, Route<Object?>? oldRoute}) {
    final at = oldRoute == null ? -1 : _routes.indexOf(oldRoute);
    if (at < 0) {
      if (newRoute != null) _routes.add(newRoute);
    } else if (newRoute == null) {
      _routes.removeAt(at);
    } else {
      _routes[at] = newRoute;
    }
  }
}

/// The app's open pages; `KritzelTheaterApp` hands it to its navigator.
final itemRoutesProvider = Provider<ItemRoutes>((ref) => ItemRoutes());

/// The thing whose page shows [item]: a plate's is its figure page, a screen's its stage
/// set's (a screen's reference is `<stageSetId>/<screenId>`).
ResourceRef pageOf(ResourceRef item) => switch (item.kind) {
      ResourceKind.plate => ResourceRef(ResourceKind.figure, item.id),
      ResourceKind.screen =>
        ResourceRef(ResourceKind.stageSet, item.id.split('/').first),
      _ => item,
    };

/// Opens the page of [item] (ADR-0033, Decision 2): the one implementation behind every
/// module's `ItemLinks.open`. A page that is already open below is returned to (everything
/// above it closes); otherwise the owner's opener shows it. It maps a kind to its owner's
/// opener and holds no rule of its own (`test/architecture/item_links_guard_test.dart`).
Future<void> openItem(BuildContext context, ResourceRef item) async {
  final page = pageOf(item);
  final name = drawings.ItemLinks.routeName(page);
  final routes = ProviderScope.containerOf(context, listen: false)
      .read(itemRoutesProvider);
  if (routes.isOpen(name)) {
    Navigator.of(context).popUntil((route) => route.settings.name == name);
    return;
  }
  switch (page.kind) {
    case ResourceKind.figure:
      await drawings.openFigure(context, drawings.FigureId(page.id));
    case ResourceKind.stageSet:
      await stories.openStageSet(context, stories.StageSetId(page.id));
    default:
      // No page of its own yet.
      break;
  }
}

/// A small picture of [item], built by its owner (ADR-0033, Decision 2).
Widget previewItem(ResourceRef item, {double size = 72}) {
  final page = pageOf(item);
  return SizedBox.square(
    dimension: size,
    child: switch (page.kind) {
      ResourceKind.figure =>
        drawings.FigureSprite(figure: drawings.FigureId(page.id)),
      _ => const SizedBox.shrink(),
    },
  );
}

/// Wires the doors between the things' pages (ADR-0033): each module with pages gets the same
/// pair, [openItem] and [previewItem]. Part of `appOverrides()`.
List<Override> itemLinksOverrides() => [
      drawings.drawingsItemLinksProvider.overrideWithValue(
          const drawings.ItemLinks(open: openItem, preview: previewItem)),
      stories.storiesItemLinksProvider.overrideWithValue(
          const stories.ItemLinks(open: openItem, preview: previewItem)),
      audio.soundItemLinksProvider.overrideWithValue(
          const audio.ItemLinks(open: openItem, preview: previewItem)),
    ];
