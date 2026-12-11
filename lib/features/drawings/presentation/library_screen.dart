// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/widgets/parent_gate.dart';
import '../domain/background_plates.dart';
import '../domain/drawing.dart';
import '../domain/drawing_library.dart';
import '../domain/figure.dart';
import '../domain/ids.dart';
import '../domain/metadata.dart';
import '../domain/saved_backdrop.dart';
import '../domain/stage_layout.dart';
import '../domain/tags.dart';
import 'backdrop_composer_screen.dart';
import 'drawing_thumbnail.dart';
import 'drawings_providers.dart';
import 'figure_sheet.dart';
import 'figure_sprite.dart';
import 'review_controller.dart' show ReviewMode;
import 'review_screen.dart';
import 'role_tiles.dart';
import 'tag_editor.dart';

/// Opens a show on the stage with [backdrop] (wired by the app: the stories module plays it).
typedef TryOnStage = void Function(
    BuildContext context, StageBackdrop backdrop);

/// How the Figures or the Backdrops tab lists its items: all in one grid, grouped by source
/// drawing, or grouped by the family's tags. A view, not storage.
enum LibraryView { all, byDrawing, byTag }

/// The chosen view of one tab, kept while the app runs.
class LibraryViewNotifier extends Notifier<LibraryView> {
  @override
  LibraryView build() => LibraryView.all;

  void choose(LibraryView view) => state = view;
}

/// The Figures tab's view.
final figuresViewProvider =
    NotifierProvider<LibraryViewNotifier, LibraryView>(LibraryViewNotifier.new);

/// The Backdrops tab's view.
final backdropsViewProvider =
    NotifierProvider<LibraryViewNotifier, LibraryView>(LibraryViewNotifier.new);

/// The family's library: tabs for the scanned drawings, the cut-out figures and the backdrops
/// (saved backdrops, whole drawings; ADR-0013). Figures and backdrops are listed all together,
/// by drawing or by tag; tapping a figure opens its sheet (name, tags). Deleting is behind the
/// parent gate; editing tags isn't.
class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key, this.onTryOnStage});

  /// Null: no "try on stage" actions.
  final TryOnStage? onTryOnStage;

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

typedef _Contents = ({
  List<Drawing> drawings,
  List<Figure> figures,
  List<SavedBackdrop> backdrops,
  List<TagCount> tags,
});

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  late final DrawingLibrary _library = ref.read(drawingLibraryProvider);
  late Future<_Contents> _contents = _load();
  StreamSubscription<void>? _changes;

  @override
  void initState() {
    super.initState();
    _changes = _library.changes.listen((_) {
      if (!mounted) return;
      final contents = _load();
      setState(() {
        _contents = contents;
      });
    });
  }

  @override
  void dispose() {
    _changes?.cancel();
    super.dispose();
  }

  Future<_Contents> _load() async => (
        drawings: await _library.drawings(),
        figures: platesFirst(await _library.figures(withPlates: true)),
        backdrops: await _library.backdrops(),
        tags: await _library.allTags(),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.myDrawings),
          bottom: TabBar(tabs: [
            Tab(
                key: const ValueKey('libraryTab-drawings'),
                icon: const Icon(Icons.photo_library),
                text: l10n.libraryDrawings),
            Tab(
                key: const ValueKey('libraryTab-figures'),
                icon: const Icon(Icons.emoji_people),
                text: l10n.libraryFigures),
            Tab(
                key: const ValueKey('libraryTab-backdrops'),
                icon: const Icon(Icons.landscape),
                text: l10n.libraryBackdrops),
          ]),
        ),
        body: SafeArea(
          child: FutureBuilder<_Contents>(
            future: _contents,
            builder: (context, snapshot) {
              final contents = snapshot.data;
              if (contents == null) {
                return snapshot.hasError
                    ? const SizedBox.shrink()
                    : const Center(child: CircularProgressIndicator());
              }
              return TabBarView(children: [
                _drawingsTab(context, contents),
                _figuresTab(context, contents),
                _backdropsTab(context, contents),
              ]);
            },
          ),
        ),
      ),
    );
  }

  Widget _empty(BuildContext context, String text, Key key) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(text,
              key: key,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium),
        ),
      );

  static const _grid = SliverGridDelegateWithMaxCrossAxisExtent(
    maxCrossAxisExtent: 220,
    mainAxisSpacing: 12,
    crossAxisSpacing: 12,
  );

  Widget _drawingsTab(BuildContext context, _Contents contents) {
    final l10n = AppLocalizations.of(context);
    final scanned = [
      for (final d in contents.drawings)
        if (d.origin is Scanned) d
    ];
    if (scanned.isEmpty) {
      return _empty(
          context, l10n.myDrawingsEmpty, const ValueKey('myDrawingsEmpty'));
    }
    return GridView.builder(
      key: const ValueKey('myDrawingsGrid'),
      padding: const EdgeInsets.all(12),
      gridDelegate: _grid,
      itemCount: scanned.length,
      itemBuilder: (context, index) => InkWell(
        key: ValueKey('openDrawing-${scanned[index].id.value}'),
        borderRadius: BorderRadius.circular(12),
        onTap: () => _drawingActions(context, scanned[index], contents),
        child: DrawingThumbnail(drawing: scanned[index]),
      ),
    );
  }

  Future<void> _drawingActions(
      BuildContext context, Drawing drawing, _Contents contents) async {
    final l10n = AppLocalizations.of(context);
    final hasActors =
        contents.figures.any((f) => f.drawing == drawing.id && f.role.isActor);
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _actionTile(context, 'drawingCutMore', Icons.library_add,
                  l10n.drawingCutMore),
              _actionTile(context, 'drawingReview', Icons.content_cut,
                  l10n.drawingReview),
              if (hasActors)
                _actionTile(context, 'drawingRemoveActors', Icons.auto_fix_high,
                    l10n.drawingRemoveActors),
              if (widget.onTryOnStage != null) ...[
                _actionTile(context, 'drawingTryOnStage', Icons.theaters,
                    l10n.tryOnStage),
                if (hasActors)
                  _actionTile(context, 'drawingOpenAsScene', Icons.slideshow,
                      l10n.drawingOpenAsScene),
              ],
              _actionTile(context, 'drawingDelete', Icons.delete_outline,
                  l10n.drawingDelete),
            ],
          ),
        ),
      ),
    );
    if (!context.mounted) return;
    switch (action) {
      case 'drawingCutMore':
        await Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => FigureReviewScreen(
                drawings: [drawing], mode: ReviewMode.more)));
      case 'drawingReview':
        await Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => FigureReviewScreen(drawings: [drawing])));
      case 'drawingRemoveActors':
        await Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) =>
                BackdropComposerScreen(base: DrawingBase(drawing.id))));
      case 'drawingTryOnStage':
        widget.onTryOnStage?.call(context, DrawingStageBackdrop(drawing.id));
      case 'drawingOpenAsScene':
        widget.onTryOnStage?.call(context, OriginalSetupBackdrop(drawing.id));
      case 'drawingDelete':
        if (await confirmByParent(context,
            action: l10n.deleteDrawingQuestion)) {
          await _library.deleteDrawing(drawing.id);
        }
    }
  }

  Widget _actionTile(
          BuildContext context, String key, IconData icon, String label) =>
      ListTile(
        key: ValueKey(key),
        minTileHeight: 64,
        leading: Icon(icon, size: 32),
        title: Text(label, style: Theme.of(context).textTheme.titleMedium),
        onTap: () => Navigator.of(context).pop(key),
      );

  /// The scanned drawings, newest first (flat images and actor-free versions aren't listed).
  List<Drawing> _scanned(_Contents contents) => [
        for (final d in contents.drawings)
          if (d.origin is Scanned) d
      ];

  /// The "All | By drawing | By tag" control of a tab.
  Widget _viewChooser(BuildContext context, String tab,
      NotifierProvider<LibraryViewNotifier, LibraryView> provider) {
    final l10n = AppLocalizations.of(context);
    ButtonSegment<LibraryView> segment(
            LibraryView view, String name, IconData icon, String label) =>
        ButtonSegment(
          value: view,
          icon: Icon(icon),
          label: Text(label, key: ValueKey('libraryView-$tab-$name')),
        );
    return SegmentedButton<LibraryView>(
      key: ValueKey('libraryView-$tab'),
      style: SegmentedButton.styleFrom(minimumSize: const Size(0, 48)),
      showSelectedIcon: false,
      segments: [
        segment(LibraryView.all, 'all', Icons.apps, l10n.libraryViewAll),
        segment(LibraryView.byDrawing, 'drawing', Icons.photo_library,
            l10n.libraryViewByDrawing),
        segment(LibraryView.byTag, 'tag', Icons.sell, l10n.libraryViewByTag),
      ],
      selected: {ref.watch(provider)},
      onSelectionChanged: (views) =>
          ref.read(provider.notifier).choose(views.single),
    );
  }

  /// A section's header: a drawing's thumbnail and date.
  Widget _drawingHeader(BuildContext context, Drawing drawing) {
    final l10n = AppLocalizations.of(context);
    final date = MaterialLocalizations.of(context)
        .formatMediumDate(drawing.createdAt.toLocal());
    return Row(
      children: [
        SizedBox.square(
            dimension: 56, child: DrawingThumbnail(drawing: drawing)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(l10n.libraryDrawingFrom(date),
              style: Theme.of(context).textTheme.titleMedium),
        ),
      ],
    );
  }

  /// A section's header: an icon and a label.
  Widget _labelHeader(BuildContext context, IconData icon, String label) => Row(
        children: [
          Icon(icon, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Text(label, style: Theme.of(context).textTheme.titleMedium),
          ),
        ],
      );

  /// A headed grid: [header] (keyed [id]) above [tiles] (keyed `<id>-items`).
  List<Widget> _section(String id, Widget header, List<Widget> tiles,
          SliverGridDelegate grid) =>
      [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 0),
          sliver: SliverToBoxAdapter(
              child: KeyedSubtree(key: ValueKey(id), child: header)),
        ),
        SliverPadding(
          key: ValueKey('$id-items'),
          padding: const EdgeInsets.all(12),
          sliver: SliverGrid.builder(
            gridDelegate: grid,
            itemCount: tiles.length,
            itemBuilder: (context, index) => tiles[index],
          ),
        ),
      ];

  Widget _figuresTab(BuildContext context, _Contents contents) {
    final l10n = AppLocalizations.of(context);
    if (contents.figures.isEmpty) {
      return _empty(
          context, l10n.libraryNoFigures, const ValueKey('libraryNoFigures'));
    }
    List<Widget> tiles(List<Figure> figures) => [
          for (final figure in figures) _figureTile(context, figure, contents),
        ];
    final sections = switch (ref.watch(figuresViewProvider)) {
      LibraryView.all => [
          SliverPadding(
            padding: const EdgeInsets.all(12),
            sliver: SliverGrid.builder(
              gridDelegate: _grid,
              itemCount: contents.figures.length,
              itemBuilder: (context, index) =>
                  _figureTile(context, contents.figures[index], contents),
            ),
          ),
        ],
      LibraryView.byDrawing => [
          for (final (:key, :items) in groupByDrawing(_scanned(contents),
              contents.figures, (f) => _drawingOf(f, contents)))
            ..._section(
                'figureSection-${key?.id.value ?? 'other'}',
                key == null
                    ? _labelHeader(
                        context, Icons.help_outline, l10n.libraryOtherDrawing)
                    : _drawingHeader(context, key),
                tiles(items),
                _grid),
        ],
      LibraryView.byTag => [
          for (final (:key, :items)
              in groupByTag(contents.figures, (f) => f.tags))
            ..._section(
                key == null ? 'figureSection-noTag' : 'figureSection-tag-$key',
                _labelHeader(
                    context,
                    key == null ? Icons.label_off : Icons.sell,
                    key ?? l10n.libraryNoTag),
                tiles(items),
                _grid),
        ],
    };
    return CustomScrollView(
      key: const ValueKey('libraryFigures'),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          sliver: SliverToBoxAdapter(
            child: Align(
              alignment: Alignment.centerLeft,
              child: _viewChooser(context, 'figures', figuresViewProvider),
            ),
          ),
        ),
        ...sections,
      ],
    );
  }

  /// The drawing a figure was cut out of, if it is listed.
  Drawing? _drawingOf(Figure figure, _Contents contents) {
    for (final d in contents.drawings) {
      if (d.id == figure.drawing) return d;
    }
    return null;
  }

  Widget _figureTile(BuildContext context, Figure figure, _Contents contents) {
    final l10n = AppLocalizations.of(context);
    return Card(
      key: ValueKey('figure-${figure.id.value}'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _figureSheet(context, figure, contents),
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
                Icon(figure.isPlate ? Icons.wallpaper : roleIcon(figure.role),
                    size: 24),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                      figure.name ??
                          (figure.isPlate
                              ? l10n.figureBackgroundBadge
                              : roleLabel(l10n, figure.role)),
                      overflow: TextOverflow.ellipsis),
                ),
                // The automatic plate goes only with its drawing.
                if (!figure.isAutomaticPlate)
                  IconButton(
                    key: ValueKey('deleteFigure-${figure.id.value}'),
                    constraints:
                        const BoxConstraints(minWidth: 48, minHeight: 48),
                    tooltip: l10n.delete,
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      if (await confirmByParent(context,
                          action: l10n.deleteFigureQuestion)) {
                        await _library.deleteFigure(figure.id);
                        // The automatic plate shows every cut-out painted out: one fewer now.
                        if (!figure.isPlate) {
                          unawaited(ref
                              .read(backgroundPlatesProvider)
                              .refresh(figure.drawing)
                              .then((_) {}, onError: (_) {}));
                        }
                      }
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// The figure's sheet: name and tags (no parent gate: organising).
  Future<void> _figureSheet(
      BuildContext context, Figure figure, _Contents contents) async {
    // Read once, not at every rebuild of the sheet (the keyboard resizes it).
    // A failed read only means no swatches.
    final metadata = _library
        .figureMetadata(figure.id)
        .then<FigureMetadata?>((m) => m, onError: (Object _) => null);
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(
          child: FigureSheet(
            figure: figure,
            suggestions: contents.tags,
            onRename: (name) async {
              try {
                await _library.updateFigure(figure.id, name: name);
              } on ArgumentError {
                // Deleted meanwhile: nothing to rename.
              }
            },
            onTags: (tags) async =>
                (await _library.setFigureTags(figure.id, tags)).tags,
            metadata: metadata,
          ),
        ),
      ),
    );
  }

  static const _backdropGrid = SliverGridDelegateWithMaxCrossAxisExtent(
    maxCrossAxisExtent: 280,
    mainAxisSpacing: 12,
    crossAxisSpacing: 12,
    childAspectRatio: 1.3,
  );

  Widget _backdropsTab(BuildContext context, _Contents contents) {
    final l10n = AppLocalizations.of(context);
    final scanned = _scanned(contents);
    final byId = {for (final d in contents.drawings) d.id: d};
    final figures = {for (final f in contents.figures) f.id: f};
    Widget savedTile(SavedBackdrop backdrop) => _BackdropTile(
          key: ValueKey('backdrop-${backdrop.id.value}'),
          label: backdrop.name ?? l10n.layoutUnnamed,
          icon: Icons.dashboard_customize,
          preview: _BackdropPreview(
              backdrop: backdrop, drawings: byId, figures: figures),
          onTap: () => _backdropActions(context, backdrop, contents),
        );
    Widget wholeTile(Drawing drawing) => _BackdropTile(
          key: ValueKey('wholeDrawing-${drawing.id.value}'),
          label: l10n.backdropWholeDrawing,
          icon: Icons.image,
          preview: DrawingThumbnail(drawing: drawing),
          onTap: widget.onTryOnStage == null
              ? null
              : () => widget.onTryOnStage!(
                  context, DrawingStageBackdrop(drawing.id)),
        );
    Widget tile(Object entry) => switch (entry) {
          final SavedBackdrop backdrop => savedTile(backdrop),
          final Drawing drawing => wholeTile(drawing),
          _ => throw ArgumentError.value(entry),
        };
    Widget empty(String text, String key) =>
        _empty(context, text, ValueKey(key));
    final List<Widget> body;
    switch (ref.watch(backdropsViewProvider)) {
      case LibraryView.all:
        final tiles = [
          for (final backdrop in contents.backdrops) savedTile(backdrop),
          for (final drawing in scanned) wholeTile(drawing),
        ];
        body = [
          if (tiles.isEmpty)
            SliverFillRemaining(
                hasScrollBody: false,
                child: empty(l10n.libraryNoBackdrops, 'libraryNoBackdrops'))
          else
            SliverPadding(
              padding: const EdgeInsets.all(12),
              sliver: SliverGrid.builder(
                gridDelegate: _backdropGrid,
                itemCount: tiles.length,
                itemBuilder: (context, index) => tiles[index],
              ),
            ),
        ];
      case LibraryView.byDrawing:
        // A drawing's whole-drawing tile first, then the backdrops based on it; backdrops on
        // paper last.
        final sections = groupByDrawing<DrawingId, Object>(
          [for (final d in scanned) d.id],
          [...scanned, ...contents.backdrops],
          (entry) => switch (entry) {
            final Drawing drawing => drawing.id,
            SavedBackdrop(base: DrawingBase(:final drawing)) => drawing,
            _ => null,
          },
        );
        body = [
          if (sections.isEmpty)
            SliverFillRemaining(
                hasScrollBody: false,
                child: empty(l10n.libraryNoBackdrops, 'libraryNoBackdrops')),
          for (final (:key, :items) in sections)
            ..._section(
                'backdropSection-${key?.value ?? 'paper'}',
                key == null
                    ? _labelHeader(
                        context, Icons.crop_landscape, l10n.libraryEmptyPaper)
                    : _drawingHeader(context, byId[key]!),
                [for (final entry in items) tile(entry)],
                _backdropGrid),
        ];
      case LibraryView.byTag:
        // Only saved backdrops: whole drawings carry no tags.
        final sections = groupByTag(contents.backdrops, (b) => b.tags);
        body = [
          if (sections.isEmpty)
            SliverFillRemaining(
                hasScrollBody: false,
                child: empty(
                    l10n.libraryNoTaggedBackdrops, 'libraryNoSavedBackdrops')),
          for (final (:key, :items) in sections)
            ..._section(
                key == null
                    ? 'backdropSection-noTag'
                    : 'backdropSection-tag-$key',
                _labelHeader(
                    context,
                    key == null ? Icons.label_off : Icons.sell,
                    key ?? l10n.libraryNoTag),
                [for (final backdrop in items) savedTile(backdrop)],
                _backdropGrid),
        ];
    }
    return CustomScrollView(
      key: const ValueKey('libraryBackdrops'),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          sliver: SliverToBoxAdapter(
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton.icon(
                  key: const ValueKey('composeBackdrop'),
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 64)),
                  onPressed: () => _newBackdrop(context, scanned),
                  icon: const Icon(Icons.add, size: 32),
                  label: Text(l10n.composerNew),
                ),
                _viewChooser(context, 'backdrops', backdropsViewProvider),
              ],
            ),
          ),
        ),
        ...body,
      ],
    );
  }

  /// "New backdrop": empty paper, or a drawing (then: which one).
  Future<void> _newBackdrop(BuildContext context, List<Drawing> scanned) async {
    final l10n = AppLocalizations.of(context);
    final kind = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _actionTile(context, 'newBackdropPaper', Icons.crop_landscape,
                l10n.newBackdropPaper),
            if (scanned.isNotEmpty)
              _actionTile(context, 'newBackdropFromDrawing', Icons.image,
                  l10n.newBackdropFromDrawing),
          ],
        ),
      ),
    );
    if (!context.mounted || kind == null) return;
    BackdropBase? base;
    if (kind == 'newBackdropFromDrawing') {
      final drawing = await showModalBottomSheet<Drawing>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (context) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.newBackdropPickDrawing,
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                Flexible(
                  child: GridView.builder(
                    shrinkWrap: true,
                    gridDelegate: _grid,
                    itemCount: scanned.length,
                    itemBuilder: (context, index) => InkWell(
                      key: ValueKey(
                          'newBackdropDrawing-${scanned[index].id.value}'),
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => Navigator.of(context).pop(scanned[index]),
                      child: DrawingThumbnail(drawing: scanned[index]),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      if (!context.mounted || drawing == null) return;
      base = DrawingBase(drawing.id);
    }
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => BackdropComposerScreen(base: base)));
  }

  Future<void> _backdropActions(
      BuildContext context, SavedBackdrop backdrop, _Contents contents) async {
    final l10n = AppLocalizations.of(context);
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: TagEditor(
                    key: const ValueKey('backdropTags'),
                    tags: backdrop.tags,
                    suggestions: contents.tags,
                    onChanged: (tags) async =>
                        (await _library.setBackdropTags(backdrop.id, tags))
                            .tags,
                  ),
                ),
                if (widget.onTryOnStage != null)
                  _actionTile(
                      context, 'backdropTry', Icons.theaters, l10n.tryOnStage),
                _actionTile(
                    context, 'backdropEdit', Icons.edit, l10n.layoutEdit),
                _actionTile(context, 'backdropDuplicate', Icons.copy,
                    l10n.layoutDuplicate),
                _actionTile(context, 'backdropRename',
                    Icons.drive_file_rename_outline, l10n.layoutRename),
                _actionTile(context, 'backdropDelete', Icons.delete_outline,
                    l10n.delete),
              ],
            ),
          ),
        ),
      ),
    );
    if (!context.mounted) return;
    switch (action) {
      case 'backdropTry':
        widget.onTryOnStage?.call(context, SavedStageBackdrop(backdrop.id));
      case 'backdropEdit':
        await Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => BackdropComposerScreen(backdrop: backdrop)));
      case 'backdropDuplicate':
        await Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) =>
                BackdropComposerScreen(backdrop: backdrop, copy: true)));
      case 'backdropRename':
        final name = await _askName(context, backdrop.name ?? '');
        if (name != null) await _library.renameBackdrop(backdrop.id, name);
      case 'backdropDelete':
        if (await confirmByParent(context, action: l10n.deleteLayoutQuestion)) {
          await _library.deleteBackdrop(backdrop.id);
        }
    }
  }

  Future<String?> _askName(BuildContext context, String current) =>
      showDialog<String>(
          context: context, builder: (_) => _NameDialog(current: current));
}

/// Asks for a new layout name (owns its text controller, so it outlives the closing animation).
class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.current});

  final String current;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _controller = TextEditingController(text: widget.current);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.layoutRename),
      content: TextField(
        key: const ValueKey('layoutNameField'),
        controller: _controller,
        autofocus: true,
        maxLength: FigureLimits.maxNameLength,
        decoration: InputDecoration(labelText: l10n.composerName),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.cancel)),
        FilledButton(
            key: const ValueKey('layoutNameOk'),
            onPressed: () => Navigator.of(context).pop(_controller.text),
            child: Text(l10n.ok)),
      ],
    );
  }
}

class _BackdropTile extends StatelessWidget {
  const _BackdropTile({
    super.key,
    required this.label,
    required this.icon,
    required this.preview,
    this.onTap,
  });

  final String label;
  final IconData icon;
  final Widget preview;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          children: [
            Expanded(child: preview),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  Icon(icon),
                  const SizedBox(width: 6),
                  Expanded(child: Text(label, overflow: TextOverflow.ellipsis)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A saved backdrop's flat image; before it is rendered, a paper backdrop's live preview or the
/// base drawing.
class _BackdropPreview extends StatelessWidget {
  const _BackdropPreview(
      {required this.backdrop, required this.drawings, required this.figures});

  final SavedBackdrop backdrop;
  final Map<DrawingId, Drawing> drawings;
  final Map<FigureId, Figure> figures;

  @override
  Widget build(BuildContext context) {
    if (drawings[backdrop.flat] case final flat?) {
      return DrawingThumbnail(drawing: flat);
    }
    return switch (backdrop.base) {
      PaperBase(:final fill) => Center(
          child: AspectRatio(
            aspectRatio: StageFrame.aspectRatio,
            child: LayoutStage(
                fill: fill, items: backdrop.items, figures: figures),
          ),
        ),
      DrawingBase(:final drawing) => switch (drawings[drawing]) {
          final source? => DrawingThumbnail(drawing: source),
          null => const Icon(Icons.dashboard_customize, size: 48),
        },
    };
  }
}
