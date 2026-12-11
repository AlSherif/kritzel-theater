// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/widgets/parent_gate.dart';
import '../domain/drawing.dart';
import '../domain/figure.dart';
import '../domain/saved_backdrop.dart';
import '../domain/stage_layout.dart';
import 'backdrop_composer_screen.dart';
import 'drawing_thumbnail.dart';
import 'drawings_providers.dart';
import 'library_widgets.dart';
import 'review_controller.dart' show ReviewMode;
import 'review_screen.dart';
import 'scan_screen.dart';

typedef _Contents = ({List<Drawing> drawings, List<Figure> figures});

/// The library's Images tab (a body without a Scaffold; the app shell hosts it): a big "Scan a
/// drawing" tile, then the scanned drawings. Tapping a drawing opens its actions: cut more,
/// edit the cut-outs, a backdrop without actors, try it on stage or open it as a scene, and
/// delete it behind the parent gate.
class ImagesTab extends ConsumerWidget {
  const ImagesTab({super.key, this.onTryOnStage});

  /// Null: no "try on stage" actions.
  final TryOnStage? onTryOnStage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return LibraryLoader<_Contents>(
      load: (library) async => (
        drawings: await library.drawings(),
        figures: await library.figures(),
      ),
      builder: (context, contents) => _body(context, ref, contents),
    );
  }

  Widget _body(BuildContext context, WidgetRef ref, _Contents contents) {
    final l10n = AppLocalizations.of(context);
    final scanned = scannedDrawings(contents.drawings);
    return CustomScrollView(
      key: const ValueKey('libraryImages'),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.all(12),
          sliver: SliverGrid.builder(
            gridDelegate: libraryGrid,
            itemCount: scanned.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) return const _ScanTile();
              final drawing = scanned[index - 1];
              return InkWell(
                key: ValueKey('openDrawing-${drawing.id.value}'),
                borderRadius: BorderRadius.circular(12),
                onTap: () => _drawingActions(context, ref, drawing, contents),
                child: DrawingThumbnail(drawing: drawing),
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
  }

  Future<void> _drawingActions(BuildContext context, WidgetRef ref,
      Drawing drawing, _Contents contents) async {
    final l10n = AppLocalizations.of(context);
    // Read before waiting: the tab may be gone once the sheet closes.
    final library = ref.read(drawingLibraryProvider);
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
              libraryActionTile(context, 'drawingCutMore', Icons.library_add,
                  l10n.drawingCutMore),
              libraryActionTile(context, 'drawingReview', Icons.content_cut,
                  l10n.drawingReview),
              if (hasActors)
                libraryActionTile(context, 'drawingRemoveActors',
                    Icons.auto_fix_high, l10n.drawingRemoveActors),
              if (onTryOnStage != null) ...[
                libraryActionTile(context, 'drawingTryOnStage', Icons.theaters,
                    l10n.tryOnStage),
                if (hasActors)
                  libraryActionTile(context, 'drawingOpenAsScene',
                      Icons.slideshow, l10n.drawingOpenAsScene),
              ],
              libraryActionTile(context, 'drawingDelete', Icons.delete_outline,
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
        onTryOnStage?.call(context, DrawingStageBackdrop(drawing.id));
      case 'drawingOpenAsScene':
        onTryOnStage?.call(context, OriginalSetupBackdrop(drawing.id));
      case 'drawingDelete':
        if (await confirmByParent(context,
            action: l10n.deleteDrawingQuestion)) {
          await library.deleteDrawing(drawing.id);
        }
    }
  }
}

/// The first tile of the Images tab: opens the scan flow.
class _ScanTile extends StatelessWidget {
  const _ScanTile();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Card(
      key: const ValueKey('imagesScan'),
      color: colors.primaryContainer,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => const ScanScreen())),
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
