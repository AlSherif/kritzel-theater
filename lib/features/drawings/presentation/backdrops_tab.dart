// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/widgets/parent_gate.dart';
import '../domain/drawing.dart';
import '../domain/figure.dart';
import '../domain/ids.dart';
import '../domain/saved_backdrop.dart';
import '../domain/stage_layout.dart';
import '../domain/tags.dart';
import 'backdrop_composer_screen.dart';
import 'drawing_thumbnail.dart';
import 'drawings_providers.dart';
import 'library_widgets.dart';
import 'tag_editor.dart';

typedef _Contents = ({
  List<Drawing> drawings,
  List<Figure> figures,
  List<SavedBackdrop> backdrops,
  List<TagCount> tags,
});

const _backdropGrid = SliverGridDelegateWithMaxCrossAxisExtent(
  maxCrossAxisExtent: 280,
  mainAxisSpacing: 12,
  crossAxisSpacing: 12,
  childAspectRatio: 1.3,
);

/// The library's backdrops (a tab body without a Scaffold; the app shell hosts it as the Stage
/// sets tab until stage sets replace it): "New backdrop", the saved backdrops (ADR-0013) and
/// each scanned drawing as a whole, all together, by drawing or by tag. A saved backdrop's
/// sheet edits its tags (no parent gate) and offers try on stage, edit, duplicate, rename and
/// delete (behind the parent gate).
class BackdropsTab extends ConsumerWidget {
  const BackdropsTab({super.key, this.onTryOnStage});

  /// Null: no "try on stage" actions.
  final TryOnStage? onTryOnStage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Watched here, in build, and handed to the body.
    final view = ref.watch(backdropsViewProvider);
    return LibraryLoader<_Contents>(
      load: (library) async => (
        drawings: await library.drawings(),
        figures: await library.figures(withPlates: true),
        backdrops: await library.backdrops(),
        tags: await library.allTags(),
      ),
      builder: (context, contents) => _body(context, ref, view, contents),
    );
  }

  Widget _body(BuildContext context, WidgetRef ref, LibraryView view,
      _Contents contents) {
    final l10n = AppLocalizations.of(context);
    final scanned = scannedDrawings(contents.drawings);
    final byId = {for (final d in contents.drawings) d.id: d};
    final figures = {for (final f in contents.figures) f.id: f};
    Widget savedTile(SavedBackdrop backdrop) => _BackdropTile(
          key: ValueKey('backdrop-${backdrop.id.value}'),
          label: backdrop.name ?? l10n.layoutUnnamed,
          icon: Icons.dashboard_customize,
          preview: _BackdropPreview(
              backdrop: backdrop, drawings: byId, figures: figures),
          onTap: () => _backdropActions(context, ref, backdrop, contents),
        );
    Widget wholeTile(Drawing drawing) => _BackdropTile(
          key: ValueKey('wholeDrawing-${drawing.id.value}'),
          label: l10n.backdropWholeDrawing,
          icon: Icons.image,
          preview: DrawingThumbnail(drawing: drawing),
          onTap: onTryOnStage == null
              ? null
              : () => onTryOnStage!(context, DrawingStageBackdrop(drawing.id)),
        );
    Widget tile(Object entry) => switch (entry) {
          final SavedBackdrop backdrop => savedTile(backdrop),
          final Drawing drawing => wholeTile(drawing),
          _ => throw ArgumentError.value(entry),
        };
    Widget empty(String text, String key) =>
        libraryEmpty(context, text, ValueKey(key));
    final List<Widget> body;
    switch (view) {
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
            ...librarySection(
                'backdropSection-${key?.value ?? 'paper'}',
                key == null
                    ? libraryLabelHeader(
                        context, Icons.crop_landscape, l10n.libraryEmptyPaper)
                    : libraryDrawingHeader(context, byId[key]!),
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
            ...librarySection(
                key == null
                    ? 'backdropSection-noTag'
                    : 'backdropSection-tag-$key',
                libraryLabelHeader(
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
                LibraryViewChooser(
                    tab: 'backdrops', provider: backdropsViewProvider),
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
            libraryActionTile(context, 'newBackdropPaper', Icons.crop_landscape,
                l10n.newBackdropPaper),
            if (scanned.isNotEmpty)
              libraryActionTile(context, 'newBackdropFromDrawing', Icons.image,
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
                    gridDelegate: libraryGrid,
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

  Future<void> _backdropActions(BuildContext context, WidgetRef ref,
      SavedBackdrop backdrop, _Contents contents) async {
    final l10n = AppLocalizations.of(context);
    // Read before waiting: the tab may be gone once the sheet closes.
    final library = ref.read(drawingLibraryProvider);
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
                        (await library.setBackdropTags(backdrop.id, tags)).tags,
                  ),
                ),
                if (onTryOnStage != null)
                  libraryActionTile(
                      context, 'backdropTry', Icons.theaters, l10n.tryOnStage),
                libraryActionTile(
                    context, 'backdropEdit', Icons.edit, l10n.layoutEdit),
                libraryActionTile(context, 'backdropDuplicate', Icons.copy,
                    l10n.layoutDuplicate),
                libraryActionTile(context, 'backdropRename',
                    Icons.drive_file_rename_outline, l10n.layoutRename),
                libraryActionTile(context, 'backdropDelete',
                    Icons.delete_outline, l10n.delete),
              ],
            ),
          ),
        ),
      ),
    );
    if (!context.mounted) return;
    switch (action) {
      case 'backdropTry':
        onTryOnStage?.call(context, SavedStageBackdrop(backdrop.id));
      case 'backdropEdit':
        await Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => BackdropComposerScreen(backdrop: backdrop)));
      case 'backdropDuplicate':
        await Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) =>
                BackdropComposerScreen(backdrop: backdrop, copy: true)));
      case 'backdropRename':
        final name = await askLibraryName(context, backdrop.name ?? '');
        if (name != null) await library.renameBackdrop(backdrop.id, name);
      case 'backdropDelete':
        if (await confirmByParent(context, action: l10n.deleteLayoutQuestion)) {
          await library.deleteBackdrop(backdrop.id);
        }
    }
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
