// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/l10n/app_localizations.dart';
import '../features/audio/audio.dart' show HintLine, ScreenHint, SoundsTab;
import '../features/drawings/drawings.dart';
import '../features/stories/stories.dart';
import '../features/theater/theater.dart'
    show ImageShow, StageSetShow, TryOnStageScreen;

/// The library's tabs, in their order on screen.
enum LibraryTab { stories, figures, stageSets, images, sounds }

/// The library's last chosen tab, kept while the app runs (starts on Figures).
class LibraryTabNotifier extends Notifier<LibraryTab> {
  @override
  LibraryTab build() => LibraryTab.figures;

  void choose(LibraryTab tab) => state = tab;
}

final libraryTabProvider =
    NotifierProvider<LibraryTabNotifier, LibraryTab>(LibraryTabNotifier.new);

/// The family's library, opened from the home: one tab per kind of thing (stories, figures,
/// stage sets, images, sounds), with the shown tab's spoken hint (the library's overview first,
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
      this.onTryOnStage = _tryOnStage,
      this.onTryStageSet = _tryStageSet,
      this.onMakeStageSet = _makeStageSet,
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
/// ("Back to my story" or the system back).
Future<LibraryTrip> visitLibrary(BuildContext context) async {
  final trip = LibraryTripCollector();
  await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => LibraryHomeScreen(doors: LibraryStoryDoors.trip(trip))));
  return trip.collected;
}

void _tryOnStage(BuildContext context, DrawingId drawing) =>
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => TryOnStageScreen(choice: ImageShow(drawing))));

void _tryStageSet(BuildContext context, StageSetId stageSet) =>
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => TryOnStageScreen(choice: StageSetShow(stageSet))));

void _makeStageSet(BuildContext context, List<DrawingId> drawings) =>
    makeStageSetFromImages(context, drawings);

class _LibraryHomeScreenState extends ConsumerState<LibraryHomeScreen>
    with SingleTickerProviderStateMixin {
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

  /// "Existing figures" / "Existing stage sets" on an image: that tab, by image, at [drawing].
  void _showFigures(BuildContext context, DrawingId drawing) {
    showFiguresOf(ref, drawing);
    _controller.animateTo(LibraryTab.figures.index);
  }

  void _showStageSets(BuildContext context, DrawingId drawing) {
    showStageSetsOf(ref, drawing);
    _controller.animateTo(LibraryTab.stageSets.index);
  }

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
    // Keeps the tabs' focus alive while the library is open; a later visit starts afresh.
    ref
      ..watch(figuresFocusProvider)
      ..watch(stageSetsFocusProvider);
    final tabs = [
      for (final tab in LibraryTab.values)
        switch (tab) {
          LibraryTab.stories => (tab, Icons.auto_stories, l10n.tabStories),
          LibraryTab.figures => (tab, Icons.emoji_people, l10n.tabFigures),
          LibraryTab.stageSets => (tab, Icons.landscape, l10n.tabStageSets),
          LibraryTab.images => (tab, Icons.photo_library, l10n.tabImages),
          LibraryTab.sounds => (tab, Icons.music_note, l10n.tabSounds),
        },
    ];
    final scrollable = !_labelsFit(context, [for (final t in tabs) t.$3]);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.library),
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
        bottom: TabBar(
          key: const ValueKey('libraryTabs'),
          controller: _controller,
          isScrollable: scrollable,
          tabAlignment: scrollable ? TabAlignment.start : TabAlignment.fill,
          tabs: [
            for (final (tab, icon, label) in tabs)
              Tab(
                key: ValueKey('libraryTab-${tab.name}'),
                icon: Icon(icon),
                text: label,
              ),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(children: [
          if (doors.onTrip) const LibraryTripBar(),
          Expanded(
              child: TabBarView(
            controller: _controller,
            children: [
              for (final tab in LibraryTab.values)
                switch (tab) {
                  LibraryTab.stories => StoriesTab(
                      onMakeStory: doors.createStory,
                      onOpenDraft: doors.openDraft,
                      onMakeNewFrom: doors.makeNewFrom,
                      onTranslate: doors.translate),
                  LibraryTab.figures => FiguresTab(
                      onMakeStory: doors.withFigures,
                      addToStory: doors.addToStory),
                  LibraryTab.stageSets => StageSetsTab(
                      onTry: widget.onTryStageSet,
                      onMakeStory: doors.onStageSet,
                      addToStory: doors.addToStory),
                  LibraryTab.images => ImagesTab(
                      onMakeStory: doors.withPictures,
                      onTryOnStage: widget.onTryOnStage,
                      onMakeStageSet: widget.onMakeStageSet,
                      onMakeStageSetDrafts: widget.onMakeStageSetDrafts,
                      maxImagesPerStageSet: StageSetLimits.maxScreens,
                      onShowFigures: _showFigures,
                      onShowStageSets: _showStageSets),
                  LibraryTab.sounds => const SoundsTab(),
                },
            ],
          )),
        ]),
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

  /// Whether every tab label fits into an equal share of the tab bar's width (the screen
  /// without its side insets, as the app bar's safe area leaves it; else the tab bar scrolls
  /// instead of cutting labels off).
  bool _labelsFit(BuildContext context, List<String> labels) {
    final theme = TabBarTheme.of(context);
    final style = theme.labelStyle ?? Theme.of(context).textTheme.titleSmall;
    final padding = theme.labelPadding?.horizontal ?? 32;
    final width = MediaQuery.sizeOf(context).width -
        MediaQuery.paddingOf(context).horizontal;
    final share = width / labels.length;
    for (final label in labels) {
      final painter = TextPainter(
        text: TextSpan(text: label, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      // At least the icon's width; the tab's label padding is 16 on each side by default.
      final needed = math.max(painter.width, 24.0) + padding;
      painter.dispose();
      if (needed > share) return false;
    }
    return true;
  }
}
