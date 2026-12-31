// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart'
    show AiModelSlot, ReportContext, reportAiOutput;
import 'package:kritzel_theater/features/audio/audio.dart' show ScreenHint;
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../library/library.dart';
import '../domain/reassess_figure_use_case.dart' show Reassessed;
import '../domain/scan_unknowns.dart';
import 'drawing_fields.dart';
import 'ai_scan_providers.dart';
import 'figure_fields.dart';
import 'figure_assessment_widgets.dart' show askAgainWithAi;
import 'figure_parts_widgets.dart' show findPartsWithAi;

/// "Check the AI's results" (plan ai-results-review, Decision 3): one page per picture, then one
/// per figure of it (its cut-outs from left to right), for each of [drawings] in turn. Each page
/// shows the image (on tablets and in landscape on the left, the fields on the right) and the
/// shared fields ([DrawingFields], [FigureFields]): every value the AI set can be edited in
/// place and has a small undo back to the value before the AI, then a redo to the AI's value.
/// Writes happen at once, there is no save button; big "Back" and "Next" buttons, a page dot
/// row, swiping, and "Done" on every page. The heading's back and the system back go to the
/// previous page, and leave on the first (plan ai-review-fixes).
///
/// The page of a figure the AI found (matched to one of its findings, or cut by the cut assist)
/// offers "Not a figure: back to the background" (plan ai-review-fixes, Decision 2): after a
/// plain confirmation (no parent gate: a correction of the scan) the figure is deleted the
/// Figures tab's way ([FigureDeleter.putBackIntoBackground]), its picture's plate is painted
/// again without it, its finding is recorded as rejected so the cut assist never offers it again
/// (plan exploration-fixes), and the next page shows (the previous one at the end). Other figures go only through the Figures
/// tab's delete, behind the parent gate (code review).
///
/// With [onMakeStageSet] a last page offers "Make a stage set from these" (plan
/// stage-set-drafts): one stage set with a scene per picture, or with the switch one per
/// picture; it starts the stories module's flow on top of the pager, which the family comes
/// back to (plan exploration-fixes, U28).
/// Room under a page's last button, so it is never hard against the bar of "Back" and "Next".
const _roomAtEnd = 24.0;

class AiResultsPager extends ConsumerStatefulWidget {
  const AiResultsPager(
      {super.key, required this.drawings, this.onMakeStageSet, this.then});

  /// Where "Done" goes, in the pager's place (the scan's "What next?", plan
  /// item-pages-and-links); null: it closes. Back closes in every case.
  final WidgetBuilder? then;

  /// The pictures to check, in order.
  final List<Drawing> drawings;

  /// Makes stage set drafts from the pictures (wired by the app); null: no last page.
  final MakeStageSetDrafts? onMakeStageSet;

  @override
  ConsumerState<AiResultsPager> createState() => _AiResultsPagerState();
}

/// One page: a picture or one of its figures.
sealed class _Page {
  const _Page();
}

final class _DrawingPage extends _Page {
  const _DrawingPage(this.drawing, this.number, this.description, this.record);

  final Drawing drawing;

  /// Its place among the pictures, 1 first; 0 when there is only one.
  final int number;
  final DrawingDescription? description;
  final StoredAnalysis? record;
}

final class _FigurePage extends _Page {
  const _FigurePage(this.figure, this.number, this.count, this.metadata,
      this.applied, this.parts, this.assessment, this.latest);

  /// The same page as figure [number] of [count].
  _FigurePage renumbered(int number, int count) => _FigurePage(
      figure, number, count, metadata, applied, parts, assessment, latest);

  final Figure figure;

  /// Its place among its picture's figures, 1 first, of [count].
  final int number;
  final int count;
  final FigureMetadata? metadata;

  /// What the scan set on it (matched to a finding): it was found by the AI.
  final AppliedFigure? applied;

  /// Its parts record (plan figure-parts).
  final StoredParts? parts;

  /// Its assessment record (plan ask-the-ai-again).
  final StoredAssessment? assessment;

  /// What the AI set last, the scan or an assessment ([latestApplied]): the undo follows it.
  final AppliedFigure? latest;
}

/// The last page: "Make a stage set from these" (with [onMakeStageSet]).
final class _EndPage extends _Page {
  const _EndPage(this.drawings);

  /// The pictures shown, in order.
  final List<Drawing> drawings;
}

/// A page's key: the same page keeps its state when pages before it go.
ValueKey<String> _keyOf(_Page page) => ValueKey(switch (page) {
      _DrawingPage(:final drawing) =>
        'aiResultsPage-drawing-${drawing.id.value}',
      _FigurePage(:final figure) => 'aiResultsPage-figure-${figure.id.value}',
      _EndPage() => 'aiResultsPage-end',
    });

/// The pages of [drawings]: each picture, then its cut-outs (no background plates) from left
/// to right. A picture deleted meanwhile is left out.
Future<List<_Page>> _loadPages(
    DrawingLibrary library, List<Drawing> drawings) async {
  final pages = <_Page>[];
  for (final (i, given) in drawings.indexed) {
    final drawing = await library.drawing(given.id);
    if (drawing == null) continue;
    final record = await library.analysis(drawing.id);
    final metadata = await library.drawingMetadata(drawing.id);
    pages.add(_DrawingPage(drawing, drawings.length > 1 ? i + 1 : 0,
        metadata?.description, record));
    final figures = [...await library.figures(drawing: drawing.id)]..sort(
        (a, b) => a.box.x != b.box.x
            ? a.box.x.compareTo(b.box.x)
            : a.box.y.compareTo(b.box.y));
    for (final (j, figure) in figures.indexed) {
      final assessment = await library.assessmentRecord(figure.id);
      pages.add(_FigurePage(
          figure,
          j + 1,
          figures.length,
          await library.figureMetadata(figure.id),
          record?.applied.of(figure.id),
          await library.partsRecord(figure.id),
          assessment,
          latestApplied(figure.id, scan: record, assessment: assessment)));
    }
  }
  return pages;
}

class _AiResultsPagerState extends ConsumerState<AiResultsPager> {
  late final DrawingLibrary _library = ref.read(drawingLibraryProvider);

  /// The pages once loaded (null while loading or after a failed load, [_failed]).
  List<_Page>? _pages;
  var _failed = false;
  final _controller = PageController();
  var _index = 0;
  var _onePerPhoto = false;

  /// The answers asked for here, by figure (their unknown fields show on the figure's page).
  final _assessed = <FigureId, StoredAssessment>{};

  @override
  void initState() {
    super.initState();
    _loadPages(_library, widget.drawings).then((pages) {
      final shown = [
        for (final page in pages)
          if (page is _DrawingPage) page.drawing
      ];
      if (widget.onMakeStageSet != null && shown.isNotEmpty) {
        pages.add(_EndPage(shown));
      }
      if (mounted) setState(() => _pages = pages);
    }, onError: (Object _) {
      if (mounted) setState(() => _failed = true);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _go(int index) => _controller.animateToPage(index,
      duration: const Duration(milliseconds: 250), curve: Curves.easeOut);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final pages = _pages;
    // Back goes to the previous page; on the first one (or without pages) it leaves.
    return PopScope<Object?>(
      canPop: pages == null || pages.isEmpty || _index <= 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _index > 0) _go(_index - 1);
      },
      child: _scaffold(l10n),
    );
  }

  /// "Report this" for [page] (plan language-check): what the AI said about the picture (its
  /// names, title and setting) or the figure; null for the last page.
  static ReportContext? _reportOf(_Page? page) => switch (page) {
        _DrawingPage(:final record?) => ReportContext(
            date: record.analysedAt,
            slot: AiModelSlot.vision,
            model: record.analysis.model,
            text: [
              record.analysis.drawing.title,
              record.analysis.drawing.summary,
              record.analysis.drawing.stageSetTitle,
              record.analysis.drawing.setting,
              for (final f in record.analysis.figures) ...[f.name, f.what],
            ].nonNulls.join('\n'),
          ),
        _FigurePage(:final figure, :final metadata) => ReportContext(
            date: DateTime.now(),
            slot: AiModelSlot.vision,
            text: [figure.name, metadata?.description?.summary]
                .nonNulls
                .join('\n'),
          ),
        _ => null,
      };

  Widget _scaffold(AppLocalizations l10n) {
    final pages = _pages;
    return PaperScreen(
      title: l10n.aiResultsTitle,
      screenId: 'aiResults',
      pictures: true,
      actions: [
        ScreenHint(id: 'aiResults', text: l10n.hintAiResults),
        if (_reportOf(pages?.elementAtOrNull(_index)) case final report?)
          IconAction(
            key: const ValueKey('aiResultsReport'),
            icon: KIcons.report,
            label: l10n.reportThis,
            onPressed: () => reportAiOutput(context, report),
          ),
      ],
      roomyActions: [
        KritzelButton(
          key: const ValueKey('aiResultsDone'),
          rank: ActionRank.secondary,
          onPressed: () => switch (widget.then) {
            final then? =>
              Navigator.of(context).pushReplacement(themedRoute<void>(then)),
            null => Navigator.of(context).pop(),
          },
          icon: KIcons.done,
          label: l10n.scanDone,
        ),
      ],
      body: Column(children: [
        Expanded(child: _body(l10n)),
        // While the keyboard shows, the bar makes room for the field being typed into
        // (a phone held sideways has none to spare).
        if (pages != null &&
            pages.isNotEmpty &&
            MediaQuery.viewInsetsOf(context).bottom == 0)
          _bar(l10n, pages.length),
      ]),
    );
  }

  Widget _body(AppLocalizations l10n) {
    final pages = _pages;
    if (pages == null) {
      return _failed
          ? _nothing(l10n)
          : const Center(child: CircularProgressIndicator());
    }
    if (pages.isEmpty) return _nothing(l10n);
    return PageView.builder(
      key: const ValueKey('aiResultsPages'),
      controller: _controller,
      itemCount: pages.length,
      onPageChanged: (index) => setState(() => _index = index),
      // Pages keep their state by their key when a page before them goes.
      findChildIndexCallback: (key) {
        final index = pages.indexWhere((page) => _keyOf(page) == key);
        return index < 0 ? null : index;
      },
      itemBuilder: (context, index) => _KeepAlive(
        key: _keyOf(pages[index]),
        child: _page(context, l10n, pages[index]),
      ),
    );
  }

  Widget _nothing(AppLocalizations l10n) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(l10n.aiResultsNothing,
              key: const ValueKey('aiResultsNothing'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium),
        ),
      );

  /// Back, the page dots, Next. The dots are an indicator: marks drawn in the look's ink, no
  /// paper piece, no taps (usability U8).
  Widget _bar(AppLocalizations l10n, int count) {
    final ink = Theme.of(context).colorScheme.onSurface;
    final k = componentScaleOf(context);
    final index = _index.clamp(0, count - 1);
    // A phone held upright has no room for two written actions and the dots: "Back" is its
    // drawn icon there (it still says "Back").
    final narrow = MediaQuery.sizeOf(context).width < 520 * k;
    final back = index > 0 ? () => _go(index - 1) : null;
    return Padding(
      key: const ValueKey('aiResultsBar'),
      padding: EdgeInsets.fromLTRB(8 * k, 4, 8 * k, 8),
      child: Row(children: [
        if (narrow)
          IconAction(
            key: const ValueKey('aiResultsPrevious'),
            icon: KIcons.back,
            label: l10n.aiResultsPrevious,
            onPressed: back,
          )
        else
          Flexible(
            child: KritzelButton(
              key: const ValueKey('aiResultsPrevious'),
              rank: ActionRank.secondary,
              onPressed: back,
              icon: KIcons.back,
              label: l10n.aiResultsPrevious,
            ),
          ),
        Expanded(
          child: Semantics(
            label: l10n.aiResultsPage(index + 1, count),
            child: ExcludeSemantics(
              child: count <= 12
                  ? Wrap(
                      key: const ValueKey('aiResultsDots'),
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (var i = 0; i < count; i++)
                          Container(
                            width: i == index ? 14 : 9,
                            height: i == index ? 14 : 9,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: i == index ? ink : null,
                              border: Border.all(color: ink, width: 1.5),
                            ),
                          ),
                      ],
                    )
                  : Text('${index + 1} / $count',
                      key: const ValueKey('aiResultsDots'),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium),
            ),
          ),
        ),
        // An action takes the width it is given: it shares the bar with the dots.
        Flexible(
          flex: 2,
          child: KritzelButton(
            key: const ValueKey('aiResultsNext'),
            onPressed: index + 1 < count ? () => _go(index + 1) : null,
            icon: KIcons.forward,
            label: l10n.aiResultsNext,
          ),
        ),
      ]),
    );
  }

  /// "Not a figure" (the one way everywhere, [putFigureBack]): after a question that names
  /// where the figure is used (no parent gate), the figure is put back into its picture, the
  /// plates that hid it are painted again, and its page goes.
  Future<void> _toBackground(_FigurePage page) async {
    if (!await putFigureBack(context, ref, page.figure.id)) return;
    if (mounted) _dropPage(page);
  }

  /// Drops [page] (a deleted figure's): its picture's other figures are numbered again, and the
  /// next page shows, or the previous one if it was the last.
  void _dropPage(_FigurePage page) {
    final pages = _pages;
    // By the figure: its page may have been numbered again meanwhile.
    final at = pages?.indexWhere(
            (p) => p is _FigurePage && p.figure.id == page.figure.id) ??
        -1;
    if (pages == null || at < 0) return;
    setState(() {
      pages.removeAt(at);
      final siblings = [
        for (final (i, p) in pages.indexed)
          if (p is _FigurePage && p.figure.drawing == page.figure.drawing) i
      ];
      for (final (n, i) in siblings.indexed) {
        pages[i] = (pages[i] as _FigurePage).renumbered(n + 1, siblings.length);
      }
      _index = at < pages.length ? at : pages.length - 1;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _controller.hasClients) _controller.jumpToPage(_index);
    });
  }

  /// "Make a stage set from these": starts the flow on top of the pager, so discarding or
  /// saving comes back to this last page (plan exploration-fixes, U28).
  void _makeStageSet(List<Drawing> drawings) {
    final make = widget.onMakeStageSet!;
    final onePerPhoto = drawings.length > 1 && _onePerPhoto;
    make(context, [for (final d in drawings) d.id], onePerPhoto: onePerPhoto);
  }

  Widget _endPage(AppLocalizations l10n, List<Drawing> drawings) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            key: const ValueKey('aiResultsEnd'),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                  child: DrawnIcon(KIcons.stageSets,
                      size: 72 * componentScaleOf(context))),
              const SizedBox(height: 12),
              Text(l10n.aiResultsEndTitle,
                  key: const ValueKey('aiResultsHeading'),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(l10n.aiResultsEndText(drawings.length),
                  textAlign: TextAlign.center),
              const SizedBox(height: 16),
              if (drawings.length > 1)
                SwitchListTile(
                  key: const ValueKey('aiResultsOnePerPhoto'),
                  minTileHeight: 56,
                  title: Text(l10n.aiResultsOnePerPhoto),
                  value: _onePerPhoto,
                  onChanged: (on) => setState(() => _onePerPhoto = on),
                ),
              const SizedBox(height: 8),
              Center(
                child: KritzelButton(
                  key: const ValueKey('aiResultsMakeStageSet'),
                  rank: ActionRank.secondary,
                  onPressed: () => _makeStageSet(drawings),
                  icon: KIcons.stageSets,
                  label: drawings.length > 1 && _onePerPhoto
                      ? l10n.aiResultsMakeStageSets(drawings.length)
                      : l10n.aiResultsMakeStageSet,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _page(BuildContext context, AppLocalizations l10n, _Page page) {
    if (page is _EndPage) return _endPage(l10n, page.drawings);
    final (heading, image, fields) = switch (page) {
      _DrawingPage(
        :final drawing,
        :final number,
        :final description,
        :final record
      ) =>
        (
          number == 0 ? l10n.aiResultsPicture : l10n.aiScanPicture(number),
          DrawingMat(
              padding: const EdgeInsets.all(6),
              child: DrawingThumbnail(drawing: drawing)),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              // What the AI said that the app doesn't use yet (ADR-0026, rule 4).
              if (record != null)
                if (scanUnknownsOf(record.analysis) case final unknowns
                    when unknowns.isNotEmpty)
                  ScanUnknownsNote(unknowns: unknowns),
              DrawingFields(
                description: description,
                applied: record?.applied,
                onDescription: (description) =>
                    _library.setDrawingDescription(drawing.id, description),
              ),
            ],
          ),
        ),
      _FigurePage(
        :final figure,
        :final number,
        :final count,
        :final metadata,
        :final latest,
        :final parts,
        :final assessment
      ) =>
        (
          l10n.aiResultsFigure(number, count),
          FigureSprite(figure: figure.id),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              // What the AI said about the figure that the app doesn't use yet (ADR-0026, rule 4).
              if (_assessed[figure.id] ?? assessment case final asked?)
                if (assessmentUnknownsOf(asked.assessment, name: figure.name)
                    case final unknowns when unknowns.isNotEmpty)
                  ScanUnknownsNote(unknowns: unknowns),
              FigureFields(
                figure: figure,
                description: metadata?.description,
                applied: latest,
                colours: metadata?.measured?.colours ?? const [],
                onRename: (name) => _ignoreGone(
                    () => _library.updateFigure(figure.id, name: name)),
                onDefaultRole: (role, makesSounds) => _ignoreGone(() =>
                    _library.updateFigure(figure.id,
                        defaultRole: role, makesSounds: makesSounds)),
                onOrientation: (orientation) => _ignoreGone(() =>
                    _library.updateFigure(figure.id, orientation: orientation)),
                onDescription: (description) =>
                    _library.setFigureDescription(figure.id, description),
                partsRecord: parts,
                onFindParts: () async => (await findPartsWithAi(context,
                    figures: [figure],
                    analyzer: ref.read(drawingAnalyzerProvider),
                    library: _library))[figure.id],
                onAskAgain: () => _askAgain(figure),
              ),
            ],
          ),
        ),
      _EndPage() => throw StateError('the end page is built above'),
    };
    final title = Text(heading,
        key: const ValueKey('aiResultsHeading'),
        style: Theme.of(context).textTheme.titleLarge);
    // Every cut-out can be put back, not only one the AI found (owner, 2026-12-25).
    final content = page is _FigurePage && !page.figure.isPlate
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              fields,
              const SizedBox(height: 24),
              // The one wording wherever a cut-out is taken back, never an icon alone.
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: KritzelButton(
                  key: const ValueKey('aiResultsToBackground'),
                  rank: ActionRank.secondary,
                  onPressed: () => _toBackground(page),
                  icon: KIcons.figureNotAFigure,
                  label: l10n.notAFigure,
                ),
              ),
            ],
          )
        : fields;
    return LayoutBuilder(builder: (context, constraints) {
      // By the screen's own shape, not the room left over: the keyboard takes height away,
      // and a layout that changed with it would replace the field being typed into.
      final screen = MediaQuery.sizeOf(context);
      final wide = screen.width > screen.height || constraints.maxWidth >= 720;
      if (wide) {
        return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
            flex: 2,
            child: Padding(padding: const EdgeInsets.all(16), child: image),
          ),
          Expanded(
            flex: 3,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(8, 16, 16, _roomAtEnd),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [title, content],
              ),
            ),
          ),
        ]);
      }
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, _roomAtEnd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: 200, child: image),
            const SizedBox(height: 12),
            title,
            content,
          ],
        ),
      );
    });
  }

  /// "Ask the AI again" about [figure] (plan ask-the-ai-again); its answer's unknown fields show
  /// on its page.
  Future<Reassessed?> _askAgain(Figure figure) async {
    final result = (await askAgainWithAi(context,
        figures: [figure],
        analyzer: ref.read(drawingAnalyzerProvider),
        library: _library))[figure.id];
    if (result != null && mounted) {
      setState(() => _assessed[figure.id] = result.record);
    }
    return result;
  }

  /// A figure deleted meanwhile has nothing to change.
  static Future<void> _ignoreGone(Future<Object?> Function() write) async {
    try {
      await write();
    } on ArgumentError {
      // Deleted meanwhile.
    }
  }
}

/// Keeps a page's state (its fields and what was typed) while it is swiped away.
class _KeepAlive extends StatefulWidget {
  const _KeepAlive({super.key, required this.child});

  final Widget child;

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

/// "The AI also said N things the app doesn't use yet" (ADR-0026, rule 4): a short note on a
/// picture's AI results; tapping it lists them (field names and values as text).
class ScanUnknownsNote extends StatelessWidget {
  const ScanUnknownsNote({super.key, required this.unknowns});

  final List<ScanUnknown> unknowns;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: KritzelButton(
          key: const ValueKey('aiResultsUnknowns'),
          rank: ActionRank.secondary,
          onPressed: () => _show(context),
          icon: KIcons.more,
          label: l10n.aiResultsUnknowns(unknowns.length),
        ),
      ),
    );
  }

  Future<void> _show(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    String where(ScanUnknown u) => switch (u) {
          ScanUnknown(figure: null) => l10n.aiResultsUnknownsPicture,
          ScanUnknown(:final figure?, :final figureName?) =>
            '${l10n.aiResultsUnknownsFigure(figure)} ($figureName)',
          ScanUnknown(:final figure?) => l10n.aiResultsUnknownsFigure(figure),
        };
    return showPaperDialog<void>(
      context,
      builder: (context) {
        final theme = Theme.of(context);
        return PaperDialog(
          title: l10n.aiResultsUnknownsTitle,
          body: Column(
            key: const ValueKey('aiResultsUnknownsList'),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final u in unknowns)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${where(u)} · ${u.field}',
                          style: theme.textTheme.titleSmall),
                      Text(u.valueText, style: theme.textTheme.bodyMedium),
                    ],
                  ),
                ),
            ],
          ),
          actions: [
            ActionSpec(
              key: const ValueKey('aiResultsUnknownsClose'),
              label: l10n.sheetClose,
              rank: ActionRank.secondary,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        );
      },
    );
  }
}
