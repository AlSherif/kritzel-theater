// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/widgets/close_route.dart';
import '../../../../core/widgets/parent_gate.dart';
import '../../../../core/widgets/pick_back.dart';
import '../../../../core/widgets/tile_label.dart';
import '../../../../core/widgets/used_in.dart';
import '../../library/library.dart';
import 'figure_find_labels.dart';
import '../../ai_scan/ai_scan.dart';
import 'figure_sheet.dart';

typedef _Contents = ({
  List<Drawing> drawings,
  List<FigureListing> figures,
  List<TagCount> tags,

  /// The titles of the drawings that have one (plates and pictures are named after them).
  Map<DrawingId, String> titles,
});

/// The library's Figures tab (a body without a Scaffold; the app shell hosts it): every
/// cut-out and background plate (plates first in their drawing), found the way every tab is
/// (plan library-filter-sort, ADR-0032): one bar with the search field, its targets, the
/// filters, the sort and the tab's door, the filters in use as marks, and the groupings "by
/// picture", "by tag" and "by story" in the filter sheet. Tapping a figure opens its sheet
/// (name, tags, where it is used; no parent gate); deleting is behind the parent gate, which
/// names who uses the figure, and the automatic plate goes only with its drawing (its tile says
/// so behind an info button). A plate without a name of its own is named after its picture
/// ("Background of Dec 18", "Background 2 of Forest"; exploration U30).
///
/// Pick mode (a long press, "Pick" or the door "Make a story", [onMakeStory]): taps pick, the
/// picked figures get a tick, and the one pick bar offers "Make a story (n)", adding tags and
/// deleting them all behind one gate; background plates are not picked (they are a stage set's
/// base). With [addToStory] (the library opened from the story maker, plan story-types-b-c)
/// the door and the bar read "Add to my story" and add the picked figures to that story.
class FiguresTab extends ConsumerWidget {
  const FiguresTab({super.key, this.onMakeStory, this.addToStory = false});

  /// Null: no "Make a story".
  final MakeStory? onMakeStory;

  /// Whether [onMakeStory] adds to the story being made ("Add to my story").
  final bool addToStory;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Watched here, in build, and handed to the body.
    final query = ref.watch(figuresFindProvider);
    final picked = ref.watch(_pickProvider);
    final usage = ref.watch(resourceUsageProvider);
    return LibraryLoader<_Contents>(
      alsoOn: usage.changes,
      load: (library) async {
        final figures = platesFirst(await library.figures(withPlates: true));
        final drawings = await library.drawings();
        final metadata = {
          for (final entry in await library.figureEntries())
            entry.figure.id: entry.metadata,
        };
        final uses = await _uses(usage);
        return (
          drawings: drawings,
          figures: [
            for (final f in figures)
              FigureListing(f,
                  description: metadata[f.id]?.description,
                  measured: metadata[f.id]?.measured,
                  uses: uses[f.id.value] ?? const []),
          ],
          tags: await library.allTags(),
          titles: await _titles(library, {for (final d in drawings) d.id}),
        );
      },
      builder: (context, contents) =>
          _body(context, ref, query, contents, picked),
    );
  }

  /// Who uses which figure; none if the answer fails (the tab still shows).
  static Future<Map<String, List<ResourceUse>>> _uses(
      ResourceUsage usage) async {
    try {
      return {
        for (final MapEntry(:key, :value)
            in (await usage.allUses(ResourceKind.figure)).entries)
          key.id: value,
      };
    } catch (_) {
      return const {};
    }
  }

  /// The titles of [drawings] that have one; a failed read shows the date.
  static Future<Map<DrawingId, String>> _titles(
      DrawingLibrary library, Set<DrawingId> drawings) async {
    final titles = <DrawingId, String>{};
    for (final drawing in drawings) {
      try {
        final title = (await library.drawingMetadata(drawing))
            ?.description
            ?.title
            ?.trim();
        if (title != null && title.isNotEmpty) titles[drawing] = title;
      } on Object {
        // Named by its date.
      }
    }
    return titles;
  }

  Widget _body(BuildContext context, WidgetRef ref, ResourceQuery query,
      _Contents contents, List<FigureId>? picked) {
    final l10n = AppLocalizations.of(context);
    if (contents.figures.isEmpty) {
      return libraryEmpty(
          context, l10n.libraryNoFigures, const ValueKey('libraryNoFigures'));
    }
    void setQuery(ResourceQuery q) =>
        ref.read(figuresFindProvider.notifier).set(q);
    final scanned = scannedDrawings(contents.drawings);
    final byDrawing = {for (final d in contents.drawings) d.id.value: d};
    final stories = <String, ResourceUse>{
      for (final f in contents.figures)
        for (final s in f.stories) s.user.id: s,
    };
    final fields = figureFields(
        pictures: [for (final d in scanned) d.id],
        storyTitles: {for (final s in stories.values) s.user.id: s.title});
    final pictureLabels = pictureLabelsOf(context, scanned, contents.titles);
    final labels = figureFindLabels(l10n,
        pictures: pictureLabels,
        tags: contents.tags,
        stories: {
          for (final s in stories.values) s.user.id: useName(l10n, s),
        });
    final plateNames = plateNamesOf(
        context,
        [for (final f in contents.figures) f.figure],
        contents.drawings,
        contents.titles);
    // Only figures still listed count (one may be deleted while picking).
    final listed = {for (final f in contents.figures) f.figure.id};
    final picking = picked?.where(listed.contains).toList();
    final groups = applyQuery(contents.figures, fields, query);
    final shown = [for (final g in groups) ...g.items];
    // Made in this app run and not opened yet: the "New" mark (Decision 8).
    Widget tile(FigureListing facts) => NewMark(
        item: ResourceRef(ResourceKind.figure, facts.figure.id.value),
        createdAt: facts.figure.createdAt,
        child: _figureTile(context, ref, facts, contents,
            plateNames[facts.figure.id], picking));
    List<Widget> tiles(List<FigureListing> figures) => [
          for (final figure in figures) tile(figure),
        ];
    final grouping = fields.groupingOf(query)?.id;
    final sections = [
      if (shown.isEmpty)
        SliverToBoxAdapter(
            child: nothingFoundOf(
                context, contents.figures, fields, query, labels,
                onQuery: setQuery))
      else if (grouping == null)
        SliverPadding(
          padding: const EdgeInsets.all(12),
          sliver: SliverGrid.builder(
            gridDelegate: libraryGridOf(context),
            itemCount: shown.length,
            itemBuilder: (context, index) => tile(shown[index]),
          ),
        )
      else
        for (final (:key, :items) in groups)
          ...switch (grouping) {
            FigureFind.byPicture => librarySection(
                'figureSection-${key ?? 'other'}',
                switch (byDrawing[key]) {
                  final drawing? => libraryDrawingHeader(context, drawing),
                  null => libraryLabelHeader(
                      context, Icons.help_outline, l10n.libraryOtherDrawing),
                },
                tiles(items),
                libraryGridOf(context)),
            FigureFind.byTag => librarySection(
                key == null
                    ? 'figureSection-noTag'
                    : 'figureSection-tag-${labels.choice(FigureFind.tags, key)}',
                libraryLabelHeader(
                    context,
                    key == null ? Icons.label_off : Icons.sell,
                    key == null
                        ? l10n.libraryNoTag
                        : labels.choice(FigureFind.tags, key)),
                tiles(items),
                libraryGridOf(context)),
            _ => librarySection(
                key == null
                    ? 'figureSection-noStory'
                    : 'figureSection-story-$key',
                libraryLabelHeader(
                    context,
                    key == null ? Icons.do_not_disturb_on : Icons.auto_stories,
                    key == null
                        ? l10n.libraryNotInStory
                        : stories[key] == null
                            ? l10n.storyUnnamed
                            : useName(l10n, stories[key]!)),
                tiles(items),
                libraryGridOf(context)),
          },
    ];
    final pick = ref.read(_pickProvider.notifier);
    final scroll = CustomScrollView(
      key: const ValueKey('libraryFigures'),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          sliver: SliverToBoxAdapter(
            child: LibraryFindBar<FigureListing>(
              items: contents.figures,
              fields: fields,
              query: query,
              onQuery: setQuery,
              labels: labels,
              door: onMakeStory == null || picking != null
                  ? null
                  : ActionSpec(
                      key: const ValueKey('figuresPickForStory'),
                      label: addToStory
                          ? l10n.tripAddToStory
                          : l10n.figuresPickForStory,
                      icon: KIcons.storyCreate,
                      onPressed: pick.start),
              extras: [
                if (picking == null)
                  pickButton(context,
                      keyName: 'figuresPick', onPressed: pick.start),
              ],
            ),
          ),
        ),
        if (picking != null)
          PinnedHeaderSliver(
              child: _pickBar(context, ref, picking, contents, shown)),
        ...sections,
      ],
    );
    // Back leaves the picking, not the library.
    return PickBack(
        picking: picking != null, onLeave: pick.stop, child: scroll);
  }

  /// The pick bar: how many, all, none, the story door, tags, delete and "Done".
  Widget _pickBar(BuildContext context, WidgetRef ref, List<FigureId> picked,
      _Contents contents, List<FigureListing> shown) {
    final l10n = AppLocalizations.of(context);
    final pick = ref.read(_pickProvider.notifier);
    final none = picked.isEmpty;
    return Material(
      key: const ValueKey('figuresPickBar'),
      color: Theme.of(context).colorScheme.surface,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: PickBar(
          count: picked.length,
          onAll: () => pick.set([
            for (final f in shown)
              if (!f.figure.isPlate) f.figure.id,
          ]),
          onNone: none ? null : () => pick.set(const []),
          onDone: pick.stop,
          actions: [
            if (onMakeStory != null)
              ActionSpec(
                  key: const ValueKey('figuresMakeStory'),
                  label: addToStory
                      ? l10n.tripAddFigures(picked.length)
                      : l10n.figuresMakeStory(picked.length),
                  icon: KIcons.storyCreate,
                  onPressed: none
                      ? null
                      : () {
                          pick.stop();
                          onMakeStory?.call(context, figures: picked);
                        }),
            ActionSpec(
                key: const ValueKey('figuresPickTag'),
                label: l10n.findPickTag,
                icon: KIcons.tag,
                onPressed: none
                    ? null
                    : () => _tagPicked(context, ref, picked, contents)),
            ActionSpec(
                key: const ValueKey('figuresPickDelete'),
                label: l10n.pickDelete(picked.length),
                icon: KIcons.delete,
                onPressed: none
                    ? null
                    : () => _deletePicked(context, ref, picked, contents)),
          ],
        ),
      ),
    );
  }

  /// Adds tags to every picked figure (no parent gate: organising).
  Future<void> _tagPicked(BuildContext context, WidgetRef ref,
      List<FigureId> picked, _Contents contents) async {
    final library = ref.read(drawingLibraryProvider);
    final pick = ref.read(_pickProvider.notifier);
    final tags = await askTagsToAdd(context,
        count: picked.length, suggestions: contents.tags);
    if (tags == null || tags.isEmpty) return;
    final byId = {for (final f in contents.figures) f.figure.id: f.figure};
    var noRoom = 0;
    for (final id in picked) {
      final next = addTags(byId[id]?.tags ?? const [], tags);
      if (!next.allFit) noRoom++;
      try {
        await library.setFigureTags(id, next.tags);
      } on ArgumentError {
        // Deleted meanwhile: nothing to tag.
      }
    }
    if (context.mounted) showTagsNoRoom(context, noRoom);
    pick.stop();
  }

  /// Deletes every picked figure: one question to the parent, which names the users of all of
  /// them once; not at all while their users are unknown (review D6).
  Future<void> _deletePicked(BuildContext context, WidgetRef ref,
      List<FigureId> picked, _Contents contents) async {
    final l10n = AppLocalizations.of(context);
    // Read before waiting: the tab may be gone once the gate is passed.
    final deleter = ref.read(figureDeleterProvider);
    final pick = ref.read(_pickProvider.notifier);
    final figures = [
      for (final f in contents.figures)
        if (picked.contains(f.figure.id)) f.figure,
    ];
    final List<ResourceUse> uses;
    try {
      uses = await usesOfAll(
          ref.read(resourceUsageProvider),
          [
            for (final f in figures)
              ResourceRef(f.isPlate ? ResourceKind.plate : ResourceKind.figure,
                  f.id.value),
          ],
          failOnUnknown: true);
    } on UsageUnknown {
      if (context.mounted) {
        showNote(context, AppLocalizations.of(context).usageUnknown,
            key: const ValueKey('usageUnknown'));
      }
      return;
    }
    if (!context.mounted) return;
    if (await confirmByParent(context,
        action: l10n.deleteFiguresQuestion(figures.length),
        detail: usedInText(l10n, [for (final u in uses) useName(l10n, u)]))) {
      for (final figure in figures) {
        await deleter.delete(figure);
      }
      pick.stop();
    }
  }

  Widget _figureTile(BuildContext context, WidgetRef ref, FigureListing facts,
      _Contents contents, String? plateName, List<FigureId>? picking) {
    final figure = facts.figure;
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final picked = picking?.contains(figure.id) ?? false;
    return Card(
      key: ValueKey('figure-${figure.id.value}'),
      clipBehavior: Clip.antiAlias,
      shape: picked
          ? RoundedRectangleBorder(
              side: BorderSide(color: colors.primary, width: 4),
              borderRadius: BorderRadius.circular(12))
          : null,
      child: InkWell(
        onTap: picking == null
            ? () => _figureSheet(context, ref, facts, contents)
            : figure.isPlate
                ? null
                : () => ref.read(_pickProvider.notifier).toggle(figure.id),
        // A long press starts picking, with this figure.
        onLongPress: picking != null || figure.isPlate
            ? null
            : () => ref.read(_pickProvider.notifier).set([figure.id]),
        child: Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: FigureSprite(figure: figure.id),
                    ),
                  ),
                  // The kind only; the name is below (exploration U30).
                  if (figure.isPlate)
                    Positioned(
                      left: 8,
                      top: 8,
                      child: Tooltip(
                        key: ValueKey('plateBadge-${figure.id.value}'),
                        message: l10n.figureBackgroundBadge,
                        child: Material(
                          shape: const CircleBorder(),
                          color: Theme.of(context)
                              .colorScheme
                              .surfaceContainerHighest,
                          child: const Padding(
                            padding: EdgeInsets.all(6),
                            child: Icon(Icons.wallpaper, size: 18),
                          ),
                        ),
                      ),
                    ),
                  if (picked)
                    Positioned(
                      right: 6,
                      top: 6,
                      child: Icon(Icons.check_circle,
                          key: ValueKey('figurePicked-${figure.id.value}'),
                          color: colors.primary,
                          size: 32),
                    ),
                ],
              ),
            ),
            Row(
              children: [
                const SizedBox(width: 8),
                Icon(
                    figure.isPlate
                        ? Icons.wallpaper
                        : roleIcon(figure.defaultRole),
                    size: 24),
                const SizedBox(width: 6),
                Expanded(
                  // A single word (a role) shrinks rather than "Mova…" (U16); a plate's name
                  // may take two lines.
                  child: TileLabel(
                      figure.name ??
                          plateName ??
                          (figure.isPlate
                              ? l10n.figureBackgroundBadge
                              : roleLabel(l10n, figure.defaultRole)),
                      maxLines: figure.isPlate ? 2 : 1,
                      textAlign: TextAlign.start),
                ),
                if (figure.isAutomaticPlate)
                  // The automatic plate goes only with its drawing: say so instead.
                  IconButton(
                    key: ValueKey('plateInfo-${figure.id.value}'),
                    constraints:
                        const BoxConstraints(minWidth: 48, minHeight: 48),
                    tooltip: l10n.plateGoesWithPicture,
                    icon: const Icon(Icons.info_outline),
                    onPressed: () => ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(SnackBar(
                          content: Text(l10n.plateGoesWithPictureDetail))),
                  )
                else
                  IconButton(
                    key: ValueKey('deleteFigure-${figure.id.value}'),
                    constraints:
                        const BoxConstraints(minWidth: 48, minHeight: 48),
                    tooltip: l10n.delete,
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _delete(context, ref, figure),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, Figure figure) =>
      deleteFigureByParent(context, ref.read, figure);

  /// The figure's sheet ([openFigureSheet]).
  Future<void> _figureSheet(BuildContext context, WidgetRef ref,
          FigureListing facts, _Contents contents) =>
      openFigureSheet(context, ref.read, facts.figure,
          suggestions: contents.tags, usedIn: facts.uses);
}

/// Deletes [figure] behind the parent gate, after naming who uses it (not at all while that
/// is unknown, review D6); true when it was deleted. Its users keep working without it (a
/// placeholder figure, a paper base), and the plates that hid it are painted again
/// ([FigureDeleter]).
Future<bool> deleteFigureByParent(BuildContext context,
    T Function<T>(ProviderListenable<T>) read, Figure figure) async {
  final l10n = AppLocalizations.of(context);
  // Read before waiting: the screen may be gone once the gate is passed.
  final deleter = read(figureDeleterProvider);
  final List<ResourceUse> uses;
  try {
    uses = await usesOfAll(
        read(resourceUsageProvider),
        [
          ResourceRef(figure.isPlate ? ResourceKind.plate : ResourceKind.figure,
              figure.id.value)
        ],
        failOnUnknown: true);
  } on UsageUnknown {
    if (context.mounted) {
      showNote(context, AppLocalizations.of(context).usageUnknown,
          key: const ValueKey('usageUnknown'));
    }
    return false;
  }
  if (!context.mounted) return false;
  if (!await confirmByParent(context,
      action: l10n.deleteFigureQuestion,
      detail: usedInText(l10n, [for (final u in uses) useName(l10n, u)]))) {
    return false;
  }
  await deleter.delete(figure);
  return true;
}

/// Opens the page of the figure [id] (ADR-0033: the one opener of a figure's page, also behind
/// "Rename the figure" from the language check's fixes): its fields, its picture, where it is
/// used and its tags; nothing when it is gone.
Future<void> openFigure(BuildContext context, FigureId id) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final library = container.read(drawingLibraryProvider);
  final figure = await library.figure(id);
  if (figure == null || !context.mounted) return;
  final tags = await library.allTags();
  final uses = await FiguresTab._uses(container.read(resourceUsageProvider));
  if (!context.mounted) return;
  await openFigureSheet(context, container.read, figure,
      suggestions: tags, usedIn: uses[id.value] ?? const []);
}

/// The figure's page ([FigureSheet]): its fields and tags (no parent gate: organising), with
/// the library's tags as [suggestions] and who uses it ([usedIn]); "Not a figure" (a question,
/// no gate) and "Delete" (the gate) close it once the figure is gone.
Future<void> openFigureSheet(BuildContext context,
    T Function<T>(ProviderListenable<T>) read, Figure figure,
    {required List<TagCount> suggestions,
    List<ResourceUse> usedIn = const []}) async {
  markOpened(context, ResourceRef(ResourceKind.figure, figure.id.value));
  final DrawingLibrary library = read(drawingLibraryProvider);
  // Read once, not at every rebuild of the page (the keyboard resizes it); the page handles a
  // failed read.
  final metadata = library.figureMetadata(figure.id);
  // The scan record, for the undo back to the values before the AI.
  final analysis = library.analysis(figure.drawing);
  // The parts record, for the parts' undo (plan figure-parts).
  final parts = library.partsRecord(figure.id);
  // The assessment record, for the undo after "Ask the AI again" (plan ask-the-ai-again).
  final assessment = library.assessmentRecord(figure.id);
  final analyzer = read(drawingAnalyzerProvider);
  // The page listens from its first build on; an error before that is not unhandled.
  metadata.ignore();
  analysis.ignore();
  parts.ignore();
  assessment.ignore();
  await Navigator.of(context).push(MaterialPageRoute<void>(
    settings:
        ItemLinks.routeOf(ResourceRef(ResourceKind.figure, figure.id.value)),
    builder: (context) => Scaffold(
      appBar: AppBar(
        leading: IconButton(
          key: const ValueKey('figureSheetClose'),
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          icon: const BackButtonIcon(),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(figure.isPlate
            ? AppLocalizations.of(context).figureBackgroundBadge
            : AppLocalizations.of(context).figurePageTitle),
      ),
      body: SafeArea(
        child: _ClosesWhenGone(
          library: library,
          figure: figure.id,
          child: Consumer(
            builder: (context, ref, _) => FigureSheet(
              figure: figure,
              suggestions: suggestions,
              onRename: (name) async {
                try {
                  await library.updateFigure(figure.id, name: name);
                } on ArgumentError {
                  // Deleted meanwhile: nothing to rename.
                }
              },
              onTags: (tags) async =>
                  (await library.setFigureTags(figure.id, tags)).tags,
              onDefaultRole: (role, makesSounds) async {
                try {
                  await library.updateFigure(figure.id,
                      defaultRole: role, makesSounds: makesSounds);
                } on ArgumentError {
                  // Deleted meanwhile: nothing to change.
                }
              },
              onOrientation: (orientation) async {
                try {
                  await library.updateFigure(figure.id,
                      orientation: orientation);
                } on ArgumentError {
                  // Deleted meanwhile: nothing to change.
                }
              },
              onDescription: (description) =>
                  library.setFigureDescription(figure.id, description),
              metadata: metadata,
              analysis: analysis,
              parts: parts,
              usedIn: usedIn,
              assessment: assessment,
              // The figure as stored now: renamed on this page since it opened (also by
              // "Rename the figure" after the language check), the run sends the new name.
              onFindParts: () async {
                final now = await _storedOr(library, figure);
                if (!context.mounted) return null;
                return (await findPartsWithAi(context,
                    figures: [now],
                    analyzer: analyzer,
                    library: library))[figure.id];
              },
              onAskAgain: () async {
                final now = await _storedOr(library, figure);
                if (!context.mounted) return null;
                return (await askAgainWithAi(context,
                    figures: [now],
                    analyzer: analyzer,
                    library: library))[figure.id];
              },
              onNotAFigure: figure.isPlate
                  ? null
                  : () async {
                      final navigator = Navigator.of(context);
                      if (await putFigureBack(context, ref, figure.id) &&
                          navigator.mounted) {
                        navigator.pop();
                      }
                    },
              // The automatic plate goes only with its picture.
              onDelete: figure.isAutomaticPlate
                  ? null
                  : () async {
                      final navigator = Navigator.of(context);
                      if (await deleteFigureByParent(
                              context, ref.read, figure) &&
                          navigator.mounted) {
                        navigator.pop();
                      }
                    },
            ),
          ),
        ),
      ),
    ),
  ));
}

/// [figure] as the library holds it now, or as given when it can't be read.
Future<Figure> _storedOr(DrawingLibrary library, Figure figure) async {
  try {
    return await library.figure(figure.id) ?? figure;
  } on Object {
    return figure;
  }
}

/// Closes the figure's page once its figure is gone (put back or deleted from another page,
/// e.g. its picture's, while this one lay below).
class _ClosesWhenGone extends StatefulWidget {
  const _ClosesWhenGone(
      {required this.library, required this.figure, required this.child});

  final DrawingLibrary library;
  final FigureId figure;
  final Widget child;

  @override
  State<_ClosesWhenGone> createState() => _ClosesWhenGoneState();
}

class _ClosesWhenGoneState extends State<_ClosesWhenGone> {
  late final StreamSubscription<void> _changes =
      widget.library.changes.listen((_) => _check());
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    _changes; // Listen from the start.
  }

  Future<void> _check() async {
    final Figure? now;
    try {
      now = await widget.library.figure(widget.figure);
    } on Object {
      return;
    }
    if (now != null || !mounted || _closed) return;
    final route = ModalRoute.of(context);
    // On top, the action that removed the figure closes the page itself.
    if (route == null || route.isCurrent) return;
    _closed = true;
    closeOwnRoute(context);
  }

  @override
  void dispose() {
    _changes.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The figures picked for a story on the Figures tab; null while not picking. Gone with the
/// library screen.
final _pickProvider =
    NotifierProvider.autoDispose<_PickNotifier, List<FigureId>?>(
        _PickNotifier.new);

class _PickNotifier extends Notifier<List<FigureId>?> {
  @override
  List<FigureId>? build() => null;

  void start() => state = const [];

  void set(List<FigureId> picked) => state = picked;

  void stop() => state = null;

  void toggle(FigureId figure) {
    final picked = state;
    if (picked == null) return;
    state = picked.contains(figure)
        ? [
            for (final f in picked)
              if (f != figure) f
          ]
        : [...picked, figure];
  }
}

/// The names of the plates among [figures] that have none of their own, by figure id: each
/// named after its picture ([titles], else its date) and numbered among its picture's plates,
/// the automatic plate first (exploration U30): "Background of Dec 18", "Background 2 of
/// Dec 18".
Map<FigureId, String> plateNamesOf(BuildContext context, List<Figure> figures,
    List<Drawing> drawings, Map<DrawingId, String> titles) {
  final l10n = AppLocalizations.of(context);
  final dates = drawingDateLabels(context, drawings);
  final byDrawing = <DrawingId, List<Figure>>{};
  for (final figure in figures) {
    if (figure.isPlate) (byDrawing[figure.drawing] ??= []).add(figure);
  }
  final names = <FigureId, String>{};
  for (final MapEntry(key: drawing, value: plates) in byDrawing.entries) {
    final ordered = [
      ...plates.where((p) => p.isAutomaticPlate),
      ...plates.where((p) => !p.isAutomaticPlate),
    ];
    for (final (i, plate) in ordered.indexed) {
      if (plate.name != null) continue;
      final number = i + 1;
      names[plate.id] = switch ((titles[drawing], dates[drawing])) {
        (final title?, _) => l10n.plateNameTitled(number, title),
        (null, final date?) => l10n.plateNameDated(number, date),
        // A plate whose picture isn't listed (it can't be told apart anyway).
        (null, null) => l10n.figureBackgroundBadge,
      };
    }
  }
  return names;
}
