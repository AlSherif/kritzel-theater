// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/widgets/parent_gate.dart';
import '../../../../core/widgets/used_in.dart';
import '../../../../core/widgets/close_route.dart';
import '../../../../core/widgets/made_together_link.dart';
import '../../ai_scan/ai_scan.dart';
import '../../library/library.dart';
import '../../review/review.dart';
import 'analyze_drawing.dart';
import 'figure_sheet.dart' show useTile;
import 'figures_tab.dart' show openFigure;
import 'find_parts_screen.dart';

/// What a picture's page can start outside `drawings` (wired by the app, as the Pictures tab's
/// doors are): each null door leaves its action out, as on a trip from the story maker.
final class PictureDoors {
  const PictureDoors({
    this.onTryOnStage,
    this.onMakeStageSet,
    this.onMakeStageSetDrafts,
    this.onMakeStory,
  });

  /// "Try on stage".
  final TryOnStage? onTryOnStage;

  /// "Make a stage set" from this picture.
  final MakeStageSet? onMakeStageSet;

  /// Makes stage set drafts after the AI's look (the AI's results end with it).
  final MakeStageSetDrafts? onMakeStageSetDrafts;

  /// "Make a story" with this picture.
  final MakeStory? onMakeStory;
}

/// Opens the page of the picture [picture] (ADR-0033: the one opener of a picture's page).
Future<void> openPicture(BuildContext context, DrawingId picture,
    {PictureDoors doors = const PictureDoors()}) {
  final item = ResourceRef(ResourceKind.drawing, picture.value);
  markOpened(context, item);
  return Navigator.of(context).push(themedRoute<void>(
      settings: ItemLinks.routeOf(item),
      (_) => PicturePage(picture: picture, doors: doors)));
}

typedef _Picture = ({
  Drawing drawing,
  DrawingDescription? description,
  List<Figure> figures,
  List<ResourceUse> stageSets,
  List<ResourceUse> stories,
  int toCut,
});

/// A picture's page (plan item-pages-and-links; it replaces the Pictures tab's action sheet,
/// exploration U24), built on [ItemPage]. What it is: the sheet with its cut-outs outlined (a
/// tap on one opens the figure or puts it back, "Not a figure"), its name, its day and what
/// the AI wrote about it. What was made of it: its figures, and the stage sets and stories
/// that use it or something cut from it (read through `ResourceUsage`, opened through
/// `drawings`' door, ADR-0033), and the row "Made together" (the chain, plan made-together).
/// What you can do: "Make a stage set" first, then "Cut more";
/// under "more" the cut-outs' edit, the AI's look (analyze, its results, find parts, cut what
/// it found), rename, "Try on stage", "Make a story" and, last, delete behind the parent
/// gate. It follows the library: what a flow started here made shows when the flow returns.
/// While a one-tap run works on the picture ([picturesInOneTapProvider]) cutting more and
/// deleting are shown but wait, and a line above the actions says why.
class PicturePage extends ConsumerStatefulWidget {
  const PicturePage(
      {super.key, required this.picture, this.doors = const PictureDoors()});

  final DrawingId picture;
  final PictureDoors doors;

  @override
  ConsumerState<PicturePage> createState() => _PicturePageState();
}

class _PicturePageState extends ConsumerState<PicturePage> {
  late final DrawingLibrary _library = ref.read(drawingLibraryProvider);
  late final ResourceUsage _usage = ref.read(resourceUsageProvider);
  final _subscriptions = <StreamSubscription<void>>[];
  _Picture? _loaded;
  var _generation = 0;
  var _gone = false;

  @override
  void initState() {
    super.initState();
    _subscriptions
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
    final _Picture? loaded;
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

  Future<_Picture?> _read() async {
    final drawing = await _library.drawing(widget.picture);
    if (drawing == null) return null;
    DrawingDescription? description;
    try {
      description = (await _library.drawingMetadata(drawing.id))?.description;
    } on Object {
      // Shown by its day only.
    }
    final all = await _library.figures(drawing: drawing.id, withPlates: true);
    // Who uses the picture, a figure cut from it or one of its plates; unknown reads as none.
    final uses = await usesOfAll(_usage, [
      ResourceRef(ResourceKind.drawing, drawing.id.value),
      for (final f in all)
        ResourceRef(
            f.isPlate ? ResourceKind.plate : ResourceKind.figure, f.id.value),
    ]);
    return (
      drawing: drawing,
      description: description,
      figures: [
        for (final f in all)
          if (!f.isPlate) f,
      ],
      stageSets: [
        for (final u in uses)
          if (u.user.kind == ResourceKind.stageSet) u,
      ],
      stories: [
        for (final u in uses)
          if (u.user.kind == ResourceKind.story) u,
      ],
      toCut: await aiFoundToCut(_library, drawing),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final loaded = _loaded;
    return PaperScreen(
      title: loaded == null
          ? l10n.picturePageTitle
          : pictureNameOf(context, loaded.drawing, loaded.description),
      screenId: 'picturePage',
      pictures: true,
      body: loaded == null
          ? const Center(child: CircularProgressIndicator())
          : _page(context, loaded),
    );
  }

  Widget _page(BuildContext context, _Picture p) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final doors = widget.doors;
    final links = ref.watch(drawingsItemLinksProvider);
    final drawing = p.drawing;
    final date = MaterialLocalizations.of(context)
        .formatMediumDate(drawing.createdAt.toLocal());
    final makeStageSet = doors.onMakeStageSet;
    final oneTap = ref.watch(storyInOneTapProvider);
    final hasOneTap = oneTap != null;
    // While a one-tap run works on this picture, cutting more and deleting wait for it.
    final inOneTap = ref.watch(
        picturesInOneTapProvider.select((busy) => busy.contains(drawing.id)));
    final cutMore = ActionSpec(
        key: const ValueKey('drawingCutMore'),
        label: l10n.drawingCutMore,
        icon: KIcons.figureCut,
        rank: makeStageSet == null && !hasOneTap
            ? ActionRank.primary
            : ActionRank.secondary,
        onPressed: inOneTap
            ? null
            : () => _push(FigureReviewScreen(
                drawings: [drawing], mode: ReviewMode.more)));
    final stageSet = makeStageSet == null
        ? null
        : ActionSpec(
            key: const ValueKey('drawingMakeStageSet'),
            label: l10n.drawingMakeStageSet,
            icon: KIcons.stageSets,
            rank: oneTap == null ? ActionRank.primary : ActionRank.secondary,
            onPressed: () => makeStageSet(context, [drawing.id]));
    return ItemPage(
      key: const ValueKey('picturePage'),
      picture: _OutlinedPicture(
          drawing: drawing, figures: p.figures, onFigure: _cutOutActions),
      about: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(pictureNameOf(context, drawing, p.description),
              key: const ValueKey('pictureName'),
              style: theme.textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text(
              [
                date,
                l10n.pictureFigureCount(p.figures.length),
                if (drawing.analysedAt != null) l10n.drawingAnalyzed,
              ].join(' · '),
              key: const ValueKey('pictureFacts'),
              style: theme.textTheme.bodyMedium),
          if (p.description?.summary case final summary?
              when summary.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(summary, style: theme.textTheme.bodyLarge),
          ],
        ],
      ),
      belongsTo: [
        if (p.figures.isEmpty)
          _NothingYet(
              key: const ValueKey('pictureNoFigures'),
              label: l10n.tabFigures,
              text: l10n.pictureNoFigures)
        else
          RelationRow(
            key: const ValueKey('pictureFigures'),
            label: l10n.tabFigures,
            items: [
              for (final f in p.figures)
                LinkTile(
                  key: ValueKey('pictureFigure-${f.id.value}'),
                  title: f.name ?? roleLabel(l10n, f.defaultRole),
                  picture: FigureSprite(figure: f.id),
                  onOpen: () => _openFigure(f.id),
                ),
            ],
          ),
        if (p.stageSets.isEmpty && p.stories.isEmpty)
          _NothingYet(
              key: const ValueKey('pictureNothingMade'),
              label: l10n.itemMadeInto,
              text: l10n.pictureNothingMade),
        if (p.stageSets.isNotEmpty)
          RelationRow(
            key: const ValueKey('pictureStageSets'),
            label: l10n.tabStageSets,
            items: [
              for (final use in p.stageSets)
                useTile(context, links, use, 'pictureUse'),
            ],
          ),
        if (p.stories.isNotEmpty)
          RelationRow(
            key: const ValueKey('pictureStories'),
            label: l10n.tabStories,
            items: [
              for (final use in p.stories)
                useTile(context, links, use, 'pictureUse'),
            ],
          ),
        // The chain from this picture to its stories, with what is still open.
        if (ref.watch(drawingsMadeTogetherProvider) case final together?)
          MadeTogetherLink(
              onOpen: () => together(context,
                  ResourceRef(ResourceKind.drawing, drawing.id.value))),
        // Right above the actions, two of which wait.
        if (inOneTap)
          Text(l10n.pictureInOneTap,
              key: const ValueKey('pictureInOneTap'),
              style: theme.textTheme.bodyLarge),
      ],
      // "Story in one tap" leads when the app wired it (plan one-tap-from-anywhere): the run
      // skips what the picture already has.
      primary: oneTap != null
          ? ActionSpec(
              key: const ValueKey('drawingStoryInOneTap'),
              label: l10n.storyInOneTap,
              icon: KIcons.storyFromPicture,
              onPressed: () => oneTap(context, [drawing.id]))
          : stageSet ?? cutMore,
      actions: [
        if (oneTap != null && stageSet != null) stageSet,
        if (oneTap != null || stageSet != null) cutMore,
      ],
      more: [
        ActionSpec(
            key: const ValueKey('drawingReview'),
            label: l10n.drawingReview,
            icon: KIcons.refine,
            onPressed: () => _push(FigureReviewScreen(drawings: [drawing]))),
        ActionSpec(
            key: const ValueKey('drawingAnalyze'),
            label: l10n.drawingAnalyze,
            icon: KIcons.ai,
            onPressed: _analyze),
        if (drawing.analysedAt != null)
          ActionSpec(
              key: const ValueKey('drawingAiResults'),
              label: l10n.drawingAiResults,
              icon: KIcons.checked,
              onPressed: () => checkAiResults(context, [drawing],
                  onMakeStageSet: doors.onMakeStageSetDrafts)),
        ActionSpec(
            key: const ValueKey('drawingFindParts'),
            label: l10n.drawingFindParts,
            icon: KIcons.parts,
            onPressed: () => _push(FindPartsScreen(drawing: drawing))),
        if (p.toCut > 0)
          ActionSpec(
              key: const ValueKey('drawingCutAiFound'),
              label: l10n.drawingCutAiFound(p.toCut),
              icon: KIcons.figureNew,
              onPressed: inOneTap ? null : () => cutAiFound(context, drawing)),
        ActionSpec(
            key: const ValueKey('drawingRename'),
            label: l10n.layoutRename,
            icon: KIcons.rename,
            onPressed: () => _rename(p)),
        if (doors.onTryOnStage case final tryOnStage?)
          ActionSpec(
              key: const ValueKey('drawingTryOnStage'),
              label: l10n.tryOnStage,
              icon: KIcons.stage,
              onPressed: () => tryOnStage(context, drawing.id)),
        if (doors.onMakeStory case final makeStory?)
          ActionSpec(
              key: const ValueKey('drawingMakeStory'),
              label: l10n.makeStory,
              icon: KIcons.storyFromPicture,
              onPressed: () => makeStory(context, pictures: [drawing.id])),
        ActionSpec(
            key: const ValueKey('drawingDelete'),
            label: l10n.drawingDelete,
            icon: KIcons.delete,
            onPressed: inOneTap ? null : () => _delete(drawing)),
      ],
    );
  }

  Future<void> _push(Widget screen) =>
      Navigator.of(context).push(themedRoute<void>((_) => screen));

  Future<void> _analyze() async {
    // The latest record: the page may be older than the picture's last analysis.
    final current = await _library.drawing(widget.picture);
    if (current == null || !mounted) return;
    await analyzeDrawingWithAi(context,
        drawing: current,
        analyzer: ref.read(drawingAnalyzerProvider),
        library: _library,
        onMakeStageSet: widget.doors.onMakeStageSetDrafts);
  }

  /// The picture's name is its description's title; the family's from then on.
  Future<void> _rename(_Picture p) async {
    final l10n = AppLocalizations.of(context);
    final old = p.description;
    final name = await askLibraryName(context, old?.title ?? '',
        label: l10n.pictureNameLabel);
    if (name == null) return;
    final title = name.trim();
    try {
      await _library.setDrawingDescription(
          p.drawing.id,
          DrawingDescription(
            title: title.isEmpty ? null : title,
            summary: old?.summary,
            tags: old?.tags,
            stageSetTitle: old?.stageSetTitle,
            setting: old?.setting,
            source: old?.source ?? DescriptionSource.family,
            editedByFamily: old?.editedByFamily ?? const {},
            unknown: old?.unknown ?? const {},
          ));
    } on Object {
      if (mounted) showNote(context, l10n.actionFailed);
    }
  }

  /// Deletes the picture with its figures and plates behind the parent gate, after naming who
  /// uses any of them; not at all while that is unknown (review D6).
  Future<void> _delete(Drawing drawing) async {
    final l10n = AppLocalizations.of(context);
    final List<ResourceUse> uses;
    try {
      uses = await usesOfAll(
          _usage,
          [
            ResourceRef(ResourceKind.drawing, drawing.id.value),
            for (final f in await _library.figures(
                drawing: drawing.id, withPlates: true))
              ResourceRef(f.isPlate ? ResourceKind.plate : ResourceKind.figure,
                  f.id.value),
          ],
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
        action: l10n.deleteDrawingQuestion,
        detail: usedInText(l10n, [for (final u in uses) useName(l10n, u)]))) {
      // The reload finds it gone and closes the page.
      await _library.deleteDrawing(drawing.id);
    }
  }

  /// A tap on a cut-out in the picture: open the figure, or put it back ("Not a figure").
  /// Opens a figure's page: through the door when the app wired it, so a page of that figure
  /// that is open below is returned to, never opened twice (ADR-0033).
  Future<void> _openFigure(FigureId id) async {
    final open = ref.read(drawingsItemLinksProvider).open;
    if (open == null) return openFigure(context, id);
    await open(context, ResourceRef(ResourceKind.figure, id.value));
  }

  Future<void> _cutOutActions(Figure figure) async {
    final l10n = AppLocalizations.of(context);
    final action = await showPaperSheet<String>(
      context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                  height: 120,
                  child: FigureSprite(figure: figure.id, framed: true)),
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(figure.name ?? roleLabel(l10n, figure.defaultRole),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium),
              ),
              libraryActionTile(context, 'pictureCutOutOpen', KIcons.figures,
                  l10n.pictureCutOutOpen),
              libraryActionTile(context, 'pictureCutOutNotAFigure',
                  KIcons.figureNotAFigure, l10n.notAFigure),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    switch (action) {
      case 'pictureCutOutOpen':
        await _openFigure(figure.id);
      case 'pictureCutOutNotAFigure':
        await putFigureBack(context, ref, figure.id);
    }
  }
}

/// The name a picture shows with: its description's title, else "Picture of" its day.
String pictureNameOf(
    BuildContext context, Drawing drawing, DrawingDescription? description) {
  final title = description?.title?.trim();
  if (title != null && title.isNotEmpty) return title;
  return AppLocalizations.of(context).pictureOfDay(
      MaterialLocalizations.of(context)
          .formatMediumDate(drawing.createdAt.toLocal()));
}

/// A row's heading with a line that says nothing is there yet.
class _NothingYet extends StatelessWidget {
  const _NothingYet({super.key, required this.label, required this.text});

  final String label, text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
            header: true,
            child: Text(label, style: theme.textTheme.titleMedium)),
        const SizedBox(height: 4),
        Text(text, style: theme.textTheme.bodyLarge),
      ],
    );
  }
}

/// The picture with each cut-out's box outlined; a tap on one calls [onFigure]. A box is at
/// least 48 px wide and high to the finger, whatever the cut-out's size.
class _OutlinedPicture extends ConsumerStatefulWidget {
  const _OutlinedPicture(
      {required this.drawing, required this.figures, required this.onFigure});

  final Drawing drawing;
  final List<Figure> figures;
  final void Function(Figure figure) onFigure;

  @override
  ConsumerState<_OutlinedPicture> createState() => _OutlinedPictureState();
}

class _OutlinedPictureState extends ConsumerState<_OutlinedPicture> {
  late Future<Uint8List?> _bytes = _read();

  Future<Uint8List?> _read() async {
    try {
      return await ref
          .read(drawingLibraryProvider)
          .drawingBytes(widget.drawing.id);
    } on Object {
      return null;
    }
  }

  @override
  void didUpdateWidget(_OutlinedPicture old) {
    super.didUpdateWidget(old);
    if (old.drawing.id != widget.drawing.id) _bytes = _read();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final drawing = widget.drawing;
    return LayoutBuilder(builder: (context, box) {
      final scale = math.min(
          box.maxWidth / drawing.widthPx, box.maxHeight / drawing.heightPx);
      final width = drawing.widthPx * scale, height = drawing.heightPx * scale;
      return Center(
        child: SizedBox(
          key: const ValueKey('pictureSheet'),
          width: width,
          height: height,
          child: Stack(children: [
            Positioned.fill(
              child: FutureBuilder<Uint8List?>(
                future: _bytes,
                builder: (context, snapshot) {
                  // Shown while it loads, when its file is missing or can't be read.
                  final empty = ColoredBox(
                      color: colors.surfaceContainerHighest,
                      child: const DrawnIcon(KIcons.pictures, size: 40));
                  final bytes = snapshot.data;
                  if (bytes == null) return empty;
                  return Image.memory(bytes,
                      fit: BoxFit.fill,
                      gaplessPlayback: true,
                      errorBuilder: (_, __, ___) => empty);
                },
              ),
            ),
            for (final figure in widget.figures)
              Positioned.fromRect(
                rect: _touchRect(figure.box, scale),
                child: Semantics(
                  button: true,
                  label: l10n.linkOpen(
                      figure.name ?? roleLabel(l10n, figure.defaultRole)),
                  excludeSemantics: true,
                  child: InkWell(
                    key: ValueKey('pictureCutOut-${figure.id.value}'),
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => widget.onFigure(figure),
                    child: Center(
                      child: Container(
                        width: figure.box.width * scale,
                        height: figure.box.height * scale,
                        decoration: BoxDecoration(
                          border: Border.all(color: colors.primary, width: 3),
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      );
    });
  }

  /// The cut-out's box on screen, grown about its middle to at least 48 px each way.
  static Rect _touchRect(PixelBox box, double scale) {
    final shown = Rect.fromLTWH(
        box.x * scale, box.y * scale, box.width * scale, box.height * scale);
    return Rect.fromCenter(
        center: shown.center,
        width: math.max(48, shown.width),
        height: math.max(48, shown.height));
  }
}
