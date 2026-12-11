// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/widgets/parent_gate.dart';
import '../domain/stage_set.dart';
import '../domain/stage_set_flats.dart';
import '../domain/stage_set_library.dart';
import '../domain/stage_set_tags.dart';
import 'stage_set_canvas.dart';
import 'stage_set_editor_screen.dart';
import 'stories_providers.dart';

/// Plays a show with a stage set (wired by the app: the try-on-stage screen).
typedef TryStageSet = void Function(BuildContext context, StageSetId stageSet);

/// The Stage sets tab's view, kept while the app runs.
final stageSetsViewProvider =
    NotifierProvider<LibraryViewNotifier, LibraryView>(LibraryViewNotifier.new);

typedef _Contents = ({
  List<StageSet> stageSets,
  List<Drawing> drawings,
  Map<FigureId, Figure> figures,
  List<StageSetTagCount> tags,
});

const _grid = SliverGridDelegateWithMaxCrossAxisExtent(
  maxCrossAxisExtent: 280,
  mainAxisSpacing: 12,
  crossAxisSpacing: 12,
  childAspectRatio: 1.3,
);

/// The library's stage sets (a tab body without a Scaffold; the app shell hosts it, ADR-0015):
/// "New stage set" and the stage sets, all together, by the drawing of their background plate
/// or by tag. A stage set's sheet edits its tags and offers try on stage, edit, duplicate and
/// edit, rename and delete (behind the parent gate).
class StageSetsTab extends ConsumerStatefulWidget {
  const StageSetsTab({super.key, this.onTry});

  /// Null: no "try on stage" action.
  final TryStageSet? onTry;

  @override
  ConsumerState<StageSetsTab> createState() => _StageSetsTabState();
}

class _StageSetsTabState extends ConsumerState<StageSetsTab>
    with AutomaticKeepAliveClientMixin {
  late final StageSetLibrary _stageSets = ref.read(stageSetLibraryProvider);
  late final DrawingLibrary _library = ref.read(drawingLibraryProvider);
  final _subscriptions = <StreamSubscription<void>>[];
  var _generation = 0;
  _Contents? _contents;
  var _failed = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    // Reloads after a change of stage sets and of figures (tiles show their sprites).
    _subscriptions
      ..add(_stageSets.changes.listen((_) => _reload()))
      ..add(_library.changes.listen((_) => _reload()));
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
    try {
      final contents = (
        stageSets: await _stageSets.stageSets(),
        drawings: await _library.drawings(),
        figures: {
          for (final f in await _library.figures(withPlates: true)) f.id: f
        },
        tags: await _stageSets.allTags(),
      );
      if (!mounted || generation != _generation) return;
      setState(() => _contents = contents);
    } catch (_) {
      // A failed reload keeps the contents shown before.
      if (!mounted || generation != _generation) return;
      setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final view = ref.watch(stageSetsViewProvider);
    final contents = _contents;
    if (contents == null) {
      return _failed
          ? const SizedBox.shrink()
          : const Center(child: CircularProgressIndicator());
    }
    return _body(context, view, contents);
  }

  /// The drawing of [set]'s first screen's plate; null on paper (or a plate that is gone).
  DrawingId? _drawingOf(StageSet set, _Contents contents) =>
      switch (set.screens.first.base) {
        PlateScreenBase(:final plate) =>
          contents.figures[FigureId(plate.id)]?.drawing,
        PaperScreenBase() => null,
      };

  Widget _body(BuildContext context, LibraryView view, _Contents contents) {
    final l10n = AppLocalizations.of(context);
    final byId = {for (final d in contents.drawings) d.id: d};
    Widget tile(StageSet set) => _StageSetTile(
          key: ValueKey('stageSet-${set.id.value}'),
          stageSet: set,
          figures: contents.figures,
          label: set.title ?? l10n.stageSetUnnamed,
          onTap: () => _actions(context, set, contents),
        );
    Widget empty() => libraryEmpty(
        context, l10n.stageSetNone, const ValueKey('libraryNoStageSets'));
    final List<Widget> body;
    if (contents.stageSets.isEmpty) {
      body = [SliverFillRemaining(hasScrollBody: false, child: empty())];
    } else {
      switch (view) {
        case LibraryView.all:
          body = [
            SliverPadding(
              padding: const EdgeInsets.all(12),
              sliver: SliverGrid.builder(
                gridDelegate: _grid,
                itemCount: contents.stageSets.length,
                itemBuilder: (context, index) =>
                    tile(contents.stageSets[index]),
              ),
            ),
          ];
        case LibraryView.byDrawing:
          final sections = groupByDrawing<DrawingId, StageSet>(
            [
              for (final d in scannedDrawings(contents.drawings)) d.id,
            ],
            contents.stageSets,
            (set) => _drawingOf(set, contents),
          );
          body = [
            for (final (:key, :items) in sections)
              ...librarySection(
                  'stageSetSection-${key?.value ?? 'paper'}',
                  key == null || byId[key] == null
                      ? libraryLabelHeader(
                          context, Icons.crop_landscape, l10n.libraryEmptyPaper)
                      : libraryDrawingHeader(context, byId[key]!),
                  [for (final set in items) tile(set)],
                  _grid),
          ];
        case LibraryView.byTag:
          final sections = groupByTag(contents.stageSets, (s) => s.tags);
          body = [
            for (final (:key, :items) in sections)
              ...librarySection(
                  key == null
                      ? 'stageSetSection-noTag'
                      : 'stageSetSection-tag-$key',
                  libraryLabelHeader(
                      context,
                      key == null ? Icons.label_off : Icons.sell,
                      key ?? l10n.libraryNoTag),
                  [for (final set in items) tile(set)],
                  _grid),
          ];
      }
    }
    return CustomScrollView(
      key: const ValueKey('libraryStageSets'),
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
                  key: const ValueKey('newStageSet'),
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 64)),
                  onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                          builder: (_) => const StageSetEditorScreen())),
                  icon: const Icon(Icons.add, size: 32),
                  label: Text(l10n.stageSetNew),
                ),
                LibraryViewChooser(
                    tab: 'stageSets', provider: stageSetsViewProvider),
              ],
            ),
          ),
        ),
        ...body,
      ],
    );
  }

  Future<void> _actions(
      BuildContext context, StageSet set, _Contents contents) async {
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
                    key: const ValueKey('stageSetTags'),
                    tags: set.tags,
                    suggestions: contents.tags,
                    onChanged: (tags) async =>
                        (await _stageSets.setTags(set.id, tags)).tags,
                  ),
                ),
                if (widget.onTry != null)
                  libraryActionTile(
                      context, 'stageSetTry', Icons.theaters, l10n.tryOnStage),
                libraryActionTile(
                    context, 'stageSetEdit', Icons.edit, l10n.layoutEdit),
                libraryActionTile(context, 'stageSetDuplicate', Icons.copy,
                    l10n.layoutDuplicate),
                libraryActionTile(context, 'stageSetRename',
                    Icons.drive_file_rename_outline, l10n.layoutRename),
                libraryActionTile(context, 'stageSetDelete',
                    Icons.delete_outline, l10n.delete),
              ],
            ),
          ),
        ),
      ),
    );
    if (!context.mounted) return;
    switch (action) {
      case 'stageSetTry':
        widget.onTry?.call(context, set.id);
      case 'stageSetEdit':
        await Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => StageSetEditorScreen(stageSet: set)));
      case 'stageSetDuplicate':
        await Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => StageSetEditorScreen(stageSet: set, copy: true)));
      case 'stageSetRename':
        final title = await askLibraryName(context, set.title ?? '',
            label: l10n.stageSetTitle, maxLength: StageSetLimits.maxNameLength);
        if (title != null) {
          // Re-read: the stage set may have changed while the dialog was open.
          final current = await _stageSets.stageSet(set.id);
          if (current != null) {
            await _stageSets.save(current.withChanges(title: title));
          }
        }
      case 'stageSetDelete':
        if (await confirmByParent(context,
            action: l10n.deleteStageSetQuestion)) {
          await _stageSets.delete(set.id);
        }
    }
  }
}

/// A stage set's tile: its first screen's stored flat image, or its live look before one exists.
class _StageSetTile extends ConsumerStatefulWidget {
  const _StageSetTile({
    super.key,
    required this.stageSet,
    required this.figures,
    required this.label,
    required this.onTap,
  });

  final StageSet stageSet;
  final Map<FigureId, Figure> figures;
  final String label;
  final VoidCallback onTap;

  @override
  ConsumerState<_StageSetTile> createState() => _StageSetTileState();
}

class _StageSetTileState extends ConsumerState<_StageSetTile> {
  Future<Uint8List?>? _flat;

  @override
  void initState() {
    super.initState();
    _flat = _read();
  }

  @override
  void didUpdateWidget(_StageSetTile old) {
    super.didUpdateWidget(old);
    if (!identical(old.stageSet, widget.stageSet)) _flat = _read();
  }

  Future<Uint8List?> _read() async {
    final library = ref.read(stageSetLibraryProvider);
    final screen = widget.stageSet.screens.first;
    final id = await library.flatId(widget.stageSet.id, screen.id,
        FlatSlot.screen, recipeJson(screenRecipe(screen)));
    return id == null ? null : library.flatBytes(id);
  }

  @override
  Widget build(BuildContext context) {
    final live = Center(
      child: AspectRatio(
        aspectRatio: StageFrame.aspectRatio,
        child: StageSetCanvas(
            screen: widget.stageSet.screens.first, figures: widget.figures),
      ),
    );
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.onTap,
        child: Column(
          children: [
            Expanded(
              child: FutureBuilder<Uint8List?>(
                future: _flat,
                builder: (context, snapshot) => switch (snapshot.data) {
                  final bytes? => Image.memory(bytes,
                      fit: BoxFit.contain,
                      gaplessPlayback: true,
                      errorBuilder: (_, __, ___) => live),
                  null => live,
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  const Icon(Icons.landscape),
                  const SizedBox(width: 6),
                  Expanded(
                      child:
                          Text(widget.label, overflow: TextOverflow.ellipsis)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
