// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/audio/audio.dart' show ScreenHint;
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../library/library.dart';
import '../../ai_scan/ai_scan.dart';
import 'review_providers.dart';
import 'review_canvas.dart';
import 'review_controller.dart';
import 'figure_panel.dart';
import 'figure_thumb.dart';

/// The figure review: the found figures over each drawing, one drawing after another. The
/// family fixes them (merge, cut, brush, lasso, refine edge, remove, undo/redo), names them,
/// says how each one is drawn and saves them to the library; "Next" saves and goes on to the
/// next drawing, the last save closes the screen. The selected figure's name and orientation
/// are in a side panel in landscape; on a tablet held upright they lie under the canvas, which
/// takes the whole width, with the tools as a strip at the bottom (usability U34); on phones in
/// portrait a compact row above the tools shows its name and opens them in a sheet. Whatever
/// acts is one of the look's actions or tiles; what only tells (a split mark, a count) is a
/// drawn mark without a paper piece (usability U8). The review asks nothing about roles: the
/// pre-sort sets each new figure's default role (plan default-roles). Leaving with unsaved
/// changes (back, system back) asks first. With several drawings, back on drawing n > 1 opens
/// drawing n − 1 again in the same mode ("Discard" drops this drawing's changes first); on the
/// first, back leaves, after asking when later drawings haven't been reviewed yet (plan
/// exploration-fixes, Decisions 2 and 3).
class FigureReviewScreen extends ConsumerStatefulWidget {
  const FigureReviewScreen(
      {super.key,
      required this.drawings,
      this.mode = ReviewMode.edit,
      this.aiFoundOnly = false,
      this.checkAiResults = false,
      this.onMakeStageSet,
      this.then});

  /// Where the review goes once the last drawing is saved or skipped (and the AI's results
  /// are done), in its place: the scan's "What next?" (plan item-pages-and-links). Null: it
  /// closes. Leaving with back closes in every case: a flow left returns to where it began.
  final WidgetBuilder? then;

  /// The drawings to review, in order (at least one).
  final List<Drawing> drawings;

  /// "Edit cut-outs" (replaces the figures) or "Cut more from this image" (adds figures, the
  /// existing ones shown as references; the "Copy in" tool).
  final ReviewMode mode;

  /// With [ReviewMode.more]: only the figures the AI found ([ReviewController.aiFoundOnly]).
  final bool aiFoundOnly;

  /// After the last save, go on to "Check the AI's results" for the drawings the AI analysed
  /// (the review of new photos after an AI scan, plan ai-results-review); else close.
  final bool checkAiResults;

  /// Passed on to the AI's results ([AiResultsPager.onMakeStageSet]).
  final MakeStageSetDrafts? onMakeStageSet;

  @override
  ConsumerState<FigureReviewScreen> createState() => FigureReviewScreenState();
}

class FigureReviewScreenState extends ConsumerState<FigureReviewScreen> {
  int _index = 0;
  late ReviewController _controller = _open(0);

  /// The current drawing's controller (tests drive and inspect the review through it).
  @visibleForTesting
  ReviewController get controller => _controller;

  ReviewController _open(int index) => ReviewController(
        drawing: widget.drawings[index],
        library: ref.read(drawingLibraryProvider),
        segmenter: ref.read(segmenterProvider),
        cutter: ref.read(figureCutterProvider),
        model: ref.read(figureModelProvider),
        mode: widget.mode,
        aiFoundOnly: widget.aiFoundOnly,
        plates: ref.read(backgroundPlatesProvider),
      )..load();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _hasNext => _index + 1 < widget.drawings.length;

  /// The drawings left forward (saved or skipped) in this review.
  final Set<int> _reviewed = {};

  /// How many drawings after the current one haven't been reviewed yet.
  int get _unreviewedLater => [
        for (var i = _index + 1; i < widget.drawings.length; i++)
          if (!_reviewed.contains(i)) i
      ].length;

  Future<void> _save() async {
    final controller = _controller;
    if (!await controller.save() || !mounted || controller != _controller) {
      return;
    }
    final again = await _askAgainOffer(controller);
    if (!mounted || controller != _controller) return;
    _showSaved(controller, askAgain: again);
    _skip();
  }

  /// The figures the AI had found (matched to a scan finding, or cut by the cut assist) whose
  /// cut the last save changed and that may be assessed again (plan ask-the-ai-again).
  Future<List<Figure>> _askAgainOffer(ReviewController controller) async {
    final recut = controller.recutSaved;
    if (recut.isEmpty) return const [];
    try {
      final record = await ref
          .read(drawingLibraryProvider)
          .analysis(controller.drawing.id);
      return [
        for (final figure in recut)
          if ((figure.foundByAi || record?.applied.of(figure.id) != null) &&
              canAssessFigure(figure))
            figure,
      ];
    } on Object {
      // Unreadable: no offer (asking stays in the figure's sheet).
      return const [];
    }
  }

  /// Says what was saved (usability review U10), as the look's note at the top edge, which
  /// stays on screen when the review closes. With [askAgain] (figures the AI found whose cut changed), the note
  /// offers "Ask the AI again" about them (plan ask-the-ai-again): never sent on its own, only
  /// on that tap, with the question, consent and progress of the figure page's button.
  void _showSaved(ReviewController controller,
      {List<Figure> askAgain = const []}) {
    final l10n = AppLocalizations.of(context);
    // The navigator outlives the review (its last save closes it), so the dialogs open there.
    final navigator = Navigator.of(context);
    final library = ref.read(drawingLibraryProvider);
    final analyzer = ref.read(drawingAnalyzerProvider);
    showNote(context, l10n.reviewSaved(controller.savedCount),
        key: const ValueKey('reviewSaved'),
        action: askAgain.isEmpty
            ? null
            : ActionSpec(
                key: const ValueKey('reviewSavedAskAgain'),
                label: l10n.askAgainButton,
                onPressed: () {
                  if (!navigator.mounted) return;
                  askAgainWithAi(navigator.context,
                      figures: askAgain, analyzer: analyzer, library: library);
                },
              ));
  }

  /// Leaves the current drawing unsaved: on to the next one, or closes after the last.
  void _skip() {
    _reviewed.add(_index);
    if (_hasNext) {
      _show(_index + 1);
    } else {
      _close();
    }
  }

  /// Opens drawing [index] in the review's mode.
  void _show(int index) {
    final old = _controller;
    setState(() {
      _index = index;
      _controller = _open(index);
    });
    old.dispose();
  }

  /// Back without unsaved changes (or after discarding them): the previous drawing, or leave,
  /// after asking when later drawings haven't been reviewed.
  Future<void> _previousOrLeave() async {
    if (_index > 0) {
      _show(_index - 1);
      return;
    }
    final unreviewed = _unreviewedLater;
    if (unreviewed > 0 &&
        !await askToLeaveUnreviewed(context, saved: unreviewed)) {
      return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  bool _closing = false;

  /// Closes the review, or goes on to the AI's results ([FigureReviewScreen.checkAiResults]).
  Future<void> _close() async {
    // Save and skip stay enabled while the drawings are read: close once.
    if (_closing) return;
    _closing = true;
    if (widget.checkAiResults) {
      final library = ref.read(drawingLibraryProvider);
      final analysed = <Drawing>[];
      for (final drawing in widget.drawings) {
        try {
          final current = await library.drawing(drawing.id);
          if (current?.analysedAt != null) analysed.add(current!);
        } on Object {
          // Unreadable: nothing to check there.
        }
      }
      if (!mounted) return;
      if (analysed.isNotEmpty) {
        await Navigator.of(context).pushReplacement(themedRoute<void>((_) =>
            AiResultsPager(
                drawings: analysed,
                onMakeStageSet: widget.onMakeStageSet,
                then: widget.then)));
        return;
      }
    }
    if (!mounted) return;
    if (widget.then case final then?) {
      await Navigator.of(context).pushReplacement(themedRoute<void>(then));
      return;
    }
    Navigator.of(context).pop();
  }

  /// Back: with unsaved changes asks first ([_confirmLeave]), else [_previousOrLeave].
  Future<void> _back() async {
    if (_controller.isDirty) {
      await _confirmLeave();
    } else {
      await _previousOrLeave();
    }
  }

  /// Back with unsaved changes: save or discard, then go back ([_previousOrLeave]), or stay.
  /// Saving the only drawing left to review closes as "Save" does (on to the AI's results).
  Future<void> _confirmLeave() async {
    final l10n = AppLocalizations.of(context);
    final choice = await askToLeave(context,
        title: l10n.reviewLeaveTitle,
        message: l10n.reviewLeaveMessage,
        keyPrefix: 'reviewLeave');
    if (!mounted) return;
    switch (choice) {
      case LeaveChoice.save:
        final controller = _controller;
        if (await controller.save() && mounted && controller == _controller) {
          final again = await _askAgainOffer(controller);
          if (!mounted || controller != _controller) return;
          _showSaved(controller, askAgain: again);
          _reviewed.add(_index);
          if (_index > 0 || _unreviewedLater > 0) {
            await _previousOrLeave();
          } else {
            await _close();
          }
        }
      case LeaveChoice.discard:
        await _previousOrLeave();
      case LeaveChoice.cancel:
        break;
    }
  }

  void _openFigure() {
    showPaperSheet<void>(
      context,
      // Above the keyboard: the name field stays in view while it is typed into.
      builder: (context) => Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
            child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: IconAction(
                key: const ValueKey('figurePanelClose'),
                icon: KIcons.close,
                label: AppLocalizations.of(context).sheetClose,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
            FigurePanel(controller: _controller, scrolls: false),
          ],
        )),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final controller = _controller;
        final session = controller.session;
        final editing = controller.phase == ReviewPhase.editing;
        final more = widget.mode == ReviewMode.more;
        final title = more
            ? l10n.reviewMoreTitle
            : widget.drawings.length > 1
                ? l10n.reviewStep(_index + 1, widget.drawings.length)
                : l10n.reviewTitle;
        return PopScope<Object?>(
          // While saving, refining or finding figures, back waits: the work's end may close
          // the screen or change the figures.
          // Back on a later drawing goes to the previous one, and leaving the first with later
          // drawings not reviewed asks (plan exploration-fixes).
          canPop: !controller.isDirty &&
              controller.phase != ReviewPhase.busy &&
              _index == 0 &&
              _unreviewedLater == 0,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop || controller.phase == ReviewPhase.busy) return;
            if (controller.isDirty && controller.phase != ReviewPhase.editing) {
              return;
            }
            _back();
          },
          child: PaperScreen(
            title: title,
            screenId: 'review',
            pictures: true,
            actions: [
              ScreenHint(id: 'review', text: l10n.hintReview),
              PopupMenuButton<void>(
                key: const ValueKey('reviewMenu'),
                enabled: editing,
                tooltip: l10n.lookMore,
                itemBuilder: (context) => [
                  PopupMenuItem(
                    key: const ValueKey('reviewFindAgain'),
                    onTap: controller.findAgain,
                    child: Row(children: [
                      const DrawnIcon(KIcons.figureCut, size: 26),
                      const SizedBox(width: 10),
                      Flexible(child: Text(l10n.reviewFindAgain)),
                    ]),
                  ),
                ],
                child: ConstrainedBox(
                    constraints:
                        const BoxConstraints(minWidth: 48, minHeight: 48),
                    child: const Center(
                        widthFactor: 1,
                        child: DrawnIcon(KIcons.more, size: 30))),
              ),
            ],
            // Beside the heading where there is room, in their own row on a phone held
            // upright, so the title is shown whole (usability U6).
            roomyActions: [
              IconAction(
                key: const ValueKey('reviewUndo'),
                icon: KIcons.undo,
                label: l10n.reviewUndo,
                onPressed: editing && (session?.canUndo ?? false)
                    ? controller.undo
                    : null,
              ),
              IconAction(
                key: const ValueKey('reviewRedo'),
                icon: KIcons.redo,
                label: l10n.reviewRedo,
                onPressed: editing && (session?.canRedo ?? false)
                    ? controller.redo
                    : null,
              ),
              KritzelButton(
                key: const ValueKey('reviewSave'),
                onPressed: editing ? _save : null,
                icon: _hasNext ? KIcons.forward : KIcons.done,
                label: _hasNext
                    ? l10n.reviewSaveNext
                    : more
                        ? l10n.reviewMoreSave
                        : l10n.reviewSave,
              ),
            ],
            body: _body(context, l10n, controller),
          ),
        );
      },
    );
  }

  Widget _body(BuildContext context, AppLocalizations l10n,
      ReviewController controller) {
    switch (controller.phase) {
      case ReviewPhase.loading:
        return _progress(l10n.reviewLoading);
      case ReviewPhase.failed:
        // Try again, or skip to the next drawing (or close), so one unreadable drawing doesn't
        // block the rest of the session.
        return Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(l10n.reviewLoadFailed,
                    key: const ValueKey('reviewLoadFailed'),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 24),
                Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    KritzelButton(
                      key: const ValueKey('reviewRetry'),
                      rank: ActionRank.secondary,
                      onPressed: controller.load,
                      icon: KIcons.refresh,
                      label: l10n.reviewRetry,
                    ),
                    KritzelButton(
                      key: const ValueKey('reviewSkip'),
                      onPressed: _skip,
                      icon: KIcons.skip,
                      label: l10n.reviewSkip,
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      case ReviewPhase.editing:
      case ReviewPhase.busy:
        break;
    }
    final canvas = Stack(
      children: [
        Positioned.fill(child: ReviewCanvas(controller: controller)),
        if (controller.phase == ReviewPhase.busy)
          Positioned.fill(
            child: ColoredBox(
              color: drawingMatColourOf(context).withValues(alpha: 0.6),
              child: _progress(l10n.reviewWorking),
            ),
          ),
      ],
    );
    final hint = _HintLine(controller: controller);
    return LayoutBuilder(builder: (context, constraints) {
      // By the screen's own shape, not the room left over: the keyboard takes height away,
      // and a layout that changed with it would replace the name field being typed into.
      final screen = MediaQuery.sizeOf(context);
      final landscape = screen.width > screen.height * 1.2;
      final tablet = screen.shortestSide >= 600;
      if (landscape) {
        return Row(
          children: [
            SizedBox(
              width: _ToolBar.extent(context) + 12,
              child: _ToolBar(controller: controller, axis: Axis.vertical),
            ),
            const VerticalDivider(width: 1),
            Expanded(child: Column(children: [Expanded(child: canvas), hint])),
            const VerticalDivider(width: 1),
            SizedBox(
              width: tablet ? 340 : 300,
              child: FigurePanel(controller: controller),
            ),
          ],
        );
      }
      final upright = Column(
        children: [
          // The canvas takes the whole width, on a tablet too (usability U34).
          Expanded(child: canvas),
          hint,
          const Divider(height: 1),
          if (tablet)
            // A fixed height: choosing a figure never moves or resizes the picture (a fifth
            // of the screen; with the keyboard up at most six tenths of what is left).
            SizedBox(
              key: const ValueKey('figurePanelBelow'),
              height:
                  math.min(screen.height * 0.2, constraints.maxHeight * 0.6),
              child: FigurePanel(controller: controller),
            )
          else
            _FigureRow(controller: controller, onOpen: _openFigure),
          const Divider(height: 1),
          SizedBox(
            height: _ToolBar.extent(context) + 16,
            child: _ToolBar(controller: controller, axis: Axis.horizontal),
          ),
        ],
      );
      // Under the figure's sheet with the keyboard up there is less height than the hint,
      // the row and the tools need: the screen keeps its smallest height and is cut off
      // below (the sheet covers it) rather than squeezed.
      const least = 420.0;
      if (constraints.maxHeight >= least) return upright;
      return SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: SizedBox(height: least, child: upright),
      );
    });
  }

  Widget _progress(String text) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(text),
          ],
        ),
      );
}

/// Phones in portrait: the selected figure's name above the tools, with a button that opens
/// its name and orientation in a sheet ([FigurePanel]). Keeps its height without a selection,
/// so the canvas doesn't jump.
class _FigureRow extends StatelessWidget {
  const _FigureRow({required this.controller, required this.onOpen});

  final ReviewController controller;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final figure = controller.session?.selectedFigure;
    final name = figure?.name.trim() ?? '';
    return IgnorePointer(
      ignoring: controller.phase != ReviewPhase.editing,
      child: SizedBox(
        key: const ValueKey('figureRow'),
        height: 64,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: figure == null
              ? Center(
                  child: Text(l10n.rolesNone,
                      key: const ValueKey('figureRowNone'),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall),
                )
              : Row(children: [
                  ReviewFigureThumb(
                      controller: controller, figure: figure, size: 44),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(name.isEmpty ? l10n.figureUnnamed : name,
                        key: const ValueKey('figureRowName'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium),
                  ),
                  const SizedBox(width: 8),
                  // The action at its own size (a look's button fills what it is given);
                  // the name has the rest, and the small picture says which figure it is.
                  KritzelButton(
                    key: const ValueKey('figureRowOpen'),
                    rank: ActionRank.secondary,
                    onPressed: onOpen,
                    icon: KIcons.edit,
                    label: l10n.reviewFigureOpen,
                  ),
                ]),
        ),
      ),
    );
  }
}

/// The hint under the canvas: the last action's note, a "check the cut" note for a figure from
/// an automatic split, or the active tool's hint.
class _HintLine extends StatelessWidget {
  const _HintLine({required this.controller});

  final ReviewController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final session = controller.session;
    final selected = session?.selectedFigure;
    final text = switch (controller.note) {
      ReviewNote.selectOne => l10n.reviewHintSelectOne,
      ReviewNote.selectTwo => l10n.reviewHintSelectTwo,
      ReviewNote.cutMissed => l10n.reviewHintCutMissed,
      ReviewNote.seedsMissed => l10n.reviewHintSeedsMissed,
      ReviewNote.noChange => l10n.reviewHintNoChange,
      ReviewNote.saveFailed => l10n.reviewSaveFailed,
      ReviewNote.keptParts => l10n.reviewHintKeptParts(controller.keptParts),
      ReviewNote.copyMissed => l10n.reviewHintCopyMissed,
      ReviewNote.separated =>
        l10n.reviewHintSeparated(controller.separatedParts),
      // "Cut more" shows the saved figures beside an empty session: nothing new was found.
      null
          when session != null &&
              session.figures.isEmpty &&
              controller.mode == ReviewMode.more =>
        l10n.reviewHintNoNewFigures,
      null when session != null && session.figures.isEmpty =>
        l10n.reviewHintNoFigures,
      null when selected != null && selected.foundByAi =>
        l10n.reviewHintFoundByAi,
      null when selected != null && selected.fromSplit =>
        l10n.reviewHintCheckSplit,
      null => switch (controller.tool) {
          ReviewTool.select => l10n.reviewHintSelect,
          ReviewTool.cut => l10n.reviewHintCut,
          ReviewTool.brushAdd || ReviewTool.brushErase => l10n.reviewHintBrush,
          ReviewTool.lassoAdd ||
          ReviewTool.lassoSubtract =>
            l10n.reviewHintLasso,
          ReviewTool.lassoNew => l10n.reviewHintLassoNew,
          ReviewTool.tapFigures => l10n.reviewHintTapFigures,
          ReviewTool.copyIn => l10n.reviewHintCopyIn,
        },
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Text(text,
          key: const ValueKey('reviewHint'),
          textAlign: TextAlign.center,
          // The longest hint ("Tap figures", German) needs four lines on a phone.
          maxLines: 4,
          overflow: TextOverflow.ellipsis),
    );
  }
}

/// The tools and actions as the look's tiles with their drawn icons and labels, scrolling
/// along [axis] (plan design-scan, Decision 4: what the tools do is unchanged). The scroll
/// bar always shows, and the tiles are sized so that a phone's row cuts the last visible one:
/// both tell that more tools follow (usability review U2). Choosing a tool with its own
/// controls ("Tap figures" → "Separate", a brush → its sizes) scrolls them into view.
class _ToolBar extends StatefulWidget {
  const _ToolBar({required this.controller, required this.axis});

  final ReviewController controller;
  final Axis axis;

  /// A tile's side across the bar (a tile is as long as it is high): 84 points at component
  /// scale 1, so a 390 to 430 point phone shows four and a half tiles; with enlarged text it
  /// grows by the room two lines of its label need.
  static double extent(BuildContext context) {
    final larger =
        (MediaQuery.textScalerOf(context).scale(15) / 15).clamp(1.0, 2.5) - 1;
    return (84 + 40 * larger) * math.min(componentScaleOf(context), 1.4);
  }

  @override
  State<_ToolBar> createState() => _ToolBarState();
}

class _ToolBarState extends State<_ToolBar> {
  final _scroll = ScrollController();

  /// The last control that belongs to the active tool, scrolled into view when the tool changes.
  final _toolEnd = GlobalKey();
  ReviewTool? _shownTool;

  /// "New figure", scrolled into view once when the drawing has no figures (usability review
  /// U10: the hint names it).
  final _newFigure = GlobalKey();
  bool _shownNewFigure = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _revealNewFigure() {
    final session = widget.controller.session;
    if (_shownNewFigure || session == null || session.figures.isNotEmpty) {
      return;
    }
    _shownNewFigure = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = _newFigure.currentContext;
      if (!mounted || context == null) return;
      Scrollable.ensureVisible(context,
          duration: const Duration(milliseconds: 250),
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
    });
  }

  void _revealToolControls() {
    final tool = widget.controller.tool;
    if (tool == _shownTool) return;
    _shownTool = tool;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = _toolEnd.currentContext;
      if (!mounted || context == null) return;
      Scrollable.ensureVisible(context,
          duration: const Duration(milliseconds: 250),
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final axis = widget.axis;
    _revealToolControls();
    _revealNewFigure();
    final l10n = AppLocalizations.of(context);
    final tool = controller.tool;
    final session = controller.session;
    final selectedCount = session?.selected.length ?? 0;
    Widget toolButton(ReviewTool value, IconId icon, String label) =>
        _ToolButton(
          key: ValueKey('tool-${value.name}'),
          icon: icon,
          label: label,
          selected: tool == value,
          onPressed: () => controller.setTool(value),
        );
    final buttons = <Widget>[
      toolButton(ReviewTool.select, KIcons.select, l10n.reviewToolSelect),
      if (controller.mode == ReviewMode.more)
        toolButton(ReviewTool.copyIn, KIcons.copyIn, l10n.reviewToolCopyIn),
      _ToolButton(
        key: const ValueKey('reviewMerge'),
        icon: KIcons.join,
        label: l10n.reviewMerge,
        onPressed: selectedCount >= 2 ? controller.merge : null,
      ),
      toolButton(ReviewTool.cut, KIcons.figureCut, l10n.reviewToolCut),
      toolButton(
          ReviewTool.tapFigures, KIcons.tapFigures, l10n.reviewToolTapFigures),
      if (tool == ReviewTool.tapFigures)
        KeyedSubtree(
          key: _toolEnd,
          child: _ToolButton(
            key: const ValueKey('reviewSeparate'),
            icon: KIcons.separate,
            label: l10n.reviewSeparate,
            onPressed:
                controller.seeds.isNotEmpty ? controller.separateSeeds : null,
          ),
        ),
      toolButton(ReviewTool.brushAdd, KIcons.brush, l10n.reviewToolBrushAdd),
      toolButton(
          ReviewTool.brushErase, KIcons.erase, l10n.reviewToolBrushErase),
      if (tool.isBrush)
        for (final (size, label) in [
          (BrushSize.small, l10n.reviewBrushSmall),
          (BrushSize.medium, l10n.reviewBrushMedium),
          (BrushSize.large, l10n.reviewBrushLarge),
        ])
          KeyedSubtree(
            key: size == BrushSize.large ? _toolEnd : null,
            child: _ToolButton(
              key: ValueKey('brush-${size.name}'),
              dot: 8 + size.screenRadius * 0.7,
              label: label,
              selected: controller.brushSize == size,
              onPressed: () => controller.setBrushSize(size),
            ),
          ),
      toolButton(
          ReviewTool.lassoAdd, KIcons.addCircle, l10n.reviewToolLassoAdd),
      toolButton(ReviewTool.lassoSubtract, KIcons.takeOut,
          l10n.reviewToolLassoSubtract),
      KeyedSubtree(
          key: _newFigure,
          child: toolButton(
              ReviewTool.lassoNew, KIcons.figureNew, l10n.reviewToolLassoNew)),
      _ToolButton(
        key: const ValueKey('reviewRefine'),
        icon: KIcons.refine,
        label: l10n.reviewRefine,
        onPressed: selectedCount == 1 ? controller.refine : null,
      ),
      _ToolButton(
        key: const ValueKey('reviewDelete'),
        icon: KIcons.figureNotAFigure,
        // The one wording wherever a cut-out is taken back (plan item-pages-and-links),
        // never an icon alone.
        label: l10n.notAFigure,
        onPressed: selectedCount >= 1 ? controller.delete : null,
      ),
    ];
    return Scrollbar(
      controller: _scroll,
      thumbVisibility: true,
      child: SingleChildScrollView(
        key: const ValueKey('reviewTools'),
        controller: _scroll,
        scrollDirection: axis,
        padding: const EdgeInsets.all(6),
        child: Flex(
          direction: axis,
          children: [
            for (final button in buttons)
              Padding(padding: const EdgeInsets.all(2), child: button),
          ],
        ),
      ),
    );
  }
}

/// One tool or action of the bar: a [DrawnTile] with the tool's drawn [icon] (a brush size:
/// a [dot] of its size) and its label; the chosen tool carries the look's mark; an action
/// that can't be taken now is faint and takes no taps.
class _ToolButton extends StatelessWidget {
  const _ToolButton({
    super.key,
    this.icon,
    this.dot,
    required this.label,
    required this.onPressed,
    this.selected,
  });

  final IconId? icon;

  /// The diameter of a filled dot shown in the icon's place.
  final double? dot;
  final String label;
  final VoidCallback? onPressed;

  /// For a tool: whether it is the chosen one; null for an action.
  final bool? selected;

  @override
  Widget build(BuildContext context) {
    final side = _ToolBar.extent(context);
    final enabled = onPressed != null;
    return Opacity(
      opacity: enabled ? 1 : 0.38,
      child: SizedBox(
        width: side,
        height: side,
        child: DrawnTile(
          label: label,
          icon: icon,
          picture: dot == null
              ? null
              : Center(
                  child: Container(
                    width: dot,
                    height: dot,
                    decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Theme.of(context).colorScheme.onSurface),
                  ),
                ),
          selected: selected,
          onTap: onPressed,
        ),
      ),
    );
  }
}
