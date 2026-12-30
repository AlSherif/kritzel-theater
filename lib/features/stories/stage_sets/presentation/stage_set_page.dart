// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/widgets/parent_gate.dart';
import '../../../../core/widgets/used_in.dart';
import '../../../../core/widgets/close_route.dart';
import '../../../../core/widgets/made_together_link.dart';
import '../domain/stage_set.dart';
import '../domain/stage_set_library.dart';
import 'item_links.dart';
import 'show_stage.dart';
import 'stage_set_ai.dart';
import 'stage_set_canvas.dart';
import 'stage_set_editor_screen.dart';
import 'stage_set_users.dart';
import 'stage_sets_providers.dart';

/// Plays a show with a stage set (wired by the app: the try-on-stage screen).
typedef TryStageSet = void Function(BuildContext context, StageSetId stageSet);

/// "Make a story" on a stage set (wired by the app: the writer's maker, pre-filled; plan
/// prompt-screen, Decision 1).
typedef MakeStoryOnStageSet = void Function(
    BuildContext context, StageSetId stageSet);

/// What a stage set's page can start outside the stage sets (wired by the app, as the Stage
/// sets tab's doors are): each null door leaves its action out.
final class StageSetDoors {
  const StageSetDoors({this.onTry, this.onMakeStory, this.addToStory = false});

  /// "Try with other figures".
  final TryStageSet? onTry;

  /// "Make a story" on this stage set.
  final MakeStoryOnStageSet? onMakeStory;

  /// Whether [onMakeStory] adds to the story being made ("Add to my story").
  final bool addToStory;
}

/// Opens the page of the stage set [id] (ADR-0033: the one opener of a stage set's page).
Future<void> openStageSet(BuildContext context, StageSetId id,
    {StageSetDoors doors = const StageSetDoors()}) {
  final item = ResourceRef(ResourceKind.stageSet, id.value);
  markOpened(context, item);
  return Navigator.of(context).push(MaterialPageRoute<void>(
      settings: ItemLinks.routeOf(item),
      builder: (_) => StageSetPage(stageSet: id, doors: doors)));
}

typedef _StageSet = ({
  StageSet set,
  Map<FigureId, Figure> figures,
  List<Drawing> pictures,
  Map<DrawingId, String> titles,
  List<Figure> placed,
  List<ResourceUse> stories,
  List<TagCount> tags,
});

/// A stage set's page (plan item-pages-and-links; it replaces the Stage sets tab's action
/// sheet), built on [ItemPage]. What it is: its first screen as it looks, its name and its
/// screens. What it belongs to: "Made from" the pictures of its screens and figures, the
/// figures placed on it, the stories that play on it (read through `ResourceUsage`), each
/// opened through `stories`' door (ADR-0033); below the links its tags. What you can do: "Make
/// a story" first (on a trip "Add to my story"), then one "Play" with "Try with other figures"
/// beside it (round 5, R5-13) and "Edit"; under "more" the AI's description, duplicate, rename
/// and, last, delete behind the parent gate.
class StageSetPage extends ConsumerStatefulWidget {
  const StageSetPage(
      {super.key, required this.stageSet, this.doors = const StageSetDoors()});

  final StageSetId stageSet;
  final StageSetDoors doors;

  @override
  ConsumerState<StageSetPage> createState() => _StageSetPageState();
}

class _StageSetPageState extends ConsumerState<StageSetPage> {
  late final StageSetLibrary _stageSets = ref.read(stageSetLibraryProvider);
  late final FigureCatalog _library = ref.read(figureCatalogProvider);
  late final ResourceUsage _usage = ref.read(stageSetUsageProvider);
  final _subscriptions = <StreamSubscription<void>>[];
  final _tagsKey = GlobalKey<TagEditorState>();
  _StageSet? _loaded;
  var _generation = 0;
  var _gone = false;

  @override
  void initState() {
    super.initState();
    _subscriptions
      ..add(_stageSets.changes.listen((_) => _reload()))
      ..add(_library.changes.listen((_) => _reload()))
      ..add(_usage.changes.listen((_) => _reload()));
    _reload();
  }

  @override
  void dispose() {
    for (final s in _subscriptions) {
      s.cancel();
    }
    super.dispose();
  }

  Future<void> _reload() async {
    final generation = ++_generation;
    final _StageSet? loaded;
    try {
      loaded = await _read();
    } on Object {
      return; // Kept as it was; the next change reads again.
    }
    if (!mounted || generation != _generation) return;
    if (loaded == null) {
      // Deleted (here or elsewhere): the page has nothing to show.
      if (!_gone) {
        _gone = true;
        closeOwnRoute(context);
      }
      return;
    }
    setState(() => _loaded = loaded);
  }

  Future<_StageSet?> _read() async {
    final set = await _stageSets.stageSet(widget.stageSet);
    if (set == null) return null;
    final figures = {
      for (final f in await _library.figures(withPlates: true)) f.id: f
    };
    // The figures placed on it, each once, in the screens' order.
    final placed = <FigureId, Figure>{};
    // The pictures it was made from: each screen's plate first, then its figures'.
    final from = <DrawingId>{};
    for (final screen in set.screens) {
      if (screen.base case PlateScreenBase(:final plate)) {
        if (figures[FigureId(plate.id)] case final found?) {
          from.add(found.drawing);
        }
      }
    }
    for (final screen in set.screens) {
      for (final item in screen.figures) {
        final found = figures[FigureId(item.figure.id)];
        if (found == null) continue;
        placed[found.id] = found;
        from.add(found.drawing);
      }
    }
    final pictures = <Drawing>[];
    final titles = <DrawingId, String>{};
    for (final id in from) {
      final drawing = await _library.drawing(id);
      // A figure's own carrier (an effect piece, a sample) is no picture of the family's.
      if (drawing == null || scannedDrawings([drawing]).isEmpty) continue;
      pictures.add(drawing);
      try {
        final title =
            (await _library.drawingMetadata(id))?.description?.title?.trim();
        if (title != null && title.isNotEmpty) titles[id] = title;
      } on Object {
        // Named by its day.
      }
    }
    return (
      set: set,
      figures: figures,
      pictures: pictures,
      titles: titles,
      placed: placed.values.toList(),
      // Unknown users read as none here; a delete asks again and stops then.
      stories: await storiesUsing(
          _usage, [ResourceRef(ResourceKind.stageSet, set.id.value)]),
      tags: await _stageSets.allTags(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final loaded = _loaded;
    return Scaffold(
      appBar: AppBar(
          title: Text(loaded?.set.title ?? l10n.stageSetPageTitle),
          leading: IconButton(
            key: const ValueKey('stageSetSheetClose'),
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: const BackButtonIcon(),
            onPressed: () => Navigator.of(context).maybePop(),
          )),
      body: SafeArea(
        child: loaded == null
            ? const Center(child: CircularProgressIndicator())
            : _page(context, loaded),
      ),
    );
  }

  Widget _page(BuildContext context, _StageSet s) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final doors = widget.doors;
    final links = ref.watch(storiesItemLinksProvider);
    final set = s.set;
    final labels = pictureLabelsOf(context, s.pictures, s.titles);
    Widget link(ResourceRef item, String title, String prefix) => LinkTile(
          key: ValueKey('$prefix-${item.id}'),
          title: title,
          picture: links.preview?.call(item),
          placeholder: const DrawnIcon(KIcons.pictures, size: 36),
          onOpen: switch (links.open) {
            final open? => () => open(context, item),
            null => null,
          },
        );
    final play = ActionSpec(
        key: const ValueKey('stageSetPlayThrough'),
        label: l10n.stageSetPlay,
        icon: KIcons.play,
        rank: ActionRank.secondary,
        onPressed: () => _play(s));
    final makeStory = doors.onMakeStory;
    return ItemPage(
      key: const ValueKey('stageSetPage'),
      picture: AspectRatio(
        aspectRatio: StageFrame.aspectRatio,
        child: ScreenCountBadge(
          screens: set.screens.length,
          child: StageSetCanvas(screen: set.screens.first, figures: s.figures),
        ),
      ),
      about: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(set.title ?? l10n.stageSetUnnamed,
              key: const ValueKey('stageSetName'),
              style: theme.textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text(
              [
                l10n.stageSetSceneCount(set.screens.length),
                l10n.pictureFigureCount(s.placed.length),
              ].join(' · '),
              style: theme.textTheme.bodyMedium),
        ],
      ),
      belongsTo: [
        if (s.pictures.isNotEmpty)
          RelationRow(
            key: const ValueKey('stageSetMadeFrom'),
            label: l10n.itemMadeFrom,
            items: [
              for (final picture in s.pictures)
                link(
                    ResourceRef(ResourceKind.drawing, picture.id.value),
                    labels[picture.id.value] ?? l10n.libraryOtherDrawing,
                    'stageSetPicture'),
            ],
          ),
        if (s.placed.isNotEmpty)
          RelationRow(
            key: const ValueKey('stageSetFigures'),
            label: l10n.tabFigures,
            items: [
              for (final figure in s.placed)
                link(
                    ResourceRef(ResourceKind.figure, figure.id.value),
                    figure.name ?? roleLabel(l10n, figure.defaultRole),
                    'stageSetFigure'),
            ],
          ),
        if (s.stories.isNotEmpty)
          RelationRow(
            key: const ValueKey('stageSetStories'),
            label: l10n.tabStories,
            items: [
              for (final use in s.stories)
                link(use.user, use.title ?? l10n.storyUnnamed, 'stageSetStory'),
            ],
          )
        else
          Text(l10n.stageSetNoStory,
              key: const ValueKey('stageSetNoStory'),
              style: theme.textTheme.bodyLarge),
        // The chain it belongs to (plan made-together): that of the first story listed above,
        // which shows this stage set; without a story its first picture's. A stage set built on paper alone
        // that no story plays on has none.
        if (ref.watch(storiesMadeTogetherProvider) case final together?)
          if (s.stories.firstOrNull?.user ??
                  switch (s.pictures.firstOrNull) {
                    final picture? =>
                      ResourceRef(ResourceKind.drawing, picture.id.value),
                    null => null,
                  }
              case final subject?)
            MadeTogetherLink(onOpen: () => together(context, subject)),
        // Below the links (round 5): the tags sort the library, they don't lead anywhere.
        KeyedSubtree(
          key: const ValueKey('stageSetTags'),
          child: TagEditor(
            key: _tagsKey,
            tags: set.tags,
            suggestions: s.tags,
            onChanged: (tags) async =>
                (await _stageSets.setTags(set.id, tags)).tags,
          ),
        ),
      ],
      primary: makeStory == null
          ? play
          : ActionSpec(
              key: const ValueKey('stageSetMakeStory'),
              label: doors.addToStory ? l10n.tripAddToStory : l10n.makeStory,
              icon: doors.addToStory ? KIcons.addCircle : KIcons.storyCreate,
              onPressed: () {
                makeStory(context, set.id);
                // On a trip the stage set is added: back to the library, whose bar leads
                // back to the story.
                if (doors.addToStory) Navigator.of(context).maybePop();
              }),
      actions: [
        if (makeStory != null) play,
        // The whole story at once on this stage set (plan one-tap-from-anywhere).
        if (ref.watch(stageSetOneTapProvider) case final oneTap?)
          ActionSpec(
              key: const ValueKey('stageSetStoryInOneTap'),
              label: l10n.storyInOneTap,
              icon: KIcons.storyFromPicture,
              rank: ActionRank.secondary,
              onPressed: () => oneTap(context, set.id)),
        if (doors.onTry case final tryIt?)
          ActionSpec(
              key: const ValueKey('stageSetTry'),
              label: l10n.stageSetTryOthers,
              icon: KIcons.stage,
              rank: ActionRank.secondary,
              onPressed: () => tryIt(context, set.id)),
        ActionSpec(
            key: const ValueKey('stageSetEdit'),
            label: l10n.layoutEdit,
            icon: KIcons.edit,
            rank: ActionRank.secondary,
            onPressed: () => _edit(set)),
      ],
      more: [
        ActionSpec(
            key: const ValueKey('stageSetDescribe'),
            label: l10n.stageSetDescribe,
            icon: KIcons.describe,
            onPressed: () => _describe(set)),
        ActionSpec(
            key: const ValueKey('stageSetDuplicate'),
            label: l10n.layoutDuplicate,
            icon: KIcons.duplicate,
            onPressed: () => _edit(set, copy: true)),
        ActionSpec(
            key: const ValueKey('stageSetRename'),
            label: l10n.layoutRename,
            icon: KIcons.rename,
            onPressed: () => _rename(set)),
        ActionSpec(
            key: const ValueKey('stageSetDelete'),
            label: l10n.delete,
            icon: KIcons.delete,
            onPressed: () => _delete(set)),
      ],
    );
  }

  /// Plays the stage set through, with its own figures.
  Future<void> _play(_StageSet s) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(showStageProvider).playStageSet(context, s.set,
          available: (f) => s.figures.containsKey(FigureId(f.id)));
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.actionFailed)));
    }
  }

  /// The stage set as stored now, with a tag that was typed but not added yet: the page stays
  /// open under the editor, so nothing else would store it before the editor saves.
  Future<StageSet> _current(StageSet set) async {
    try {
      await _tagsKey.currentState?.commit();
    } on Object {
      // Not stored: the editor opens with the tags as they are.
    }
    return await _stageSets.stageSet(set.id) ?? set;
  }

  Future<void> _edit(StageSet set, {bool copy = false}) async {
    final current = await _current(set);
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => StageSetEditorScreen(stageSet: current, copy: copy)));
  }

  Future<void> _describe(StageSet set) async {
    final current = await _current(set);
    if (!mounted) return;
    final described = await describeStageSetWithAi(context, ref, current);
    if (described == null || !described.check || !mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => StageSetEditorScreen(
            stageSet: described.set, showDescription: true)));
  }

  Future<void> _rename(StageSet set) async {
    final l10n = AppLocalizations.of(context);
    final title = await askLibraryName(context, set.title ?? '',
        label: l10n.stageSetTitle,
        maxLength:
            typedStageTextLimit(StageSetLimits.maxTypedNameLength, set.title));
    if (title == null) return;
    // Re-read: the stage set may have changed while the dialog was open.
    final current = await _stageSets.stageSet(set.id);
    if (current != null) {
      await _stageSets.save(current.withChanges(title: title));
    }
  }

  /// Deletes it behind the parent gate, naming the stories that play on it (they play paper
  /// where it was, ADR-0022); not at all while they are unknown (review D6).
  Future<void> _delete(StageSet set) async {
    final l10n = AppLocalizations.of(context);
    final List<ResourceUse> uses;
    try {
      uses = await storiesUsing(
          _usage, [ResourceRef(ResourceKind.stageSet, set.id.value)],
          failOnUnknown: true);
    } on UsageUnknown {
      if (mounted) {
        showNote(context, AppLocalizations.of(context).usageUnknown,
            key: const ValueKey('usageUnknown'));
      }
      return;
    }
    if (!mounted) return;
    if (await confirmByParent(context,
        action: l10n.deleteStageSetQuestion,
        detail: usedInDetail(l10n, uses))) {
      // The reload finds it gone and closes the page.
      await _stageSets.delete(set.id);
    }
  }
}

/// A stage set's first screen as a link shows it (ADR-0033: the preview `stories` gives the
/// shell); empty while it loads and when the stage set is gone.
class StageSetPreview extends ConsumerStatefulWidget {
  const StageSetPreview({super.key, required this.stageSet});

  final StageSetId stageSet;

  @override
  ConsumerState<StageSetPreview> createState() => _StageSetPreviewState();
}

class _StageSetPreviewState extends ConsumerState<StageSetPreview> {
  late Future<(StageSet, Map<FigureId, Figure>)?> _set = _read();

  Future<(StageSet, Map<FigureId, Figure>)?> _read() async {
    try {
      final set =
          await ref.read(stageSetLibraryProvider).stageSet(widget.stageSet);
      if (set == null) return null;
      final catalog = ref.read(figureCatalogProvider);
      final first = set.screens.first;
      final figures = <FigureId, Figure>{};
      for (final id in [
        if (first.base case PlateScreenBase(:final plate)) plate.id,
        for (final item in first.figures) item.figure.id,
      ]) {
        if (await catalog.figure(FigureId(id)) case final found?) {
          figures[found.id] = found;
        }
      }
      return (set, figures);
    } on Object {
      return null;
    }
  }

  @override
  void didUpdateWidget(StageSetPreview old) {
    super.didUpdateWidget(old);
    if (old.stageSet != widget.stageSet) _set = _read();
  }

  @override
  Widget build(BuildContext context) =>
      FutureBuilder<(StageSet, Map<FigureId, Figure>)?>(
        future: _set,
        builder: (context, snapshot) => switch (snapshot.data) {
          (final set, final figures) => Center(
              child: AspectRatio(
                aspectRatio: StageFrame.aspectRatio,
                child: IgnorePointer(
                    child: StageSetCanvas(
                        screen: set.screens.first, figures: figures)),
              ),
            ),
          null => const SizedBox.shrink(),
        },
      );
}
