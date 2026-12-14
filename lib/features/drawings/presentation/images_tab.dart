// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/widgets/parent_gate.dart';
import '../domain/drawing.dart';
import 'drawing_thumbnail.dart';
import 'drawings_providers.dart';
import 'library_widgets.dart';
import 'review_controller.dart' show ReviewMode;
import 'review_screen.dart';
import 'scan_screen.dart';

/// The library's Images tab (a body without a Scaffold; the app shell hosts it): a big "Scan a
/// drawing" tile, then the scanned drawings. Tapping a drawing opens its actions: cut more,
/// edit the cut-outs, try it on stage, make a stage set from it, and delete it behind the parent
/// gate.
class ImagesTab extends ConsumerWidget {
  const ImagesTab(
      {super.key,
      this.onTryOnStage,
      this.onMakeStageSet,
      this.onShowFigures,
      this.onShowStageSets});

  /// Null: no "try on stage" actions.
  final TryOnStage? onTryOnStage;

  /// Null: no "make a stage set" actions.
  final MakeStageSet? onMakeStageSet;

  /// "Existing figures": the Figures tab by image, at this one. Null: no such action.
  final ShowFromDrawing? onShowFigures;

  /// "Existing stage sets": the Stage sets tab by image, at this one. Null: no such action.
  final ShowFromDrawing? onShowStageSets;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return LibraryLoader<List<Drawing>>(
      load: (library) => library.drawings(),
      builder: (context, drawings) => _body(context, ref, drawings),
    );
  }

  Widget _body(BuildContext context, WidgetRef ref, List<Drawing> drawings) {
    final l10n = AppLocalizations.of(context);
    final scanned = scannedDrawings(drawings);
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
                onTap: () => _drawingActions(context, ref, drawing),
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

  Future<void> _drawingActions(
      BuildContext context, WidgetRef ref, Drawing drawing) async {
    final l10n = AppLocalizations.of(context);
    // Read before waiting: the tab may be gone once the sheet closes.
    final library = ref.read(drawingLibraryProvider);
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (onShowFigures != null)
                libraryActionTile(context, 'drawingShowFigures',
                    Icons.emoji_people, l10n.drawingShowFigures),
              if (onShowStageSets != null)
                libraryActionTile(context, 'drawingShowStageSets',
                    Icons.view_carousel, l10n.drawingShowStageSets),
              libraryActionTile(context, 'drawingCutMore', Icons.library_add,
                  l10n.drawingCutMore),
              libraryActionTile(context, 'drawingReview', Icons.content_cut,
                  l10n.drawingReview),
              if (onTryOnStage != null)
                libraryActionTile(context, 'drawingTryOnStage', Icons.theaters,
                    l10n.tryOnStage),
              if (onMakeStageSet != null)
                libraryActionTile(context, 'drawingMakeStageSet',
                    Icons.landscape, l10n.drawingMakeStageSet),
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
      case 'drawingTryOnStage':
        onTryOnStage?.call(context, drawing.id);
      case 'drawingMakeStageSet':
        onMakeStageSet?.call(context, drawing.id);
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
