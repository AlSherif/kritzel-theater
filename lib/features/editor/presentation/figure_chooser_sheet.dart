// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart'
    show
        Drawing,
        DrawingFigureChooser,
        DrawingId,
        DrawingThumbnail,
        Figure,
        FigureId,
        figureCatalogProvider,
        scannedDrawings;
import 'package:kritzel_theater/features/stories/stories.dart' show FigureRef;
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/widgets/full_sheet.dart';

/// "Swap figure" (plan manual-adjustment, Decision 3): the family's scanned drawings as a strip;
/// the chosen one is shown with its figures outlined (`drawings`' [DrawingFigureChooser],
/// reused) and a tap on a figure chooses it. Opens on the drawing of [current] (marked), else on
/// the newest drawing. Returns the figure chosen; null if closed.
Future<FigureRef?> showFigureChooser(BuildContext context,
        {FigureRef? current}) =>
    showFullSheet<FigureRef>(
      context,
      closeKey: 'editorFigureClose',
      builder: (_) => _FigureChooser(current: current),
    );

typedef _Library = ({
  List<Drawing> drawings,
  Map<DrawingId, List<Figure>> figures,
  DrawingId? start,
});

class _FigureChooser extends ConsumerStatefulWidget {
  const _FigureChooser({this.current});

  final FigureRef? current;

  @override
  ConsumerState<_FigureChooser> createState() => _FigureChooserState();
}

class _FigureChooserState extends ConsumerState<_FigureChooser> {
  late final Future<_Library> _library = _load();
  DrawingId? _drawing;

  Future<_Library> _load() async {
    final catalog = ref.read(figureCatalogProvider);
    final figures = <DrawingId, List<Figure>>{};
    DrawingId? start;
    final drawings = <Drawing>[];
    for (final drawing in scannedDrawings(await catalog.drawings())) {
      final own = await catalog.figures(drawing: drawing.id);
      if (own.isEmpty) continue;
      drawings.add(drawing);
      figures[drawing.id] = own;
      if (own.any((f) => f.id.value == widget.current?.id)) start = drawing.id;
    }
    return (
      drawings: drawings,
      figures: figures,
      start: start ?? drawings.firstOrNull?.id
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      key: const ValueKey('editorFigureChooser'),
      height: MediaQuery.sizeOf(context).height * 0.8,
      child: FutureBuilder<_Library>(
        future: _library,
        builder: (context, snapshot) {
          final library = snapshot.data;
          if (snapshot.hasError) {
            return Center(child: Text(l10n.actionFailed));
          }
          if (library == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (library.drawings.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(l10n.editorNoFigures,
                    key: const ValueKey('editorNoFigures'),
                    textAlign: TextAlign.center,
                    style: textTheme.titleMedium),
              ),
            );
          }
          final shown = _drawing ?? library.start!;
          final drawing = library.drawings.firstWhere((d) => d.id == shown);
          final current = widget.current;
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.editorChooseFigure, style: textTheme.titleLarge),
                const SizedBox(height: 8),
                SizedBox(
                  height: 104,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final d in library.drawings)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Semantics(
                            button: true,
                            selected: d.id == shown,
                            child: InkWell(
                              key:
                                  ValueKey('editorFigureDrawing-${d.id.value}'),
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => setState(() => _drawing = d.id),
                              child: Container(
                                width: 104,
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                      color: d.id == shown
                                          ? colors.primary
                                          : colors.outlineVariant,
                                      width: d.id == shown ? 4 : 1),
                                ),
                                child: DrawingThumbnail(drawing: d),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: DrawingFigureChooser(
                    key: ValueKey('editorFigures-${shown.value}'),
                    drawing: drawing,
                    figures: library.figures[shown]!,
                    marked: {
                      if (current != null) FigureId(current.id),
                    },
                    onToggle: (id) =>
                        Navigator.of(context).pop(FigureRef(id.value)),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
