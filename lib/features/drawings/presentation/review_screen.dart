// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_localizations.dart';
import '../domain/drawing.dart';
import '../domain/review.dart';
import 'drawings_providers.dart';
import 'review_canvas.dart';
import 'review_controller.dart';
import 'roles_panel.dart';
import 'role_tiles.dart';

/// The figure review: the found figures over each drawing, one drawing after another. The
/// family fixes them (merge, cut, brush, lasso, refine edge, remove, undo/redo), says what each
/// one is and saves them to the library; "Next" saves and goes on to the next drawing, the last
/// save closes the screen. The selected figure's role tiles are always in view (side panel on
/// tablets and in landscape, a row above the tools on phones in portrait); while some role is
/// only guessed, saving first shows "Check the roles". Leaving with unsaved changes (back,
/// system back) asks first.
class FigureReviewScreen extends ConsumerStatefulWidget {
  const FigureReviewScreen({super.key, required this.drawings});

  /// The drawings to review, in order (at least one).
  final List<Drawing> drawings;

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
      )..load();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _hasNext => _index + 1 < widget.drawings.length;

  /// While some role is only guessed: "Check the roles"; true to go on saving.
  Future<bool> _rolesChecked(ReviewController controller) async {
    if (!(controller.session?.hasGuessedRoles ?? false)) return true;
    final fine = await showDialog<bool>(
      context: context,
      builder: (context) => _RoleCheckDialog(controller: controller),
    );
    return fine == true && mounted && controller == _controller;
  }

  Future<void> _save() async {
    final controller = _controller;
    if (!await _rolesChecked(controller)) return;
    if (!await controller.save() || !mounted || controller != _controller) {
      return;
    }
    _skip();
  }

  /// Leaves the current drawing unsaved: on to the next one, or closes after the last.
  void _skip() {
    if (_hasNext) {
      final old = _controller;
      setState(() {
        _index++;
        _controller = _open(_index);
      });
      old.dispose();
    } else {
      Navigator.of(context).pop();
    }
  }

  /// Back with unsaved changes: save and leave, discard and leave, or stay.
  Future<void> _confirmLeave() async {
    final l10n = AppLocalizations.of(context);
    final choice = await showDialog<_Leave>(
      context: context,
      builder: (context) {
        const size = Size(120, 56);
        return AlertDialog(
          key: const ValueKey('reviewLeaveDialog'),
          title: Text(l10n.reviewLeaveTitle),
          content: Text(l10n.reviewLeaveMessage),
          actionsOverflowButtonSpacing: 8,
          actions: [
            TextButton(
              key: const ValueKey('reviewLeaveCancel'),
              onPressed: () => Navigator.of(context).pop(_Leave.cancel),
              style: TextButton.styleFrom(minimumSize: size),
              child: Text(l10n.cancel),
            ),
            OutlinedButton(
              key: const ValueKey('reviewLeaveDiscard'),
              onPressed: () => Navigator.of(context).pop(_Leave.discard),
              style: OutlinedButton.styleFrom(minimumSize: size),
              child: Text(l10n.reviewLeaveDiscard),
            ),
            FilledButton(
              key: const ValueKey('reviewLeaveSave'),
              onPressed: () => Navigator.of(context).pop(_Leave.save),
              style: FilledButton.styleFrom(minimumSize: size),
              child: Text(l10n.reviewLeaveSave),
            ),
          ],
        );
      },
    );
    if (!mounted) return;
    switch (choice) {
      case _Leave.save:
        final controller = _controller;
        if (await _rolesChecked(controller) &&
            await controller.save() &&
            mounted &&
            controller == _controller) {
          Navigator.of(context).pop();
        }
      case _Leave.discard:
        Navigator.of(context).pop();
      case _Leave.cancel || null:
        break;
    }
  }

  void _openRoles() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: RolesPanel(controller: _controller, showRole: false),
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
        final title = widget.drawings.length > 1
            ? l10n.reviewStep(_index + 1, widget.drawings.length)
            : l10n.reviewTitle;
        return PopScope<Object?>(
          // While saving, refining or finding figures, back waits: the work's end may close
          // the screen or change the figures.
          canPop: !controller.isDirty && controller.phase != ReviewPhase.busy,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && controller.phase == ReviewPhase.editing) {
              _confirmLeave();
            }
          },
          child: Scaffold(
            appBar: AppBar(
              title: Text(title),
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
                    label:
                        Text(_hasNext ? l10n.reviewSaveNext : l10n.reviewSave),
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
              child: _ToolBar(
                  controller: controller, axis: Axis.vertical, onRoles: null),
            ),
            const VerticalDivider(width: 1),
            Expanded(child: Column(children: [Expanded(child: canvas), hint])),
            const VerticalDivider(width: 1),
            SizedBox(
              width: tablet ? 340 : 300,
              child: RolesPanel(controller: controller),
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
                          child: RolesPanel(controller: controller)),
                    ],
                  )
                : canvas,
          ),
          hint,
          if (!tablet) ...[
            const Divider(height: 1),
            _RoleRow(controller: controller),
          ],
          const Divider(height: 1),
          SizedBox(
            height: 92,
            child: _ToolBar(
              controller: controller,
              axis: Axis.horizontal,
              onRoles: tablet ? null : _openRoles,
            ),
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

enum _Leave { save, discard, cancel }

/// Phones in portrait: the selected figure's role tiles above the tools, always in view (the
/// role is the main input for the AI, ADR-0011). Keeps its height without a selection, so the
/// canvas doesn't jump.
class _RoleRow extends StatelessWidget {
  const _RoleRow({required this.controller});

  final ReviewController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final figure = controller.session?.selectedFigure;
    return IgnorePointer(
      ignoring: controller.phase != ReviewPhase.editing,
      child: SizedBox(
        key: const ValueKey('roleRow'),
        height: 128,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
          child: figure == null
              ? Center(
                  child: Text(l10n.rolesNone,
                      key: const ValueKey('roleRowNone'),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleSmall),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: 52,
                      child: Row(children: [
                        const SizedBox(width: 4),
                        CircleAvatar(
                            radius: 8,
                            backgroundColor: reviewColorOf(figure.key)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(l10n.rolesHeading,
                                  key: const ValueKey('rolesHeading'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleSmall),
                              Text(l10n.rolesHint,
                                  key: const ValueKey('rolesHint'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall),
                            ],
                          ),
                        ),
                        if (figure.roleGuessed) const RoleGuessedChip(),
                      ]),
                    ),
                    RoleTiles(
                      role: figure.role,
                      compact: true,
                      onChanged: (role) => controller.setRole(figure.key, role),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// "Check the roles": every figure of the drawing with its role tiles, guessed ones marked.
/// "All fine" pops true (save); any tap changes that figure's role.
class _RoleCheckDialog extends StatelessWidget {
  const _RoleCheckDialog({required this.controller});

  final ReviewController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Dialog(
      key: const ValueKey('roleCheck'),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListenableBuilder(
          listenable: controller,
          builder: (context, _) {
            final figures = controller.session?.figures ?? const [];
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.roleCheckTitle,
                          style: theme.textTheme.headlineSmall),
                      const SizedBox(height: 8),
                      Text(l10n.roleCheckMessage),
                    ],
                  ),
                ),
                Flexible(
                  // A column, not a lazy list: a drawing has a handful of figures.
                  child: SingleChildScrollView(
                    key: const ValueKey('roleCheckList'),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(children: [
                      for (final figure in figures)
                        Padding(
                          key: ValueKey('roleCheckFigure-${figure.key}'),
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: _RoleCheckRow(
                              controller: controller, figure: figure),
                        ),
                    ]),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      TextButton(
                        key: const ValueKey('roleCheckBack'),
                        onPressed: () => Navigator.of(context).pop(false),
                        style: TextButton.styleFrom(
                            minimumSize: const Size(0, 56)),
                        child: Text(l10n.cancel),
                      ),
                      FilledButton.icon(
                        key: const ValueKey('roleCheckAllFine'),
                        onPressed: () => Navigator.of(context).pop(true),
                        icon: const Icon(Icons.check),
                        label: Text(l10n.roleCheckAllFine),
                        style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 56)),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// One figure in "Check the roles": its thumbnail ("guessed" under it if so) and its tiles,
/// side by side, or the tiles below on narrow screens so their labels stay readable.
class _RoleCheckRow extends StatelessWidget {
  const _RoleCheckRow({required this.controller, required this.figure});

  final ReviewController controller;
  final ReviewFigure figure;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final guessed = figure.roleGuessed
        ? Text(l10n.rolesGuessed,
            key: ValueKey('roleCheckGuessed-${figure.key}'),
            style: Theme.of(context).textTheme.labelSmall)
        : null;
    final tiles = RoleTiles(
      role: figure.role,
      keyPrefix: 'roleCheck-${figure.key}-',
      compact: true,
      onChanged: (role) => controller.setRole(figure.key, role),
    );
    final thumb = _FigureThumb(controller: controller, figure: figure);
    return LayoutBuilder(builder: (context, constraints) {
      if (constraints.maxWidth < 420) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              thumb,
              if (guessed != null) ...[const SizedBox(width: 8), guessed],
            ]),
            const SizedBox(height: 4),
            tiles,
          ],
        );
      }
      return Row(children: [
        Column(mainAxisSize: MainAxisSize.min, children: [
          thumb,
          if (guessed != null)
            Padding(padding: const EdgeInsets.only(top: 2), child: guessed),
        ]),
        const SizedBox(width: 8),
        Expanded(child: tiles),
      ]);
    });
  }
}

/// The part of the drawing a review figure covers, framed in the figure's colour.
class _FigureThumb extends StatelessWidget {
  const _FigureThumb({required this.controller, required this.figure});

  final ReviewController controller;
  final ReviewFigure figure;

  static const _size = 64.0;

  @override
  Widget build(BuildContext context) {
    final image = controller.image;
    final bytes = controller.drawingBytes;
    final box = figure.mask.bounds;
    Widget content = const SizedBox.shrink();
    if (image != null && bytes != null && box != null) {
      content = FittedBox(
        child: SizedBox(
          width: box.width.toDouble(),
          height: box.height.toDouble(),
          child: ClipRect(
            child: OverflowBox(
              alignment: Alignment.topLeft,
              minWidth: 0,
              minHeight: 0,
              maxWidth: double.infinity,
              maxHeight: double.infinity,
              child: Transform.translate(
                offset: Offset(-box.x.toDouble(), -box.y.toDouble()),
                child: SizedBox(
                  width: image.width.toDouble(),
                  height: image.height.toDouble(),
                  child: Image.memory(bytes,
                      fit: BoxFit.fill,
                      gaplessPlayback: true,
                      errorBuilder: (_, __, ___) =>
                          const ColoredBox(color: Colors.white)),
                ),
              ),
            ),
          ),
        ),
      );
    }
    return Container(
      width: _size,
      height: _size,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: reviewColorOf(figure.key), width: 3),
      ),
      child: content,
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
      null when session != null && session.figures.isEmpty =>
        l10n.reviewHintNoFigures,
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
        },
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Text(text,
          key: const ValueKey('reviewHint'),
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis),
    );
  }
}

/// The tools and actions as big icon buttons with labels, scrolling along [axis].
class _ToolBar extends StatelessWidget {
  const _ToolBar(
      {required this.controller, required this.axis, required this.onRoles});

  final ReviewController controller;
  final Axis axis;

  /// Opens the roles sheet (phones in portrait); null where the panel is always shown.
  final VoidCallback? onRoles;

  @override
  Widget build(BuildContext context) {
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
      if (onRoles != null)
        _ToolButton(
          key: const ValueKey('reviewRoles'),
          icon: Icons.badge,
          label: l10n.reviewRoles,
          onPressed: selectedCount == 1 ? onRoles : null,
        ),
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
        _ToolButton(
          key: const ValueKey('reviewSeparate'),
          icon: Icons.call_split,
          label: l10n.reviewSeparate,
          onPressed:
              controller.seeds.isNotEmpty ? controller.separateSeeds : null,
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
          _ToolButton(
            key: ValueKey('brush-${size.name}'),
            icon: Icons.circle,
            iconSize: 8 + size.screenRadius * 0.7,
            label: label,
            selected: controller.brushSize == size,
            onPressed: () => controller.setBrushSize(size),
          ),
      toolButton(ReviewTool.lassoAdd, Icons.add_circle_outline,
          l10n.reviewToolLassoAdd),
      toolButton(ReviewTool.lassoSubtract, Icons.remove_circle_outline,
          l10n.reviewToolLassoSubtract),
      toolButton(ReviewTool.lassoNew, Icons.gesture, l10n.reviewToolLassoNew),
      _ToolButton(
        key: const ValueKey('reviewRefine'),
        icon: Icons.auto_awesome,
        label: l10n.reviewRefine,
        onPressed: selectedCount == 1 ? controller.refine : null,
      ),
      _ToolButton(
        key: const ValueKey('reviewDelete'),
        icon: Icons.delete_outline,
        label: l10n.reviewDelete,
        onPressed: selectedCount >= 1 ? controller.delete : null,
      ),
    ];
    return SingleChildScrollView(
      key: const ValueKey('reviewTools'),
      scrollDirection: axis,
      padding: const EdgeInsets.all(6),
      child: Flex(
        direction: axis,
        children: [
          for (final button in buttons)
            Padding(padding: const EdgeInsets.all(2), child: button),
        ],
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
            width: 92,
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
                Text(label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .labelMedium
                        ?.copyWith(color: foreground)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
