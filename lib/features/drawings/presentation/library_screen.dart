// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/widgets/parent_gate.dart';
import '../domain/drawing.dart';
import '../domain/drawing_library.dart';
import '../domain/figure.dart';
import '../domain/ids.dart';
import '../domain/scenery_layout.dart';
import '../domain/stage_layout.dart';
import 'backdrop_composer_screen.dart';
import 'drawing_thumbnail.dart';
import 'drawings_providers.dart';
import 'figure_sprite.dart';
import 'review_screen.dart';

/// Opens a show on the stage with [backdrop] (wired by the app: the stories module plays it).
typedef TryOnStage = void Function(
    BuildContext context, StageBackdrop backdrop);

/// The family's library: tabs for the scanned drawings, the cut-out figures and the backdrops
/// (whole drawings, actor-free drawings, composed layouts). Deleting is behind the parent gate.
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
  List<SceneryLayout> layouts,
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
        figures: await _library.figures(),
        layouts: await _library.layouts(),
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
        contents.figures.any((f) => f.drawing == drawing.id && f.kind.isActor);
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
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
      case 'drawingReview':
        await Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => FigureReviewScreen(drawings: [drawing])));
      case 'drawingRemoveActors':
        await _removeActors(context, drawing);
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

  Future<void> _removeActors(BuildContext context, Drawing drawing) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(SnackBar(content: Text(l10n.actorsRemoving)));
    Drawing? made;
    try {
      made = await ref.read(actorFreeBackdropsProvider).forDrawing(drawing.id);
    } catch (_) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.actionFailed)));
      return;
    }
    messenger.hideCurrentSnackBar();
    if (made == null) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.actorsNone)));
    } else if (context.mounted) {
      DefaultTabController.of(context).animateTo(2);
    }
  }

  Widget _figuresTab(BuildContext context, _Contents contents) {
    final l10n = AppLocalizations.of(context);
    if (contents.figures.isEmpty) {
      return _empty(
          context, l10n.libraryNoFigures, const ValueKey('libraryNoFigures'));
    }
    return GridView.builder(
      key: const ValueKey('libraryFigures'),
      padding: const EdgeInsets.all(12),
      gridDelegate: _grid,
      itemCount: contents.figures.length,
      itemBuilder: (context, index) {
        final figure = contents.figures[index];
        return Card(
          key: ValueKey('figure-${figure.id.value}'),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: FigureSprite(figure: figure.id),
                ),
              ),
              Row(
                children: [
                  const SizedBox(width: 8),
                  Icon(_kindIcon(figure.kind), size: 24),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(figure.name ?? _kindLabel(l10n, figure.kind),
                        overflow: TextOverflow.ellipsis),
                  ),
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
                      }
                    },
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _backdropsTab(BuildContext context, _Contents contents) {
    final l10n = AppLocalizations.of(context);
    final scanned = [
      for (final d in contents.drawings)
        if (d.origin is Scanned) d
    ];
    final actorFree = {
      for (final d in contents.drawings)
        if (d.origin case WithoutActors(:final source)) source: d
    };
    final tiles = <Widget>[
      for (final layout in contents.layouts)
        _BackdropTile(
          key: ValueKey('layout-${layout.id.value}'),
          label: layout.name ?? l10n.layoutUnnamed,
          icon: Icons.dashboard_customize,
          preview: _LayoutPreview(
              layout: layout,
              figures: {for (final f in contents.figures) f.id: f}),
          onTap: () => _layoutActions(context, layout),
        ),
      for (final drawing in scanned) ...[
        if (actorFree[drawing.id] case final free?)
          _BackdropTile(
            key: ValueKey('actorFree-${drawing.id.value}'),
            label: l10n.backdropWithoutActors,
            icon: Icons.auto_fix_high,
            preview: DrawingThumbnail(drawing: free),
            onTap: widget.onTryOnStage == null
                ? null
                : () => widget.onTryOnStage!(
                    context, DrawingStageBackdrop(free.id)),
          ),
        _BackdropTile(
          key: ValueKey('wholeDrawing-${drawing.id.value}'),
          label: l10n.backdropWholeDrawing,
          icon: Icons.image,
          preview: DrawingThumbnail(drawing: drawing),
          onTap: widget.onTryOnStage == null
              ? null
              : () => widget.onTryOnStage!(
                  context, DrawingStageBackdrop(drawing.id)),
        ),
      ],
    ];
    return CustomScrollView(
      key: const ValueKey('libraryBackdrops'),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          sliver: SliverToBoxAdapter(
            child: Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                key: const ValueKey('composeBackdrop'),
                style: FilledButton.styleFrom(minimumSize: const Size(0, 64)),
                onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => const BackdropComposerScreen())),
                icon: const Icon(Icons.add, size: 32),
                label: Text(l10n.composerNew),
              ),
            ),
          ),
        ),
        if (tiles.isEmpty)
          SliverFillRemaining(
              hasScrollBody: false,
              child: _empty(context, l10n.libraryNoBackdrops,
                  const ValueKey('libraryNoBackdrops')))
        else
          SliverPadding(
            padding: const EdgeInsets.all(12),
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 280,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.3,
              ),
              itemCount: tiles.length,
              itemBuilder: (context, index) => tiles[index],
            ),
          ),
      ],
    );
  }

  Future<void> _layoutActions(
      BuildContext context, SceneryLayout layout) async {
    final l10n = AppLocalizations.of(context);
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.onTryOnStage != null)
                _actionTile(
                    context, 'layoutTry', Icons.theaters, l10n.tryOnStage),
              _actionTile(context, 'layoutEdit', Icons.edit, l10n.layoutEdit),
              _actionTile(context, 'layoutRename',
                  Icons.drive_file_rename_outline, l10n.layoutRename),
              _actionTile(
                  context, 'layoutDuplicate', Icons.copy, l10n.layoutDuplicate),
              _actionTile(
                  context, 'layoutDelete', Icons.delete_outline, l10n.delete),
            ],
          ),
        ),
      ),
    );
    if (!context.mounted) return;
    switch (action) {
      case 'layoutTry':
        widget.onTryOnStage?.call(context, LayoutStageBackdrop(layout.id));
      case 'layoutEdit':
        await Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => BackdropComposerScreen(layout: layout)));
      case 'layoutRename':
        final name = await _askName(context, layout.name ?? '');
        if (name != null) {
          await _library.saveLayout(
              id: layout.id,
              name: name,
              fill: layout.fill,
              items: layout.items);
        }
      case 'layoutDuplicate':
        await _library.saveLayout(
            name: layout.name, fill: layout.fill, items: layout.items);
      case 'layoutDelete':
        if (await confirmByParent(context, action: l10n.deleteLayoutQuestion)) {
          await _library.deleteLayout(layout.id);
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

IconData _kindIcon(FigureKind kind) => switch (kind) {
      FigureKind.character => Icons.emoji_people,
      FigureKind.prop => Icons.toys,
      FigureKind.scenery => Icons.park,
    };

String _kindLabel(AppLocalizations l10n, FigureKind kind) => switch (kind) {
      FigureKind.character => l10n.rolesActor,
      FigureKind.prop => l10n.rolesProp,
      FigureKind.scenery => l10n.rolesScenery,
    };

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

class _LayoutPreview extends StatelessWidget {
  const _LayoutPreview({required this.layout, required this.figures});

  final SceneryLayout layout;
  final Map<FigureId, Figure> figures;

  @override
  Widget build(BuildContext context) => Center(
        child: AspectRatio(
          aspectRatio: StageFrame.aspectRatio,
          child: LayoutStage(
              fill: layout.fill, items: layout.items, figures: figures),
        ),
      );
}
