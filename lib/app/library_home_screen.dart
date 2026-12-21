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
/// With a [trip] it is the library opened from the story maker (plan story-types-b-c, Decision
/// 10): a bar on top says "Back to my story"; in the Figures and Stage sets tabs "Add to my
/// story" takes the place of "Make a story" and collects into [trip] (the library stays open);
/// the doors that would start another story are left out (Stories tab's "Create a story", the
/// Images tab's "Make a story"); everything else works as usual, the scan included.
class LibraryHomeScreen extends ConsumerStatefulWidget {
  const LibraryHomeScreen(
      {super.key,
      this.onTryOnStage = _tryOnStage,
      this.onTryStageSet = _tryStageSet,
      this.onMakeStageSet = _makeStageSet,
      this.onMakeStageSetDrafts = makeStageSetDrafts,
      this.trip});

  /// What a trip from the story maker collects; null for the library opened from the home.
  final LibraryTripCollector? trip;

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

/// What the family adds to the story on a trip from the story maker ("Add to my story"), each
/// once, in order.
class LibraryTripCollector {
  final _stageSets = <StageSetId>[];
  final _figures = <FigureId>[];

  void addStageSet(StageSetId id) {
    if (!_stageSets.contains(id)) _stageSets.add(id);
  }

  void addFigures(Iterable<FigureId> ids) {
    for (final id in ids) {
      if (!_figures.contains(id)) _figures.add(id);
    }
  }

  LibraryTrip get collected =>
      LibraryTrip(stageSets: _stageSets, figures: _figures);
}

/// The story maker's door into the library and back ([VisitLibrary], plan story-types-b-c):
/// the library in its trip form; completes with what was added when the family goes back
/// ("Back to my story" or the system back).
Future<LibraryTrip> visitLibrary(BuildContext context) async {
  final trip = LibraryTripCollector();
  await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => LibraryHomeScreen(trip: trip)));
  return trip.collected;
}

// The writer's doors (plan prompt-screen, Decision 1): the tabs don't use the writer. The
// Stories tab's "Create a story" opens the same chooser as the home (plan one-tap-story).
void _makeStory(BuildContext context) => openCreateStory(context);

void _makeStoryOn(BuildContext context, StageSetId stageSet) =>
    openStoryMaker(context, stageSets: [stageSet]);

void _makeStoryWith(BuildContext context,
        {List<DrawingId> pictures = const [],
        List<FigureId> figures = const []}) =>
    openStoryMaker(context, pictures: pictures, figures: figures);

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

  void _added(BuildContext context) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(SnackBar(
        key: const ValueKey('tripAdded'),
        content: Text(AppLocalizations.of(context).tripAdded)));
  }

  void _addFigures(BuildContext context,
      {List<DrawingId> pictures = const [],
      List<FigureId> figures = const []}) {
    widget.trip?.addFigures(figures);
    _added(context);
  }

  void _addStageSet(BuildContext context, StageSetId stageSet) {
    widget.trip?.addStageSet(stageSet);
    _added(context);
  }

  Widget _tripBar(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Material(
      key: const ValueKey('tripBar'),
      color: colors.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        child: Row(children: [
          Expanded(
            child: Text(l10n.tripLine,
                style: TextStyle(color: colors.onSecondaryContainer)),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            key: const ValueKey('tripBack'),
            style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back),
            label: Text(l10n.tripBack),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final trip = widget.trip != null;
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
          if (trip) _tripBar(context),
          Expanded(
              child: TabBarView(
            controller: _controller,
            children: [
              for (final tab in LibraryTab.values)
                switch (tab) {
                  LibraryTab.stories => trip
                      // On the trip, no door that starts or reopens another story (a
                      // draft plays instead of opening its review).
                      ? const StoriesTab()
                      : const StoriesTab(
                          onMakeStory: _makeStory,
                          onOpenDraft: openStoryDraft,
                          onMakeNewFrom: makeNewStoryFrom,
                          onTranslate: translateStoryFrom),
                  LibraryTab.figures => trip
                      ? FiguresTab(onMakeStory: _addFigures, addToStory: true)
                      : const FiguresTab(onMakeStory: _makeStoryWith),
                  LibraryTab.stageSets => StageSetsTab(
                      onTry: widget.onTryStageSet,
                      onMakeStory: trip ? _addStageSet : _makeStoryOn,
                      addToStory: trip),
                  LibraryTab.images => ImagesTab(
                      onMakeStory: trip ? null : _makeStoryWith,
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
