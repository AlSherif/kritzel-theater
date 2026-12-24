// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/widgets/full_sheet.dart';
import '../../../../core/widgets/parent_gate.dart';
import '../../../../core/widgets/tile_label.dart';
import '../../../../core/widgets/usage_unknown.dart';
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

  /// The titles of the drawings with plates that have one (plates are named after them).
  Map<DrawingId, String> titles,
});

/// The library's Figures tab (a body without a Scaffold; the app shell hosts it): every
/// cut-out and background plate (plates first in their drawing), all together, by drawing or
/// by tag, or, once stories use figures, by story. Tapping a figure opens its sheet (name, tags,
/// where it is used; no parent gate); deleting is behind the parent gate, which names who uses
/// the figure, and the automatic plate goes only with its drawing (its tile says so behind an
/// info button). A plate without a name of its own is named after its picture ("Background of
/// Dec 18", "Background 2 of Forest"; exploration U30). "Make a story" ([onMakeStory], plan
/// prompt-screen) turns tapping into picking: the picked figures get a tick, and a bar says
/// "Make a story (n)"; background plates are not picked (they are a stage set's base). With
/// [addToStory] (the library opened from the story maker, plan story-types-b-c) the same door
/// reads "Add to my story" and adds the picked figures to that story instead.
class FiguresTab extends ConsumerWidget {
  const FiguresTab({super.key, this.onMakeStory, this.addToStory = false});

  /// Null: no "Make a story".
  final MakeStory? onMakeStory;

  /// Whether [onMakeStory] adds to the story being made ("Add to my story").
  final bool addToStory;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Watched here, in build, and handed to the body.
    final view = ref.watch(figuresViewProvider);
    final focus = ref.watch(figuresFocusProvider);
    final picked = ref.watch(_pickProvider);
    final usage = ref.watch(resourceUsageProvider);
    return LibraryLoader<_Contents>(
      alsoOn: usage.changes,
      load: (library) async {
        final figures = platesFirst(await library.figures(withPlates: true));
        return (
          drawings: await library.drawings(),
          figures: figures,
          tags: await library.allTags(),
          uses: await _uses(usage),
          titles: await _titles(library, {
            for (final f in figures)
              if (f.isPlate) f.drawing,
          }),
        );
      },
      builder: (context, contents) =>
          _body(context, ref, view, focus, contents, picked),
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

  Widget _body(BuildContext context, WidgetRef ref, LibraryView view,
      DrawingId? focus, _Contents contents, List<FigureId>? picked) {
    final l10n = AppLocalizations.of(context);
    if (contents.figures.isEmpty) {
      return libraryEmpty(
          context, l10n.libraryNoFigures, const ValueKey('libraryNoFigures'));
    }
    final plateNames = plateNamesOf(
        context, contents.figures, contents.drawings, contents.titles);
    // Only figures still listed count (one may be deleted while picking).
    final listed = {for (final f in contents.figures) f.id};
    final picking = picked?.where(listed.contains).toList();
    Widget tile(Figure figure) => _figureTile(
        context, ref, figure, contents, plateNames[figure.id], picking);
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
                child: Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    LibraryViewChooser(
                        tab: 'figures',
                        provider: figuresViewProvider,
                        byStory: byStory),
                    if (onMakeStory != null && picking == null)
                      OutlinedButton.icon(
                        key: const ValueKey('figuresPickForStory'),
                        style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 48)),
                        onPressed: () =>
                            ref.read(_pickProvider.notifier).start(),
                        icon: const Icon(Icons.auto_stories),
                        label: Text(addToStory
                            ? l10n.tripAddToStory
                            : l10n.figuresPickForStory),
                      ),
                  ],
                ),
              ),
            ),
            if (picking != null)
              PinnedHeaderSliver(child: _pickBar(context, ref, picking)),
            if (focusNothing) libraryFocusNothing(context),
            ...sections,
          ],
        ));
  }

  /// The picking bar: what to do, "Make a story (n)" and leaving the picking.
  Widget _pickBar(BuildContext context, WidgetRef ref, List<FigureId> picked) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Material(
      key: const ValueKey('figuresPickBar'),
      color: colors.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        child: Row(children: [
          Expanded(
            child: Text(l10n.figuresPickHint,
                style: TextStyle(color: colors.onSecondaryContainer)),
          ),
          const SizedBox(width: 8),
          // A longer label ("Add to my story (n)") wraps instead of overflowing a phone.
          Flexible(
            child: FilledButton.icon(
              key: const ValueKey('figuresMakeStory'),
              style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
              onPressed: picked.isEmpty
                  ? null
                  : () {
                      ref.read(_pickProvider.notifier).stop();
                      onMakeStory?.call(context, figures: picked);
                    },
              icon: Icon(addToStory ? Icons.playlist_add : Icons.auto_stories),
              label: Text(
                  addToStory
                      ? l10n.tripAddFigures(picked.length)
                      : l10n.figuresMakeStory(picked.length),
                  textAlign: TextAlign.center),
            ),
          ),
          IconButton(
            key: const ValueKey('figuresPickCancel'),
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            tooltip: l10n.cancel,
            icon: const Icon(Icons.close),
            onPressed: () => ref.read(_pickProvider.notifier).stop(),
          ),
        ]),
      ),
    );
  }

  /// The drawing a figure was cut out of, if it is listed.
  Drawing? _drawingOf(Figure figure, _Contents contents) {
    for (final d in contents.drawings) {
      if (d.id == figure.drawing) return d;
    }
    return null;
  }

  Widget _figureTile(BuildContext context, WidgetRef ref, Figure figure,
      _Contents contents, String? plateName, List<FigureId>? picking) {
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
            ? () => _figureSheet(context, ref, figure, contents)
            : figure.isPlate
                ? null
                : () => ref.read(_pickProvider.notifier).toggle(figure.id),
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

  Future<void> _delete(
      BuildContext context, WidgetRef ref, Figure figure) async {
    final l10n = AppLocalizations.of(context);
    // Read before waiting: the tab may be gone once the gate is passed.
    final deleter = ref.read(figureDeleterProvider);
    final List<ResourceUse> uses;
    try {
      uses = await usesOfAll(
          ref.read(resourceUsageProvider),
          [
            ResourceRef(
                figure.isPlate ? ResourceKind.plate : ResourceKind.figure,
                figure.id.value)
          ],
          failOnUnknown: true);
    } on UsageUnknown {
      // Not deleted without knowing who uses it (review D6).
      if (context.mounted) showUsageUnknown(context);
      return;
    }
    if (!context.mounted) return;
    // Its users keep working without it (a placeholder figure, a paper base).
    if (await confirmByParent(context,
        action: l10n.deleteFigureQuestion,
        detail: usedInText(l10n, [for (final u in uses) useName(l10n, u)]))) {
      // The automatic plate follows: one cut-out fewer painted out.
      await deleter.delete(figure);
    }
  }

  /// The figure's sheet ([openFigureSheet]).
  Future<void> _figureSheet(BuildContext context, WidgetRef ref, Figure figure,
          _Contents contents) =>
      openFigureSheet(context, ref.read, figure,
          suggestions: contents.tags,
          usedIn: contents.uses[figure.id.value] ?? const []);
}

/// Opens the sheet of the figure [id] (plan language-check: "Rename the figure" from the
/// language check's fixes, the same sheet the Figures tab opens, with its tags and where it is
/// used); nothing when it is gone.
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

/// The figure's sheet: its fields and tags (no parent gate: organising), with the library's
/// tags as [suggestions] and who uses it ([usedIn]).
Future<void> openFigureSheet(BuildContext context,
    T Function<T>(ProviderListenable<T>) read, Figure figure,
    {required List<TagCount> suggestions,
    List<ResourceUse> usedIn = const []}) async {
  final DrawingLibrary library = read(drawingLibraryProvider);
  // Read once, not at every rebuild of the sheet (the keyboard resizes it); the sheet handles a
  // failed read.
  final metadata = library.figureMetadata(figure.id);
  // The scan record, for the undo back to the values before the AI.
  final analysis = library.analysis(figure.drawing);
  // The parts record, for the parts' undo (plan figure-parts).
  final parts = library.partsRecord(figure.id);
  // The assessment record, for the undo after "Ask the AI again" (plan ask-the-ai-again).
  final assessment = library.assessmentRecord(figure.id);
  final analyzer = read(drawingAnalyzerProvider);
  // The sheet listens from its first build on; an error before that is not unhandled.
  metadata.ignore();
  analysis.ignore();
  parts.ignore();
  assessment.ignore();
  // Full height with a close button; its own messenger, so the sheet's snack bars (a removed
  // part's "Undo", a failed write) show above it (plan exploration-fixes, U18 and U25).
  await showFullSheet<void>(
    context,
    closeKey: 'figureSheetClose',
    messenger: true,
    builder: (context) => SafeArea(
      child: FigureSheet(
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
        usedIn: usedIn,
        assessment: assessment,
        onFindParts: () async => (await findPartsWithAi(context,
            figures: [figure],
            analyzer: analyzer,
            library: library))[figure.id],
        onAskAgain: () async => (await askAgainWithAi(context,
            figures: [figure],
            analyzer: analyzer,
            library: library))[figure.id],
      ),
    ),
  );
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
