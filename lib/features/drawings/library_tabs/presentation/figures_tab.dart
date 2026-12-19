// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/widgets/full_sheet.dart';
import '../../../../core/widgets/parent_gate.dart';
import '../../../../core/widgets/tile_label.dart';
import '../../../../core/widgets/used_in.dart';
import '../../library/library.dart';
import '../../ai_scan/ai_scan.dart';
import 'figure_sheet.dart';

typedef _Contents = ({
  List<Drawing> drawings,
  List<Figure> figures,
  List<TagCount> tags,

  /// Who uses each used figure (stage sets and stories), by its id.
  Map<String, List<ResourceUse>> uses,
});

/// The library's Figures tab (a body without a Scaffold; the app shell hosts it): every
/// cut-out and background plate (plates first in their drawing), all together, by drawing or
/// by tag, or, once stories use figures, by story. Tapping a figure opens its sheet (name, tags,
/// where it is used; no parent gate); deleting is behind the parent gate, which names who uses
/// the figure, and the automatic plate goes only with its drawing.
class FiguresTab extends ConsumerWidget {
  const FiguresTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Watched here, in build, and handed to the body.
    final view = ref.watch(figuresViewProvider);
    final focus = ref.watch(figuresFocusProvider);
    final usage = ref.watch(resourceUsageProvider);
    return LibraryLoader<_Contents>(
      alsoOn: usage.changes,
      load: (library) async => (
        drawings: await library.drawings(),
        figures: platesFirst(await library.figures(withPlates: true)),
        tags: await library.allTags(),
        uses: await _uses(usage),
      ),
      builder: (context, contents) =>
          _body(context, ref, view, focus, contents),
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

  Widget _body(BuildContext context, WidgetRef ref, LibraryView view,
      DrawingId? focus, _Contents contents) {
    final l10n = AppLocalizations.of(context);
    if (contents.figures.isEmpty) {
      return libraryEmpty(
          context, l10n.libraryNoFigures, const ValueKey('libraryNoFigures'));
    }
    Widget tile(Figure figure) => _figureTile(context, ref, figure, contents);
    List<Widget> tiles(List<Figure> figures) => [
          for (final figure in figures) tile(figure),
        ];
    List<ResourceUse> usersOf(Figure f) =>
        contents.uses[f.id.value] ?? const [];
    // "By story" once a story uses a figure; until then a chosen "By story" shows all.
    final byStory = contents.figures
        .any((f) => usersOf(f).any((u) => u.user.kind == ResourceKind.story));
    final shown =
        view == LibraryView.byStory && !byStory ? LibraryView.all : view;
    final sections = switch (shown) {
      LibraryView.all => [
          SliverPadding(
            padding: const EdgeInsets.all(12),
            sliver: SliverGrid.builder(
              gridDelegate: libraryGridOf(context),
              itemCount: contents.figures.length,
              itemBuilder: (context, index) => tile(contents.figures[index]),
            ),
          ),
        ],
      LibraryView.byDrawing => [
          for (final (:key, :items) in groupByDrawing(
              scannedDrawings(contents.drawings),
              contents.figures,
              (f) => _drawingOf(f, contents),
              first: focus == null
                  ? null
                  : contents.drawings.where((d) => d.id == focus).firstOrNull))
            ...librarySection(
                'figureSection-${key?.id.value ?? 'other'}',
                key == null
                    ? libraryLabelHeader(
                        context, Icons.help_outline, l10n.libraryOtherDrawing)
                    : libraryDrawingHeader(context, key),
                tiles(items),
                libraryGridOf(context)),
        ],
      LibraryView.byTag => [
          for (final (:key, :items)
              in groupByTag(contents.figures, (f) => f.tags))
            ...librarySection(
                key == null ? 'figureSection-noTag' : 'figureSection-tag-$key',
                libraryLabelHeader(
                    context,
                    key == null ? Icons.label_off : Icons.sell,
                    key ?? l10n.libraryNoTag),
                tiles(items),
                libraryGridOf(context)),
        ],
      LibraryView.byStory => [
          for (final (:key, :items) in groupByStory(contents.figures, usersOf))
            ...librarySection(
                key == null
                    ? 'figureSection-noStory'
                    : 'figureSection-story-${key.user.id}',
                libraryLabelHeader(
                    context,
                    key == null ? Icons.do_not_disturb_on : Icons.auto_stories,
                    key == null ? l10n.libraryNotInStory : useName(l10n, key)),
                tiles(items),
                libraryGridOf(context)),
        ],
    };
    final focusNothing = focus != null &&
        shown == LibraryView.byDrawing &&
        !contents.figures.any((f) => _drawingOf(f, contents)?.id == focus);
    // A new focus starts at the top, where its image now is.
    return KeyedSubtree(
        key: ValueKey(focus),
        child: CustomScrollView(
          key: const ValueKey('libraryFigures'),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              sliver: SliverToBoxAdapter(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: LibraryViewChooser(
                      tab: 'figures',
                      provider: figuresViewProvider,
                      byStory: byStory),
                ),
              ),
            ),
            if (focusNothing) libraryFocusNothing(context),
            ...sections,
          ],
        ));
  }

  /// The drawing a figure was cut out of, if it is listed.
  Drawing? _drawingOf(Figure figure, _Contents contents) {
    for (final d in contents.drawings) {
      if (d.id == figure.drawing) return d;
    }
    return null;
  }

  Widget _figureTile(
      BuildContext context, WidgetRef ref, Figure figure, _Contents contents) {
    final l10n = AppLocalizations.of(context);
    return Card(
      key: ValueKey('figure-${figure.id.value}'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _figureSheet(context, ref, figure, contents),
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
                  if (figure.isPlate)
                    Positioned(
                      left: 8,
                      top: 8,
                      child: Chip(
                        key: ValueKey('plateBadge-${figure.id.value}'),
                        avatar: const Icon(Icons.wallpaper, size: 18),
                        label: Text(l10n.figureBackgroundBadge),
                        visualDensity: VisualDensity.compact,
                      ),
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
                  // A single word (a role) shrinks rather than "Mova…" (U16).
                  child: TileLabel(
                      figure.name ??
                          (figure.isPlate
                              ? l10n.figureBackgroundBadge
                              : roleLabel(l10n, figure.defaultRole)),
                      maxLines: 1,
                      textAlign: TextAlign.start),
                ),
                // The automatic plate goes only with its drawing.
                if (!figure.isAutomaticPlate)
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

  Future<void> _delete(
      BuildContext context, WidgetRef ref, Figure figure) async {
    final l10n = AppLocalizations.of(context);
    // Read before waiting: the tab may be gone once the gate is passed.
    final deleter = ref.read(figureDeleterProvider);
    final uses = await usesOfAll(ref.read(resourceUsageProvider), [
      ResourceRef(figure.isPlate ? ResourceKind.plate : ResourceKind.figure,
          figure.id.value)
    ]);
    if (!context.mounted) return;
    // Its users keep working without it (a placeholder figure, a paper base).
    if (await confirmByParent(context,
        action: l10n.deleteFigureQuestion,
        detail: usedInText(l10n, [for (final u in uses) useName(l10n, u)]))) {
      // The automatic plate follows: one cut-out fewer painted out.
      await deleter.delete(figure);
    }
  }

  /// The figure's sheet: its fields and tags (no parent gate: organising).
  Future<void> _figureSheet(BuildContext context, WidgetRef ref, Figure figure,
      _Contents contents) async {
    final DrawingLibrary library = ref.read(drawingLibraryProvider);
    // Read once, not at every rebuild of the sheet (the keyboard resizes it); the sheet handles a
    // failed read.
    final metadata = library.figureMetadata(figure.id);
    // The scan record, for the undo back to the values before the AI.
    final analysis = library.analysis(figure.drawing);
    // The parts record, for the parts' undo (plan figure-parts).
    final parts = library.partsRecord(figure.id);
    final analyzer = ref.read(drawingAnalyzerProvider);
    // The sheet listens from its first build on; an error before that is not unhandled.
    metadata.ignore();
    analysis.ignore();
    parts.ignore();
    // Full height with a close button; its own messenger, so the sheet's snack bars (a removed
    // part's "Undo", a failed write) show above it (plan exploration-fixes, U18 and U25).
    await showFullSheet<void>(
      context,
      closeKey: 'figureSheetClose',
      messenger: true,
      builder: (context) => SafeArea(
        child: FigureSheet(
          figure: figure,
          suggestions: contents.tags,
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
              await library.updateFigure(figure.id, orientation: orientation);
            } on ArgumentError {
              // Deleted meanwhile: nothing to change.
            }
          },
          onDescription: (description) =>
              library.setFigureDescription(figure.id, description),
          metadata: metadata,
          analysis: analysis,
          parts: parts,
          usedIn: contents.uses[figure.id.value] ?? const [],
          onFindParts: () async => (await findPartsWithAi(context,
              figures: [figure],
              analyzer: analyzer,
              library: library))[figure.id],
        ),
      ),
    );
  }
}
