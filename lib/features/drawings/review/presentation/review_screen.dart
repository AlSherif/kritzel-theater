// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/audio/audio.dart' show ScreenHint;
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/widgets/roomy_title.dart';
import '../../../../core/widgets/tile_label.dart';
import '../../../../core/widgets/full_sheet.dart';
import '../../library/library.dart';
import '../../ai_scan/ai_scan.dart';
import 'review_providers.dart';
import 'review_canvas.dart';
import 'review_controller.dart';
import 'figure_panel.dart';

/// The figure review: the found figures over each drawing, one drawing after another. The
/// family fixes them (merge, cut, brush, lasso, refine edge, remove, undo/redo), names them,
/// says how each one is drawn and saves them to the library; "Next" saves and goes on to the
/// next drawing, the last save closes the screen. The selected figure's name and orientation
/// are in a side panel on tablets and in landscape; on phones in portrait a compact row above
/// the tools shows its name and opens them in a sheet. The review asks nothing about roles: the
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

  /// Says what was saved (usability review U10). The app's messenger keeps the note on screen
  /// when the review closes. With [askAgain] (figures the AI found whose cut changed), the note
  /// offers "Ask the AI again" about them (plan ask-the-ai-again): never sent on its own, only
  /// on that tap, with the question, consent and progress of the figure page's button.
  void _showSaved(ReviewController controller,
      {List<Figure> askAgain = const []}) {
    final l10n = AppLocalizations.of(context);
    // The navigator outlives the review (its last save closes it), so the dialogs open there.
    final navigator = Navigator.of(context);
    final library = ref.read(drawingLibraryProvider);
    final analyzer = ref.read(drawingAnalyzerProvider);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          key: const ValueKey('reviewSaved'),
          content: Text(l10n.reviewSaved(controller.savedCount)),
          action: askAgain.isEmpty
              ? null
              : SnackBarAction(
                  key: const ValueKey('reviewSavedAskAgain'),
                  label: l10n.askAgainButton,
                  onPressed: () {
                    if (!navigator.mounted) return;
                    askAgainWithAi(navigator.context,
                        figures: askAgain,
                        analyzer: analyzer,
                        library: library);
                  },
                )));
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
        await Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
            builder: (_) => AiResultsPager(
                drawings: analysed,
                onMakeStageSet: widget.onMakeStageSet,
                then: widget.then)));
        return;
      }
    }
    if (!mounted) return;
    if (widget.then case final then?) {
      await Navigator.of(context)
          .pushReplacement(MaterialPageRoute<void>(builder: then));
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
    showFullSheet<void>(
      context,
      closeKey: 'figurePanelClose',
      builder: (context) => FigurePanel(controller: _controller),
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
        final bar = roomyTitle(context, Text(title),
            trailing: ScreenHint(id: 'review', text: l10n.hintReview));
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
          child: Scaffold(
            appBar: AppBar(
              title: bar.title,
              bottom: bar.bottom,
              actions: [
                IconButton(
                  key: const ValueKey('reviewUndo'),
                  tooltip: l10n.reviewUndo,
                  icon: const Icon(Icons.undo),
                  onPressed: editing && (session?.canUndo ?? false)
                      ? controller.undo
                      : null,
                ),
                IconButton(
                  key: const ValueKey('reviewRedo'),
                  tooltip: l10n.reviewRedo,
                  icon: const Icon(Icons.redo),
                  onPressed: editing && (session?.canRedo ?? false)
                      ? controller.redo
                      : null,
                ),
                PopupMenuButton<void>(
                  key: const ValueKey('reviewMenu'),
                  enabled: editing,
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      key: const ValueKey('reviewFindAgain'),
                      onTap: controller.findAgain,
                      child: ListTile(
                        leading: const Icon(Icons.auto_fix_high),
                        title: Text(l10n.reviewFindAgain),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilledButton.icon(
                    key: const ValueKey('reviewSave'),
                    onPressed: editing ? _save : null,
                    icon: Icon(_hasNext ? Icons.arrow_forward : Icons.check),
                    label: Text(_hasNext
                        ? l10n.reviewSaveNext
                        : more
                            ? l10n.reviewMoreSave
                            : l10n.reviewSave),
                    style:
                        FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                  ),
                ),
              ],
            ),
            body: SafeArea(child: _body(context, l10n, controller)),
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
                  children: [
                    OutlinedButton.icon(
                      key: const ValueKey('reviewRetry'),
                      onPressed: controller.load,
                      icon: const Icon(Icons.refresh),
                      label: Text(l10n.reviewRetry),
                      style: OutlinedButton.styleFrom(
                          minimumSize: const Size(120, 56)),
                    ),
                    FilledButton.icon(
                      key: const ValueKey('reviewSkip'),
                      onPressed: _skip,
                      icon: const Icon(Icons.skip_next),
                      label: Text(l10n.reviewSkip),
                      style: FilledButton.styleFrom(
                          minimumSize: const Size(120, 56)),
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
              color: Colors.white54,
              child: _progress(l10n.reviewWorking),
            ),
          ),
      ],
    );
    final hint = _HintLine(controller: controller);
    return LayoutBuilder(builder: (context, constraints) {
      final landscape = constraints.maxWidth > constraints.maxHeight * 1.2;
      final tablet = MediaQuery.sizeOf(context).shortestSide >= 600;
      if (landscape) {
        return Row(
          children: [
            SizedBox(
              width: 112,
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
      return Column(
        children: [
          Expanded(
            child: tablet
                ? Row(
                    children: [
                      Expanded(child: canvas),
                      const VerticalDivider(width: 1),
                      SizedBox(
                          width: 340,
                          child: FigurePanel(controller: controller)),
                    ],
                  )
                : canvas,
          ),
          hint,
          if (!tablet) ...[
            const Divider(height: 1),
            _FigureRow(controller: controller, onOpen: _openFigure),
          ],
          const Divider(height: 1),
          SizedBox(
            height: 92,
            child: _ToolBar(controller: controller, axis: Axis.horizontal),
          ),
        ],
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
                  CircleAvatar(
                      radius: 8, backgroundColor: reviewColorOf(figure.key)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(name.isEmpty ? l10n.figureUnnamed : name,
                        key: const ValueKey('figureRowName'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonalIcon(
                    key: const ValueKey('figureRowOpen'),
                    onPressed: onOpen,
                    icon: const Icon(Icons.edit),
                    label: Text(l10n.reviewFigureOpen),
                    style:
                        FilledButton.styleFrom(minimumSize: const Size(0, 56)),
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

/// The tools and actions as big icon buttons with labels, scrolling along [axis]. The scroll bar
/// always shows, and the buttons are sized so that a phone's row cuts the last visible one:
/// both tell that more tools follow (usability review U2). Choosing a tool with its own
/// controls ("Tap figures" → "Separate", a brush → its sizes) scrolls them into view.
class _ToolBar extends StatefulWidget {
  const _ToolBar({required this.controller, required this.axis});

  final ReviewController controller;
  final Axis axis;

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
    Widget toolButton(ReviewTool value, IconData icon, String label) =>
        _ToolButton(
          key: ValueKey('tool-${value.name}'),
          icon: icon,
          label: label,
          selected: tool == value,
          onPressed: () => controller.setTool(value),
        );
    final buttons = <Widget>[
      toolButton(ReviewTool.select, Icons.touch_app, l10n.reviewToolSelect),
      if (controller.mode == ReviewMode.more)
        toolButton(ReviewTool.copyIn, Icons.library_add, l10n.reviewToolCopyIn),
      _ToolButton(
        key: const ValueKey('reviewMerge'),
        icon: Icons.join_full,
        label: l10n.reviewMerge,
        onPressed: selectedCount >= 2 ? controller.merge : null,
      ),
      toolButton(ReviewTool.cut, Icons.content_cut, l10n.reviewToolCut),
      toolButton(
          ReviewTool.tapFigures, Icons.ads_click, l10n.reviewToolTapFigures),
      if (tool == ReviewTool.tapFigures)
        KeyedSubtree(
          key: _toolEnd,
          child: _ToolButton(
            key: const ValueKey('reviewSeparate'),
            icon: Icons.call_split,
            label: l10n.reviewSeparate,
            onPressed:
                controller.seeds.isNotEmpty ? controller.separateSeeds : null,
          ),
        ),
      toolButton(ReviewTool.brushAdd, Icons.brush, l10n.reviewToolBrushAdd),
      toolButton(ReviewTool.brushErase, Icons.auto_fix_normal,
          l10n.reviewToolBrushErase),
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
              icon: Icons.circle,
              iconSize: 8 + size.screenRadius * 0.7,
              label: label,
              selected: controller.brushSize == size,
              onPressed: () => controller.setBrushSize(size),
            ),
          ),
      toolButton(ReviewTool.lassoAdd, Icons.add_circle_outline,
          l10n.reviewToolLassoAdd),
      toolButton(ReviewTool.lassoSubtract, Icons.remove_circle_outline,
          l10n.reviewToolLassoSubtract),
      KeyedSubtree(
          key: _newFigure,
          child: toolButton(
              ReviewTool.lassoNew, Icons.gesture, l10n.reviewToolLassoNew)),
      _ToolButton(
        key: const ValueKey('reviewRefine'),
        icon: Icons.auto_awesome,
        label: l10n.reviewRefine,
        onPressed: selectedCount == 1 ? controller.refine : null,
      ),
      _ToolButton(
        key: const ValueKey('reviewDelete'),
        icon: Icons.delete_outline,
        // The one wording wherever a cut-out is taken back (plan item-pages-and-links).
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

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.selected = false,
    this.iconSize = 30,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool selected;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final enabled = onPressed != null;
    final foreground = !enabled
        ? colors.onSurface.withValues(alpha: 0.38)
        : selected
            ? colors.onPrimaryContainer
            : colors.onSurface;
    return Semantics(
      selected: selected,
      button: true,
      enabled: enabled,
      child: Material(
        color: selected ? colors.primaryContainer : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            // 84 + 4 padding: a 390–430 pt phone shows four and a half buttons.
            width: 84,
            height: 76,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  height: 32,
                  child: Center(
                      child: Icon(icon, size: iconSize, color: foreground)),
                ),
                const SizedBox(height: 4),
                // Large text shrinks to the button's height instead of overflowing (U16).
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SizedBox(
                      width: 80,
                      child: TileLabel(label,
                          style: Theme.of(context)
                              .textTheme
                              .labelMedium
                              ?.copyWith(color: foreground)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
