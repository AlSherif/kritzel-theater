// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/widgets/usage_unknown.dart';
import '../../../../core/widgets/parent_gate.dart';
import '../../../../core/widgets/used_in.dart';
import '../../library/library.dart';
import '../../ai_scan/ai_scan.dart';
import 'analyze_drawing.dart';
import 'find_parts_screen.dart';
import '../../review/review.dart';
import '../../scanning/scanning.dart';

/// The library's Images tab (a body without a Scaffold; the app shell hosts it): a big "Scan a
/// drawing" tile, then the scanned drawings (an analysed one carries the AI's mark). Tapping a
/// drawing opens its actions, grouped under headings (exploration U24): look (what was made of
/// it), cut out (cut more, edit the cut-outs), AI (analyze it, once analysed check the AI's
/// results, find parts, cut what the AI found), stage (try it on stage, make a stage set from
/// it, make a story with it), and last delete it behind the parent gate. "Several images → one stage set" switches to a selection mode: taps
/// pick up to [maxImagesPerStageSet] images, numbered in tap order (the scenes' order), and a
/// bottom bar makes the stage set from them (plan add-scene-dialog).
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

  /// "Existing figures": the Figures tab by image, at this one. Null: no such action.
  final ShowFromDrawing? onShowFigures;

  /// "Existing stage sets": the Stage sets tab by image, at this one. Null: no such action.
  final ShowFromDrawing? onShowStageSets;

  /// "Make a story" with this picture (plan prompt-screen). Null: no such action.
  final MakeStory? onMakeStory;

  /// How many images one stage set takes (one scene each; the app passes the stage set limit).
  final int maxImagesPerStageSet;

  @override
  ConsumerState<ImagesTab> createState() => _ImagesTabState();
}

class _ImagesTabState extends ConsumerState<ImagesTab> {
  /// Null: not selecting; else the chosen images in tap order.
  List<DrawingId>? _selection;

  @override
  Widget build(BuildContext context) {
    return LibraryLoader<List<Drawing>>(
      load: (library) => library.drawings(),
      builder: (context, drawings) => _body(context, drawings),
    );
  }

  void _toggle(DrawingId id) {
    final selection = _selection!;
    // The limit's note goes with the next choice.
    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    if (selection.contains(id)) {
      setState(() => selection.remove(id));
    } else if (selection.length >= widget.maxImagesPerStageSet) {
      // Floating above the bottom bar, so "Make a stage set" stays reachable.
      messenger.showSnackBar(SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 96),
          content: Text(AppLocalizations.of(context)
              .imagesSelectLimit(widget.maxImagesPerStageSet))));
    } else {
      setState(() => selection.add(id));
    }
  }

  void _make() {
    final chosen = [...?_selection];
    setState(() => _selection = null);
    if (chosen.isNotEmpty) widget.onMakeStageSet?.call(context, chosen);
  }

  Widget _body(BuildContext context, List<Drawing> drawings) {
    final l10n = AppLocalizations.of(context);
    final scanned = scannedDrawings(drawings);
    // Images deleted meanwhile drop out of the selection.
    _selection?.removeWhere((id) => !scanned.any((d) => d.id == id));
    final selection = _selection;
    final selecting = selection != null;
    final scanTile = selecting ? 0 : 1;
    final grid = CustomScrollView(
      key: const ValueKey('libraryImages'),
      slivers: [
        if (widget.onMakeStageSet != null && scanned.length > 1)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            sliver: SliverToBoxAdapter(
              child: selecting
                  ? Text(l10n.imagesSelectHint,
                      key: const ValueKey('imagesSelectHint'),
                      style: Theme.of(context).textTheme.titleMedium)
                  : Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        key: const ValueKey('imagesSelectSeveral'),
                        style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 56)),
                        onPressed: () => setState(() => _selection = []),
                        icon: const Icon(Icons.collections),
                        label: Text(l10n.imagesSelectSeveral),
                      ),
                    ),
            ),
          ),
        SliverPadding(
          padding: const EdgeInsets.all(12),
          sliver: SliverGrid.builder(
            gridDelegate: libraryGridOf(context),
            itemCount: scanned.length + scanTile,
            itemBuilder: (context, index) {
              if (index < scanTile) {
                return _ScanTile(onMakeStageSet: widget.onMakeStageSetDrafts);
              }
              final drawing = scanned[index - scanTile];
              final order = selection?.indexOf(drawing.id) ?? -1;
              return Semantics(
                selected: selecting ? order >= 0 : null,
                child: InkWell(
                  key: ValueKey('openDrawing-${drawing.id.value}'),
                  borderRadius: BorderRadius.circular(12),
                  onTap: selecting
                      ? () => _toggle(drawing.id)
                      : () => _drawingActions(context, drawing),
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
            },
          ),
        ),
        if (scanned.isEmpty)
          SliverToBoxAdapter(
            child: libraryEmpty(context, l10n.libraryNoImages,
                const ValueKey('libraryNoImages')),
          ),
      ],
    );
    if (!selecting) return grid;
    // Back leaves the selection, not the library.
    return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) setState(() => _selection = null);
        },
        child: Column(children: [
          Expanded(child: grid),
          Material(
            elevation: 3,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                TextButton(
                  key: const ValueKey('imagesSelectCancel'),
                  style: TextButton.styleFrom(minimumSize: const Size(0, 56)),
                  onPressed: () => setState(() => _selection = null),
                  child: Text(l10n.cancel),
                ),
                const Spacer(),
                Flexible(
                  flex: 4,
                  child: FilledButton.icon(
                    key: const ValueKey('imagesMakeStageSet'),
                    style:
                        FilledButton.styleFrom(minimumSize: const Size(0, 56)),
                    onPressed: selection.isEmpty ? null : _make,
                    icon: const Icon(Icons.landscape),
                    label: Text(l10n.imagesMakeStageSet(selection.length),
                        overflow: TextOverflow.ellipsis),
                  ),
                ),
              ]),
            ),
          ),
        ]));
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
