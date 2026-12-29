// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/widgets/usage_unknown.dart';
import '../../../../core/widgets/parent_gate.dart';
import '../../../../core/widgets/pick_back.dart';
import '../../../../core/widgets/used_in.dart';
import '../../library/library.dart';
import '../domain/picture_fields.dart';
import 'figure_find_labels.dart';
import '../../ai_scan/ai_scan.dart';
import 'analyze_drawing.dart';
import 'find_parts_screen.dart';
import '../../review/review.dart';
import '../../scanning/scanning.dart';

typedef _Contents = ({List<Drawing> scanned, List<PictureListing> pictures});

/// The library's Pictures tab (a body without a Scaffold; the app shell hosts it): the scanned
/// drawings (an analysed one carries the AI's mark), found the way every tab is (plan
/// library-filter-sort, ADR-0032): one bar with the search field, its targets, the filters,
/// the sort and the door "Scan a drawing", the filters in use as marks, and the groupings "by
/// day" and "by tag"; while nothing is searched or grouped a big "Scan a drawing" tile comes
/// first. Tapping a drawing opens its actions, grouped under headings (exploration U24): look
/// (what was made of it), cut out (cut more, edit the cut-outs), AI (analyze it, once analysed
/// check the AI's results, find parts, cut what the AI found), stage (try it on stage, make a
/// stage set from it, make a story with it), and last delete it behind the parent gate.
///
/// Pick mode (a long press or "Pick"): taps pick, numbered in tap order, and the one pick bar
/// makes a stage set from up to [maxImagesPerStageSet] of them (the scenes' order; plan
/// add-scene-dialog) or deletes them all behind one gate.
class ImagesTab extends ConsumerStatefulWidget {
  const ImagesTab(
      {super.key,
      this.onTryOnStage,
      this.onMakeStageSet,
      this.onMakeStageSetDrafts,
      this.onShowFigures,
      this.onShowStageSets,
      this.onMakeStory,
      this.maxImagesPerStageSet = 6});

  /// Null: no "try on stage" actions.
  final TryOnStage? onTryOnStage;

  /// Null: no "make a stage set" actions.
  final MakeStageSet? onMakeStageSet;

  /// Makes stage set drafts after the AI scan (the scan's and an analysed image's AI results end
  /// with it, plan stage-set-drafts). Null: they don't.
  final MakeStageSetDrafts? onMakeStageSetDrafts;

  /// "Existing figures": the Figures tab, narrowed to this picture. Null: no such action.
  final ShowFromDrawing? onShowFigures;

  /// "Existing stage sets": the Stage sets tab, narrowed to this picture. Null: no such action.
  final ShowFromDrawing? onShowStageSets;

  /// "Make a story" with this picture (plan prompt-screen). Null: no such action.
  final MakeStory? onMakeStory;

  /// How many images one stage set takes (one scene each; the app passes the stage set limit).
  final int maxImagesPerStageSet;

  @override
  ConsumerState<ImagesTab> createState() => _ImagesTabState();
}

class _ImagesTabState extends ConsumerState<ImagesTab> {
  /// Null: not picking; else the picked images in tap order.
  List<DrawingId>? _selection;

  @override
  Widget build(BuildContext context) {
    final query = ref.watch(picturesFindProvider);
    final usage = ref.watch(resourceUsageProvider);
    return LibraryLoader<_Contents>(
      alsoOn: usage.changes,
      load: (library) => _load(library, usage),
      builder: (context, contents) => _body(context, contents, query),
    );
  }

  /// The scanned pictures with what finding them reads; what can't be read (a description, the
  /// users) is left out, the picture still shows.
  static Future<_Contents> _load(
      DrawingLibrary library, ResourceUsage usage) async {
    final scanned = scannedDrawings(await library.drawings());
    final figures = await library.figures(withPlates: true);
    Future<Map<String, List<ResourceUse>>> uses(ResourceKind kind) async {
      try {
        return {
          for (final MapEntry(:key, :value)
              in (await usage.allUses(kind)).entries)
            key.id: value,
        };
      } catch (_) {
        return const {};
      }
    }

    // a stage set or story names a figure or plate by its id, a story a picture too
    final ofFigures = await uses(ResourceKind.figure);
    final ofDrawings = await uses(ResourceKind.drawing);
    final pictures = <PictureListing>[];
    for (final drawing in scanned) {
      DrawingDescription? description;
      try {
        description = (await library.drawingMetadata(drawing.id))?.description;
      } on Object {
        // Found by its date only.
      }
      final own = [
        for (final f in figures)
          if (f.drawing == drawing.id) f,
      ];
      final users = [
        ...?ofDrawings[drawing.id.value],
        for (final f in own) ...?ofFigures[f.id.value],
      ];
      pictures.add(PictureListing(drawing,
          description: description,
          figures: [
            for (final f in own)
              if (!f.isPlate) f,
          ],
          inStageSet: users.any((u) => u.user.kind == ResourceKind.stageSet),
          inStory: users.any((u) => u.user.kind == ResourceKind.story)));
    }
    return (scanned: scanned, pictures: pictures);
  }

  void _toggle(DrawingId id) {
    final selection = _selection!;
    // The limit's note goes with the next choice.
    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    if (selection.contains(id)) {
      setState(() => selection.remove(id));
      return;
    }
    setState(() => selection.add(id));
    if (widget.onMakeStageSet != null &&
        selection.length == widget.maxImagesPerStageSet + 1) {
      // Said once, when the stage set's door closes; more may still be picked to delete.
      messenger.showSnackBar(SnackBar(
          content: Text(AppLocalizations.of(context)
              .imagesSelectLimit(widget.maxImagesPerStageSet))));
    }
  }

  void _make() {
    final chosen = [...?_selection];
    setState(() => _selection = null);
    if (chosen.isNotEmpty) widget.onMakeStageSet?.call(context, chosen);
  }

  /// Deletes every picked picture with its figures and plates: one question to the parent,
  /// which names the users of all of them once; not at all while they are unknown (review D6).
  Future<void> _deletePicked() async {
    final l10n = AppLocalizations.of(context);
    final library = ref.read(drawingLibraryProvider);
    final usage = ref.read(resourceUsageProvider);
    final picked = [...?_selection];
    final List<ResourceUse> uses;
    try {
      uses = await usesOfAll(
          usage,
          [
            for (final id in picked) ...[
              ResourceRef(ResourceKind.drawing, id.value),
              for (final f
                  in await library.figures(drawing: id, withPlates: true))
                ResourceRef(
                    f.isPlate ? ResourceKind.plate : ResourceKind.figure,
                    f.id.value),
            ],
          ],
          failOnUnknown: true);
    } on UsageUnknown {
      if (mounted) showUsageUnknown(context);
      return;
    }
    if (!mounted) return;
    if (await confirmByParent(context,
        action: l10n.deleteDrawingsQuestion(picked.length),
        detail: usedInText(l10n, [for (final u in uses) useName(l10n, u)]))) {
      for (final id in picked) {
        await library.deleteDrawing(id);
      }
      if (mounted) setState(() => _selection = null);
    }
  }

  Widget _body(BuildContext context, _Contents contents, ResourceQuery query) {
    final l10n = AppLocalizations.of(context);
    final scanned = contents.scanned;
    void setQuery(ResourceQuery q) =>
        ref.read(picturesFindProvider.notifier).set(q);
    // Images deleted meanwhile drop out of the selection.
    _selection?.removeWhere((id) => !scanned.any((d) => d.id == id));
    final selection = _selection;
    final selecting = selection != null;
    final local = MaterialLocalizations.of(context);
    final words = pictureWordLabels(l10n, contents.pictures);
    final labels = pictureFindLabels(l10n, words: words);
    // A group's heading: its day, or its word (never the name of a grouping).
    final days = {
      for (final p in contents.pictures)
        dayKey(p.drawing.createdAt):
            local.formatMediumDate(p.drawing.createdAt.toLocal()),
    };
    final groups = applyQuery(contents.pictures, pictureFields, query);
    final shown = [for (final g in groups) ...g.items];
    final grouping = pictureFields.groupingOf(query)?.id;
    // The big scan tile leads the whole library only: not a search's result or a group. An
    // empty library always shows it, whatever the query kept from before says (code review).
    final scanTile = scanned.isEmpty
        ? 1
        : selecting || query.isNarrowing || grouping != null
            ? 0
            : 1;
    Widget tile(PictureListing facts) {
      final drawing = facts.drawing;
      final order = selection?.indexOf(drawing.id) ?? -1;
      return Semantics(
        selected: selecting ? order >= 0 : null,
        child: InkWell(
          key: ValueKey('openDrawing-${drawing.id.value}'),
          borderRadius: BorderRadius.circular(12),
          onTap: selecting
              ? () => _toggle(drawing.id)
              : () => _drawingActions(context, drawing),
          // A long press starts picking, with this picture.
          onLongPress: selecting
              ? null
              : () => setState(() => _selection = [drawing.id]),
          child: Stack(children: [
            Positioned.fill(child: DrawingThumbnail(drawing: drawing)),
            if (order >= 0)
              Positioned(
                top: 8,
                right: 8,
                child: _OrderBadge(
                    key: ValueKey('imagesOrder-${drawing.id.value}'),
                    number: order + 1),
              ),
          ]),
        ),
      );
    }

    final scroll = CustomScrollView(
      key: const ValueKey('libraryImages'),
      slivers: [
        if (scanned.isNotEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            sliver: SliverToBoxAdapter(
              child: LibraryFindBar<PictureListing>(
                items: contents.pictures,
                fields: pictureFields,
                query: query,
                onQuery: setQuery,
                labels: labels,
                door: selecting
                    ? null
                    : ActionSpec(
                        key: const ValueKey('imagesScanDoor'),
                        label: l10n.scanDrawing,
                        icon: KIcons.scan,
                        onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                                builder: (_) => ScanScreen(
                                    onMakeStageSet:
                                        widget.onMakeStageSetDrafts)))),
                extras: [
                  if (!selecting)
                    pickButton(context,
                        keyName: 'imagesSelectSeveral',
                        onPressed: () => setState(() => _selection = [])),
                ],
              ),
            ),
          ),
        if (selecting)
          PinnedHeaderSliver(child: _pickBar(context, selection, shown)),
        if (scanned.isNotEmpty && shown.isEmpty)
          SliverToBoxAdapter(
              child: nothingFoundOf(
                  context, contents.pictures, pictureFields, query, labels,
                  onQuery: setQuery))
        else if (grouping == null || scanned.isEmpty)
          SliverPadding(
            padding: const EdgeInsets.all(12),
            sliver: SliverGrid.builder(
              gridDelegate: libraryGridOf(context),
              itemCount: shown.length + scanTile,
              itemBuilder: (context, index) => index < scanTile
                  ? _ScanTile(onMakeStageSet: widget.onMakeStageSetDrafts)
                  : tile(shown[index - scanTile]),
            ),
          )
        else
          for (final (:key, :items) in groups)
            ...librarySection(
                'pictureSection-${key ?? 'none'}',
                libraryLabelHeader(
                    context,
                    grouping == PictureFind.byDay
                        ? Icons.event
                        : key == null
                            ? Icons.label_off
                            : Icons.sell,
                    key == null
                        ? l10n.libraryNoTag
                        : grouping == PictureFind.byDay
                            ? days[key] ?? key
                            : words[key] ?? key),
                [for (final p in items) tile(p)],
                libraryGridOf(context)),
        if (scanned.isEmpty)
          SliverToBoxAdapter(
            child: libraryEmpty(context, l10n.libraryNoImages,
                const ValueKey('libraryNoImages')),
          ),
      ],
    );
    // Back leaves the picking, not the library.
    return PickBack(
        picking: selecting,
        onLeave: () => setState(() => _selection = null),
        child: scroll);
  }

  /// The pick bar: how many, all, none, "Make a stage set (n)", delete and "Done".
  Widget _pickBar(BuildContext context, List<DrawingId> selection,
      List<PictureListing> shown) {
    final l10n = AppLocalizations.of(context);
    final none = selection.isEmpty;
    return Material(
      key: const ValueKey('imagesPickBar'),
      color: Theme.of(context).colorScheme.surface,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: PickBar(
          count: selection.length,
          onAll: () => setState(() => selection.addAll([
                for (final p in shown)
                  if (!selection.contains(p.drawing.id)) p.drawing.id,
              ])),
          onNone: none ? null : () => setState(selection.clear),
          onDone: () => setState(() => _selection = null),
          actions: [
            if (widget.onMakeStageSet != null)
              ActionSpec(
                  key: const ValueKey('imagesMakeStageSet'),
                  label: l10n.imagesMakeStageSet(selection.length),
                  icon: KIcons.stageSets,
                  // one scene per picture, as many as a stage set takes
                  onPressed:
                      none || selection.length > widget.maxImagesPerStageSet
                          ? null
                          : _make),
            ActionSpec(
                key: const ValueKey('imagesPickDelete'),
                label: l10n.pickDelete(selection.length),
                icon: KIcons.delete,
                onPressed: none ? null : _deletePicked),
          ],
        ),
      ),
    );
  }

  Future<void> _drawingActions(BuildContext context, Drawing drawing) async {
    final onTryOnStage = widget.onTryOnStage;
    final onMakeStageSet = widget.onMakeStageSet;
    final onShowFigures = widget.onShowFigures;
    final onShowStageSets = widget.onShowStageSets;
    final onMakeStory = widget.onMakeStory;
    final l10n = AppLocalizations.of(context);
    // Read before waiting: the tab may be gone once the sheet closes.
    final library = ref.read(drawingLibraryProvider);
    final analyzer = ref.read(drawingAnalyzerProvider);
    final usage = ref.read(resourceUsageProvider);
    // The AI's findings no figure shows yet (plan ai-cut-assist).
    final toCut = await aiFoundToCut(library, drawing);
    if (!context.mounted) return;
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (onShowFigures != null || onShowStageSets != null)
                _groupHeading(
                    context, 'drawingGroupLook', l10n.drawingGroupLook),
              if (onShowFigures != null)
                libraryActionTile(context, 'drawingShowFigures',
                    Icons.emoji_people, l10n.drawingShowFigures),
              if (onShowStageSets != null)
                libraryActionTile(context, 'drawingShowStageSets',
                    Icons.view_carousel, l10n.drawingShowStageSets),
              _groupHeading(context, 'drawingGroupCut', l10n.drawingGroupCut),
              libraryActionTile(context, 'drawingCutMore', Icons.library_add,
                  l10n.drawingCutMore),
              libraryActionTile(context, 'drawingReview', Icons.content_cut,
                  l10n.drawingReview),
              _groupHeading(context, 'drawingGroupAi', l10n.drawingGroupAi),
              libraryActionTile(context, 'drawingAnalyze', Icons.auto_awesome,
                  l10n.drawingAnalyze),
              if (drawing.analysedAt != null)
                libraryActionTile(context, 'drawingAiResults', Icons.fact_check,
                    l10n.drawingAiResults),
              libraryActionTile(context, 'drawingFindParts', Icons.extension,
                  l10n.drawingFindParts),
              if (toCut > 0)
                libraryActionTile(context, 'drawingCutAiFound',
                    Icons.auto_fix_high, l10n.drawingCutAiFound(toCut)),
              if (onTryOnStage != null ||
                  onMakeStageSet != null ||
                  onMakeStory != null)
                _groupHeading(
                    context, 'drawingGroupStage', l10n.drawingGroupStage),
              if (onTryOnStage != null)
                libraryActionTile(context, 'drawingTryOnStage', Icons.theaters,
                    l10n.tryOnStage),
              if (onMakeStageSet != null)
                libraryActionTile(context, 'drawingMakeStageSet',
                    Icons.landscape, l10n.drawingMakeStageSet),
              if (onMakeStory != null)
                libraryActionTile(context, 'drawingMakeStory',
                    Icons.auto_stories, l10n.makeStory),
              const Divider(),
              libraryActionTile(context, 'drawingDelete', Icons.delete_outline,
                  l10n.drawingDelete),
            ],
          ),
        ),
      ),
    );
    if (!context.mounted) return;
    switch (action) {
      case 'drawingShowFigures':
        onShowFigures?.call(context, drawing.id);
      case 'drawingShowStageSets':
        onShowStageSets?.call(context, drawing.id);
      case 'drawingCutMore':
        await Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => FigureReviewScreen(
                drawings: [drawing], mode: ReviewMode.more)));
      case 'drawingReview':
        await Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => FigureReviewScreen(drawings: [drawing])));
      case 'drawingCutAiFound':
        await cutAiFound(context, drawing);
      case 'drawingFindParts':
        await Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => FindPartsScreen(drawing: drawing)));
      case 'drawingAiResults':
        await checkAiResults(context, [drawing],
            onMakeStageSet: widget.onMakeStageSetDrafts);
      case 'drawingAnalyze':
        // The latest record: the drawing in the grid may be older than its analysis.
        final current = await library.drawing(drawing.id);
        if (current == null || !context.mounted) return;
        await analyzeDrawingWithAi(context,
            drawing: current,
            analyzer: analyzer,
            library: library,
            onMakeStageSet: widget.onMakeStageSetDrafts);
      case 'drawingTryOnStage':
        onTryOnStage?.call(context, drawing.id);
      case 'drawingMakeStageSet':
        onMakeStageSet?.call(context, [drawing.id]);
      case 'drawingMakeStory':
        onMakeStory?.call(context, pictures: [drawing.id]);
      case 'drawingDelete':
        // Its figures and plates go with it: their users are named too.
        final List<ResourceUse> uses;
        try {
          uses = await usesOfAll(
              usage,
              [
                ResourceRef(ResourceKind.drawing, drawing.id.value),
                for (final f in await library.figures(
                    drawing: drawing.id, withPlates: true))
                  ResourceRef(
                      f.isPlate ? ResourceKind.plate : ResourceKind.figure,
                      f.id.value),
              ],
              failOnUnknown: true);
        } on UsageUnknown {
          // Not deleted without knowing who uses it (review D6).
          if (context.mounted) showUsageUnknown(context);
          return;
        }
        if (!context.mounted) return;
        if (await confirmByParent(context,
            action: l10n.deleteDrawingQuestion,
            detail:
                usedInText(l10n, [for (final u in uses) useName(l10n, u)]))) {
          await library.deleteDrawing(drawing.id);
        }
    }
  }
}

/// A heading of a group in an image's actions (exploration U24).
Widget _groupHeading(BuildContext context, String key, String text) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Text(text,
          key: ValueKey(key),
          style: Theme.of(context)
              .textTheme
              .labelLarge
              ?.copyWith(color: Theme.of(context).colorScheme.primary)),
    );

/// An image's place in the selection, 1 first.
class _OrderBadge extends StatelessWidget {
  const _OrderBadge({super.key, required this.number});

  final int number;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: colors.primary,
        shape: BoxShape.circle,
        border: Border.all(color: colors.onPrimary, width: 2),
      ),
      alignment: Alignment.center,
      child: Text('$number',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(color: colors.onPrimary, fontWeight: FontWeight.bold)),
    );
  }
}

/// The first tile of the Images tab: opens the scan flow.
class _ScanTile extends StatelessWidget {
  const _ScanTile({this.onMakeStageSet});

  final MakeStageSetDrafts? onMakeStageSet;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Card(
      key: const ValueKey('imagesScan'),
      color: colors.primaryContainer,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => ScanScreen(onMakeStageSet: onMakeStageSet))),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.document_scanner,
                  size: 56, color: colors.onPrimaryContainer),
              const SizedBox(height: 12),
              Text(
                l10n.scanDrawing,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(color: colors.onPrimaryContainer),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
