// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/l10n/app_localizations.dart';
import '../core/widgets/pick_back.dart';
import '../features/audio/audio.dart'
    show
        HintLine,
        ScreenHint,
        SoundsFindNotifier,
        SoundsTab,
        soundsFindProvider;
import '../features/drawings/drawings.dart';
import '../features/resources/resources.dart';
import '../features/stories/stories.dart';
import '../features/themes/themes.dart'
    show DrawnTabs, KIcons, PaperGround, ScreenHeading, TabSpec, themedRoute;
import 'item_links.dart';

/// The library's tabs, in their order on screen (usability round 5; the owner's answer 5).
enum LibraryTab { stories, images, figures, stageSets, sounds }

/// The library's last chosen tab, kept while the app runs: Stories at the start of the app,
/// the tab used last afterwards (plan library-filter-sort, Decision 5).
class LibraryTabNotifier extends Notifier<LibraryTab> {
  LibraryTabNotifier([this._first = LibraryTab.stories]);

  final LibraryTab _first;

  @override
  LibraryTab build() => _first;

  void choose(LibraryTab tab) => state = tab;
}

/// Scoped again for a trip into the library (`dependencies`).
final libraryTabProvider = NotifierProvider<LibraryTabNotifier, LibraryTab>(
    LibraryTabNotifier.new,
    dependencies: const []);

/// The family's library, opened from the home: one tab per kind of thing (stories, figures,
/// pictures, figures, stage sets, sounds), each found the same way (search, filters, sorting,
/// grouping and one pick mode; plan library-filter-sort, ADR-0032), with the shown tab's spoken hint (the library's overview first,
/// the first time; plan screen-hints). The modules provide the tab bodies (Sounds: `audio`'s
/// recordings, plan record-in-place). "Create a story" on the Stories tab opens the stories
/// module's chooser (plan one-tap-story); "Make a story" from a stage set, picked figures or a
/// picture opens its writer (plan prompt-screen).
///
/// The tabs' story doors come from `stories`' [LibraryStoryDoors]: from the home, or in the trip
/// form opened from the story maker (plan story-types-b-c, Decision 10; [visitLibrary]), which
/// shows [LibraryTripBar] on top; everything else works as usual on the trip, the scan included.
/// The trip's rules (what it collects, which doors it hides) are the stories module's (plan
/// review-fixes-one-tap-story, review E6); this screen only composes the tabs.
class LibraryHomeScreen extends ConsumerStatefulWidget {
  const LibraryHomeScreen(
      {super.key,
      this.onTryOnStage = tryOnStage,
      this.onTryStageSet = tryStageSet,
      this.onMakeStageSet = makeStageSet,
      this.onMakeStageSetDrafts = makeStageSetDrafts,
      this.doors = const LibraryStoryDoors.home()});

  /// The tabs' story doors: from the home, or on a trip from the story maker.
  final LibraryStoryDoors doors;

  /// Plays a show on a drawing (the theater's try-on-stage screen by default).
  final TryOnStage onTryOnStage;

  /// Plays a show with a stage set (the try-on-stage screen by default).
  final TryStageSet onTryStageSet;

  /// Makes a stage set from a drawing (the stories module's "stage set from an image").
  final MakeStageSet onMakeStageSet;

  /// Makes stage set drafts after the AI scan (the stories module's flow, pre-filled).
  final MakeStageSetDrafts onMakeStageSetDrafts;

  @override
  ConsumerState<LibraryHomeScreen> createState() => _LibraryHomeScreenState();
}

/// The story maker's door into the library and back ([VisitLibrary], plan story-types-b-c):
/// the library in its trip form; completes with what was added when the family goes back
/// ("Back to my story" or the system back). The trip has its own tab (it starts on Figures,
/// what a story is most often given) and its own search, filters and sorting, so it changes
/// nothing of what the family set in the library (plan library-filter-sort, Decision 4).
Future<LibraryTrip> visitLibrary(BuildContext context) async {
  final trip = LibraryTripCollector();
  final doors = LibraryStoryDoors.trip(trip);
  // The pages a link opens sit beside the library on the navigator: they read the trip's
  // doors from here while the trip lasts (plan item-pages-and-links).
  final container = ProviderScope.containerOf(context, listen: false);
  final current = container.read(libraryDoorsProvider.notifier);
  final before = container.read(libraryDoorsProvider);
  current.use(doors);
  try {
    await Navigator.of(context).push(themedRoute<void>((_) => _libraryOfItsOwn(
        LibraryHomeScreen(doors: doors),
        tab: LibraryTab.figures)));
  } finally {
    current.use(before);
  }
  return trip.collected;
}

/// [library] with its own tab and its own search, filters and sorting: it starts on [tab], with
/// [queries] set in their tabs, and changes nothing of what the family set in the library.
Widget _libraryOfItsOwn(LibraryHomeScreen library,
        {required LibraryTab tab,
        Map<FindProvider, ResourceQuery> queries = const {}}) =>
    ProviderScope(
      overrides: [
        libraryTabProvider.overrideWith(() => LibraryTabNotifier(tab)),
        for (final find in [
          storiesFindProvider,
          picturesFindProvider,
          figuresFindProvider,
          stageSetsFindProvider,
        ])
          find.overrideWith(
              () => FindNotifier(queries[find] ?? const ResourceQuery())),
        soundsFindProvider.overrideWith(SoundsFindNotifier.new),
      ],
      child: library,
    );

/// Opens the library on the tab of [kind] (figures, stage sets or stories) with its filter
/// "From picture" set to [picture]: the door of a done row of "Made together"
/// ([thingsOfPictureProvider]). The filter shows as the tab's mark and is taken away like any
/// other; what the family set in the library stays as it is ([_libraryOfItsOwn]). Its route is
/// named like a thing's page ([ItemLinks.isItemRoute]), so a link from a page above it returns
/// to a page that is open below instead of opening it again.
Future<void> openThingsOfPicture(
    BuildContext context, ResourceKind kind, DrawingId picture) async {
  final (tab, find, group) = switch (kind) {
    ResourceKind.figure => (
        LibraryTab.figures,
        figuresFindProvider,
        FigureFind.picture
      ),
    ResourceKind.stageSet => (
        LibraryTab.stageSets,
        stageSetsFindProvider,
        StageSetFind.picture
      ),
    ResourceKind.story => (
        LibraryTab.stories,
        storiesFindProvider,
        StoryFind.picture
      ),
    _ => throw ArgumentError('No library tab shows a ${kind.name} by picture'),
  };
  await Navigator.of(context).push(themedRoute<void>(
      settings:
          RouteSettings(name: 'item/library/${tab.name}/${picture.value}'),
      (_) => _libraryOfItsOwn(const LibraryHomeScreen(), tab: tab, queries: {
            find: const ResourceQuery().withChosen(group, {picture.value}),
          })));
}

class _LibraryHomeScreenState extends ConsumerState<LibraryHomeScreen>
    with SingleTickerProviderStateMixin {
  final _bodiesKey = GlobalKey();
  late final LibraryTabNotifier _remembered =
      ref.read(libraryTabProvider.notifier);
  late final TabController _controller = TabController(
    length: LibraryTab.values.length,
    initialIndex: ref.read(libraryTabProvider).index,
    vsync: this,
  );

  @override
  void initState() {
    super.initState();
    _controller.addListener(_remember);
  }

  void _remember() => _remembered.choose(LibraryTab.values[_controller.index]);

  @override
  void dispose() {
    _controller
      ..removeListener(_remember)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final doors = widget.doors;
    final tabs = [
      for (final tab in LibraryTab.values)
        TabSpec(
          key: ValueKey('libraryTab-${tab.name}'),
          label: switch (tab) {
            LibraryTab.stories => l10n.tabStories,
            LibraryTab.figures => l10n.tabFigures,
            LibraryTab.stageSets => l10n.tabStageSets,
            LibraryTab.images => l10n.tabImages,
            LibraryTab.sounds => l10n.tabSounds,
          },
          icon: switch (tab) {
            LibraryTab.stories => KIcons.stories,
            LibraryTab.figures => KIcons.figures,
            LibraryTab.stageSets => KIcons.stageSets,
            LibraryTab.images => KIcons.pictures,
            LibraryTab.sounds => KIcons.sounds,
          },
        ),
    ];
    // A phone held sideways has too little height for a heading, a row of tabs and a bar
    // above the grid (usability U13): the tabs stand in a rail at the side, and the grid
    // keeps the height.
    final rail = libraryTabsAtSide(MediaQuery.sizeOf(context));
    final heading = ScreenHeading(
      l10n.library,
      screenId: 'library',
      pictures: true,
      actions: [
        // The tab's hint; the library's overview comes first the first time (plan
        // screen-hints).
        ListenableBuilder(
          listenable: _controller,
          builder: (context, _) {
            final (id, text) =
                _hintOf(l10n, LibraryTab.values[_controller.index]);
            return ScreenHint(
                id: id,
                text: text,
                lead: HintLine('library', l10n.hintLibrary));
          },
        ),
      ],
    );
    Widget drawnTabs(Axis axis) => ListenableBuilder(
          listenable: _controller,
          builder: (context, _) => DrawnTabs(
            key: const ValueKey('libraryTabs'),
            tabs: tabs,
            index: _controller.index,
            onChanged: _controller.animateTo,
            axis: axis,
          ),
        );
    final bodies = TabBarView(
      controller: _controller,
      children: [
        for (final tab in LibraryTab.values)
          // Each body knows whether it is the tab on screen (`ShownPage`): the others
          // are kept alive beside it and must not hold the system's back.
          ListenableBuilder(
            listenable: _controller,
            builder: (context, child) =>
                ShownPage(shown: _controller.index == tab.index, child: child!),
            child: switch (tab) {
              LibraryTab.stories => StoriesTab(
                  onMakeStory: doors.createStory,
                  onOpenDraft: doors.openDraft,
                  onMakeNewFrom: doors.makeNewFrom,
                  onTranslate: doors.translate),
              LibraryTab.figures => FiguresTab(
                  onMakeStory: doors.withFigures, addToStory: doors.addToStory),
              LibraryTab.stageSets => StageSetsTab(
                  onTry: widget.onTryStageSet,
                  onMakeStory: doors.onStageSet,
                  addToStory: doors.addToStory),
              LibraryTab.images => ImagesTab(
                  onMakeStory: doors.withPictures,
                  onTryOnStage: widget.onTryOnStage,
                  onMakeStageSet: widget.onMakeStageSet,
                  onMakeStageSetDrafts: widget.onMakeStageSetDrafts,
                  maxImagesPerStageSet: StageSetLimits.maxScreens),
              LibraryTab.sounds => const SoundsTab(),
            },
          ),
      ],
    );
    final content = Column(children: [
      heading,
      if (!rail)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: drawnTabs(Axis.horizontal),
        ),
      if (doors.onTrip) const LibraryTripBar(),
      // One state both ways round: turning the phone keeps each tab's picks and place.
      Expanded(child: KeyedSubtree(key: _bodiesKey, child: bodies)),
    ]);
    return Scaffold(
      body: PaperGround(
        child: SafeArea(
          child: rail
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsetsDirectional.only(
                          start: 4, top: 4, bottom: 4),
                      child: drawnTabs(Axis.vertical),
                    ),
                    Expanded(child: content),
                  ],
                )
              : content,
        ),
      ),
    );
  }

  static (String, String) _hintOf(AppLocalizations l10n, LibraryTab tab) =>
      switch (tab) {
        LibraryTab.stories => ('library.stories', l10n.hintLibraryStories),
        LibraryTab.figures => ('library.figures', l10n.hintLibraryFigures),
        LibraryTab.stageSets => (
            'library.stageSets',
            l10n.hintLibraryStageSets
          ),
        LibraryTab.images => ('library.images', l10n.hintLibraryImages),
        LibraryTab.sounds => ('library.sounds', l10n.hintLibrarySounds),
      };
}

/// Whether the library's tabs stand in a rail at the side in a screen of [size] (usability
/// U13): a phone held sideways. On a tablet and upright they are a row on top.
bool libraryTabsAtSide(Size size) =>
    size.width > size.height && size.height < 600;
