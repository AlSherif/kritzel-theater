// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_localizations.dart';
import '../domain/drawing.dart';
import '../domain/drawing_analysis.dart' show AnalysisLimits;
import '../domain/drawing_analyzer.dart' show canFindParts;
import '../domain/drawing_library.dart';
import '../domain/figure.dart';
import '../domain/ids.dart';
import 'drawing_figure_chooser.dart';
import 'drawings_providers.dart';
import 'ai_scan_providers.dart';
import 'figure_parts_widgets.dart';
import 'figure_sprite.dart';

/// "Find parts of figures (AI)" from an image's menu (plan figure-parts, Decision 5): the image
/// with its figures in [DrawingFigureChooser] (reused, CLAUDE.md "Reuse screens and flows"), the
/// actors big enough chosen at first, a tap chooses or leaves a figure; a list below names them,
/// marks those that have parts already and says which are too small. "Find parts of N figures"
/// runs [findPartsWithAi]; the screen stays open with the marks updated.
class FindPartsScreen extends ConsumerStatefulWidget {
  const FindPartsScreen({super.key, required this.drawing});

  final Drawing drawing;

  @override
  ConsumerState<FindPartsScreen> createState() => _FindPartsScreenState();
}

class _FindPartsScreenState extends ConsumerState<FindPartsScreen> {
  late final DrawingLibrary _library = ref.read(drawingLibraryProvider);
  List<Figure>? _figures;
  var _withParts = <FigureId>{};
  final _chosen = <FigureId>{};
  var _failed = false;
  var _running = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final figures = await _library.figures(drawing: widget.drawing.id);
      final withParts = await _partsOf(figures);
      if (!mounted) return;
      setState(() {
        _figures = figures;
        _withParts = withParts;
        _chosen.addAll([
          for (final f in figures)
            if (f.defaultRole == DefaultRole.actor && canFindParts(f)) f.id
        ]);
      });
    } on Object {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<Set<FigureId>> _partsOf(List<Figure> figures) async => {
        for (final f in figures)
          if ((await _library.figureMetadata(f.id))
                  ?.description
                  ?.parts
                  .isNotEmpty ??
              false)
            f.id
      };

  void _toggle(FigureId id) {
    final figure = _figures?.where((f) => f.id == id).firstOrNull;
    if (figure == null || _running) return;
    if (!canFindParts(figure)) {
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
            content: Text(AppLocalizations.of(context)
                .figurePartsTooSmall(AnalysisLimits.minPartsLongSide))));
      return;
    }
    setState(() => _chosen.contains(id) ? _chosen.remove(id) : _chosen.add(id));
  }

  Future<void> _find() async {
    final figures = [
      for (final f in _figures ?? const <Figure>[])
        if (_chosen.contains(f.id)) f
    ];
    if (figures.isEmpty || _running) return;
    setState(() => _running = true);
    try {
      await findPartsWithAi(context,
          figures: figures,
          analyzer: ref.read(drawingAnalyzerProvider),
          library: _library);
      final withParts = await _partsOf(_figures ?? const []);
      if (mounted) setState(() => _withParts = withParts);
    } on Object {
      // The marks stay as they were; each figure's outcome was shown in its row.
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final figures = _figures;
    final anyAllowed = figures?.any(canFindParts) ?? false;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.findPartsTitle)),
      body: SafeArea(
        child: _failed || (figures != null && !anyAllowed)
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                      _failed ? l10n.actionFailed : l10n.findPartsNothing,
                      key: const ValueKey('findPartsNothing'),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium),
                ),
              )
            : figures == null
                ? const Center(child: CircularProgressIndicator())
                : LayoutBuilder(builder: (context, constraints) {
                    final chooser = Padding(
                      padding: const EdgeInsets.all(12),
                      child: DrawingFigureChooser(
                        drawing: widget.drawing,
                        figures: figures,
                        marked: _chosen,
                        onToggle: _toggle,
                      ),
                    );
                    final list = _list(context, l10n, figures);
                    final sideBySide = constraints.maxWidth >= 840 ||
                        constraints.maxWidth > constraints.maxHeight;
                    if (sideBySide) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(flex: 3, child: chooser),
                          Expanded(flex: 2, child: list),
                        ],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: chooser),
                        ConstrainedBox(
                          constraints: BoxConstraints(
                              maxHeight: constraints.maxHeight * 0.45),
                          child: list,
                        ),
                      ],
                    );
                  }),
      ),
      bottomNavigationBar: figures == null || !anyAllowed
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: FilledButton.icon(
                  key: const ValueKey('findPartsStart'),
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
                  onPressed: _chosen.isEmpty || _running ? null : _find,
                  icon: const Icon(Icons.auto_awesome),
                  label: Text(l10n.findPartsButton(_chosen.length),
                      textAlign: TextAlign.center),
                ),
              ),
            ),
    );
  }

  Widget _list(
      BuildContext context, AppLocalizations l10n, List<Figure> figures) {
    final theme = Theme.of(context);
    // A few figures per image: all built, so each row can be scrolled to.
    return SingleChildScrollView(
      key: const ValueKey('findPartsList'),
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(l10n.findPartsHint, style: theme.textTheme.bodyLarge),
        ),
        for (final (i, figure) in figures.indexed)
          _row(context, l10n, i, figure),
      ]),
    );
  }

  Widget _row(
      BuildContext context, AppLocalizations l10n, int index, Figure figure) {
    final theme = Theme.of(context);
    final allowed = canFindParts(figure);
    return CheckboxListTile(
      key: ValueKey('findPartsFigure-${figure.id.value}'),
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      minTileHeight: 64,
      value: _chosen.contains(figure.id),
      onChanged: allowed && !_running ? (_) => _toggle(figure.id) : null,
      secondary: SizedBox.square(
          dimension: 48, child: FigureSprite(figure: figure.id)),
      title: Text('${index + 1}  ${figure.name ?? l10n.figureUnnamed}',
          style: theme.textTheme.titleMedium),
      subtitle: !allowed
          ? Text(l10n.figurePartsTooSmall(AnalysisLimits.minPartsLongSide),
              key: ValueKey('findPartsTooSmall-${figure.id.value}'))
          : _withParts.contains(figure.id)
              ? Row(children: [
                  Icon(Icons.extension,
                      size: 18, color: theme.colorScheme.primary),
                  const SizedBox(width: 4),
                  Text(l10n.findPartsHasParts,
                      key: ValueKey('findPartsHas-${figure.id.value}')),
                ])
              : null,
    );
  }
}
