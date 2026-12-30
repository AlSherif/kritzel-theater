// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../features/audio/audio.dart' as audio;
import '../features/drawings/drawings.dart' as drawings;
import '../features/resources/resources.dart';
import '../features/stories/stories.dart' as stories;
import '../features/theater/theater.dart' as theater;

/// The pages that are open, bottom first (ADR-0033, Decision 2): the app's navigator reports
/// to it (`lib/app/app.dart`), so [openItem] returns to a thing's page that is already open
/// below instead of opening it a second time.
class ItemRoutes extends NavigatorObserver {
  final _routes = <Route<Object?>>[];

  /// Whether a route named [name] is open.
  bool isOpen(String name) => _routes.any((r) => r.settings.name == name);

  /// Whether the page named [name] is open with nothing but other things' pages (and their
  /// dialogs, sheets and menus) above it: returning to it then closes pages only, never a
  /// screen of a flow in between (the story maker, a library trip, an editor), whose input
  /// would be lost unasked.
  bool canReturnTo(String name) {
    final at = _routes.lastIndexWhere((r) => r.settings.name == name);
    return at >= 0 &&
        _routes.skip(at + 1).every((r) =>
            r is PopupRoute || drawings.ItemLinks.isItemRoute(r.settings));
  }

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

/// The story doors the library's tabs and the things' pages use now: the home's, or the
/// trip's while the story maker visits the library (`visitLibrary` sets and resets it; the
/// rules of each form are `stories`', [stories.LibraryStoryDoors]). One value for the whole
/// app, because a page opened through a link sits on the navigator beside the library, not
/// inside it.
class LibraryDoorsNotifier extends Notifier<stories.LibraryStoryDoors> {
  @override
  stories.LibraryStoryDoors build() => const stories.LibraryStoryDoors.home();

  void use(stories.LibraryStoryDoors doors) => state = doors;
}

final libraryDoorsProvider =
    NotifierProvider<LibraryDoorsNotifier, stories.LibraryStoryDoors>(
        LibraryDoorsNotifier.new);

/// Plays a show on a picture (the theater's try-on-stage screen).
void tryOnStage(BuildContext context, drawings.DrawingId drawing) =>
    Navigator.of(context).push(themedRoute<void>(
        (_) => theater.TryOnStageScreen(choice: theater.ImageShow(drawing))));

/// Plays a show with a stage set (the theater's try-on-stage screen).
void tryStageSet(BuildContext context, stories.StageSetId stageSet) =>
    Navigator.of(context).push(themedRoute<void>((_) =>
        theater.TryOnStageScreen(choice: theater.StageSetShow(stageSet))));

/// Makes a stage set from pictures (`stories`' "stage set from an image").
void makeStageSet(BuildContext context, List<drawings.DrawingId> pictures) =>
    stories.makeStageSetFromImages(context, pictures);

/// The doors of a picture's page: the same ones the Pictures tab gets.
drawings.PictureDoors pictureDoors(stories.LibraryStoryDoors doors) =>
    drawings.PictureDoors(
        onTryOnStage: tryOnStage,
        onMakeStageSet: makeStageSet,
        onMakeStageSetDrafts: stories.makeStageSetDrafts,
        onMakeStory: doors.withPictures);

/// The doors of a stage set's page: the same ones the Stage sets tab gets.
stories.StageSetDoors stageSetDoors(stories.LibraryStoryDoors doors) =>
    stories.StageSetDoors(
        onTry: tryStageSet,
        onMakeStory: doors.onStageSet,
        addToStory: doors.addToStory);

/// The doors of a story's page: the same ones the Stories tab gets.
stories.StoryDoors storyDoors(stories.LibraryStoryDoors doors) =>
    stories.StoryDoors(
        onOpenDraft: doors.openDraft,
        onMakeNewFrom: doors.makeNewFrom,
        onTranslate: doors.translate);

/// The thing whose page shows [item]: a plate's is its figure page, a screen's its stage
/// set's (a screen's reference is `<stageSetId>/<screenId>`).
ResourceRef pageOf(ResourceRef item) => switch (item.kind) {
      ResourceKind.plate => ResourceRef(ResourceKind.figure, item.id),
      ResourceKind.screen =>
        ResourceRef(ResourceKind.stageSet, item.id.split('/').first),
      _ => item,
    };

/// Opens the page of [item] (ADR-0033, Decision 2): the one implementation behind every
/// module's `ItemLinks.open`. A page that is already open below, with only other pages above
/// it, is returned to (those pages close); otherwise the owner's opener shows it. It maps a kind to its owner's
/// opener and holds no rule of its own (`test/architecture/item_links_guard_test.dart`).
Future<void> openItem(BuildContext context, ResourceRef item) async {
  final page = pageOf(item);
  final name = drawings.ItemLinks.routeName(page);
  final container = ProviderScope.containerOf(context, listen: false);
  // Only across pages: with a flow in between, the page opens anew on top (code review).
  if (container.read(itemRoutesProvider).canReturnTo(name)) {
    Navigator.of(context).popUntil((route) => route.settings.name == name);
    return;
  }
  final doors = container.read(libraryDoorsProvider);
  switch (page.kind) {
    case ResourceKind.drawing:
      await drawings.openPicture(context, drawings.DrawingId(page.id),
          doors: pictureDoors(doors));
    case ResourceKind.figure:
      await drawings.openFigure(context, drawings.FigureId(page.id));
    case ResourceKind.stageSet:
      await stories.openStageSet(context, stories.StageSetId(page.id),
          doors: stageSetDoors(doors));
    case ResourceKind.story:
      await stories.openStory(context, stories.StoryId(page.id),
          doors: storyDoors(doors));
    case ResourceKind.recording:
      await audio.openSound(context, audio.RecordingId(page.id));
    default:
      // A kind this version doesn't know (ADR-0026): nothing to open.
      break;
  }
}

/// A small picture of [item], built by its owner (ADR-0033, Decision 2).
Widget previewItem(ResourceRef item, {double size = 72}) {
  final page = pageOf(item);
  return SizedBox.square(
    dimension: size,
    child: switch (page.kind) {
      ResourceKind.drawing =>
        drawings.PicturePreview(picture: drawings.DrawingId(page.id)),
      ResourceKind.figure =>
        drawings.FigureSprite(figure: drawings.FigureId(page.id)),
      ResourceKind.stageSet =>
        stories.StageSetPreview(stageSet: stories.StageSetId(page.id)),
      ResourceKind.story =>
        stories.StoryPreview(story: stories.StoryId(page.id)),
      ResourceKind.recording => const DrawnIcon(KIcons.mic, size: 32),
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
