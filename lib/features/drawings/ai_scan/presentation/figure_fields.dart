// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show TagCategory, TagSet;

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/widgets/field_row.dart';
import '../../../../core/widgets/removable_chip.dart';
import '../../library/library.dart';
import '../domain/drawing_analyzer.dart' show canAssessFigure, canFindParts;
import '../domain/reassess_figure_use_case.dart' show Reassessed;
import 'ai_labels.dart';
import 'figure_parts_widgets.dart' show partLabel, partTooltip;
import 'light_fields.dart';
import 'parts_overlay.dart';

/// The AI's tags by category as chips with the category's localized label and each word shown
/// localized ([tagWordLabel]); a chip's ✕ removes the word ([onChanged] gets the rest). The
/// family's own tags are not here (`TagEditor`, never touched by the AI), nor the light and
/// glow words, which have fields of their own (`LightFields`, plan glow-tags).
class AiTagChips extends StatelessWidget {
  const AiTagChips({super.key, required this.tags, required this.onChanged});

  final TagSet tags;
  final ValueChanged<TagSet> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final categories = [
      for (final category in TagCategory.values)
        if (!TagCategory.lightCategories.contains(category)) category
    ];
    if (tags.extra.isEmpty && !categories.any(tags.words.containsKey)) {
      return Text(l10n.aiTagsNone, style: theme.textTheme.bodyMedium);
    }
    Widget line(String category, List<Widget> chips) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(category, style: theme.textTheme.labelLarge),
              ...chips,
            ],
          ),
        );
    Widget chip(String id, String label, TagSet without) => RemovableChip(
          key: ValueKey('aiTag-$id'),
          label: label,
          removeKey: ValueKey('aiTagRemove-$id'),
          removeTooltip: l10n.tagRemove(label),
          onRemove: () => onChanged(without),
        );
    return Column(
      key: const ValueKey('aiTags'),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final category in categories)
          if (tags.words[category] case final words?)
            line(tagCategoryLabel(l10n, category), [
              for (final word in words)
                chip(
                    '${category.name}-$word',
                    tagWordLabel(l10n, category, word),
                    tags.without(word, category: category)),
            ]),
        for (final MapEntry(key: id, value: words) in tags.extra.entries)
          line(id.isEmpty ? '' : id, [
            for (final word in words)
              chip('$id-$word', word, tags.without(word, extraId: id)),
          ]),
      ],
    );
  }
}

/// A figure's fields, shared by the library's figure sheet and the AI results (plan
/// ai-results-review, Decision 1), one [FieldRow] each, in this order: name, default role with
/// "makes sounds", orientation, size class, what it is, description, the AI's tags by category,
/// the parts (plan figure-parts), the measured colours (read-only). A background plate has only
/// its name and colours. Every field the AI set shows a small undo while it still holds the
/// AI's value ([AppliedFigure] of [applied], [StoredParts] of [partsRecord]), and after an undo
/// a redo back to the AI's value (plan ai-review-fixes, Decision 4); an edit, an undo or a redo
/// is the family's (the AI never overwrites it; finding parts again, asked for by the family,
/// replaces the parts).
///
/// Writes happen at once (a name when it is submitted or left, or when the fields close), through
/// the callbacks; without [onOrientation] or [onDescription] those rows are left out. A failed
/// write shows the value before again.
///
/// With [onAskAgain], a cut-out ends with "Ask the AI again" (plan ask-the-ai-again): the AI
/// looks at the figure as it is cut now, with its name, and the fields show its answer (applied
/// under the family's values) with the undo back to the values from before the AI.
class FigureFields extends StatefulWidget {
  const FigureFields({
    super.key,
    required this.figure,
    required this.onRename,
    required this.onDefaultRole,
    this.onOrientation,
    this.onDescription,
    this.description,
    this.applied,
    this.partsRecord,
    this.onFindParts,
    this.onAskAgain,
    this.colours = const [],
  });

  final Figure figure;

  /// Writes a new name (`''` clears it).
  final Future<void> Function(String name) onRename;

  /// Writes a new default role and "makes sounds".
  final Future<void> Function(DefaultRole role, bool makesSounds) onDefaultRole;

  /// Writes a new orientation.
  final Future<void> Function(FigureOrientation orientation)? onOrientation;

  /// Writes a new description (as the family's) and returns it as stored.
  final Future<FigureDescription> Function(FigureDescription description)?
      onDescription;

  /// The figure's description (null: none yet).
  final FigureDescription? description;

  /// What the AI scan set on this figure (null: nothing; no undo).
  final AppliedFigure? applied;

  /// The figure's parts record (null: its parts were never asked for; no undo of the parts).
  final StoredParts? partsRecord;

  /// Asks the AI for the figure's parts ("Find parts (AI)", with its question, consent and
  /// progress) and returns the stored record, or null if nothing was found (cancelled, failed).
  /// Null: no button (the parts are still shown).
  final Future<StoredParts?> Function()? onFindParts;

  /// Asks the AI again about the figure ("Ask the AI again", with its question, consent and
  /// progress) and returns the stored answer with the figure after it, or null if nothing was
  /// stored (cancelled, failed). Null: no button.
  final Future<Reassessed?> Function()? onAskAgain;

  /// Its measured main colours.
  final List<ColourShare> colours;

  @override
  State<FigureFields> createState() => _FigureFieldsState();
}

class _FigureFieldsState extends State<FigureFields> {
  late Figure _figure = widget.figure;
  late FigureDescription? _description = widget.description;
  late final _name = FieldText(widget.figure.name);
  late final _what = FieldText(widget.description?.what);
  late final _summary = FieldText(widget.description?.summary);
  // Only the newest write's failure shows the values before again.
  var _writes = 0;
  var _descriptionWrites = 0;
  var _closing = false;
  late StoredParts? _partsRecord = widget.partsRecord;

  /// What the AI last set ([FigureFields.applied], then an answer asked for here).
  late AppliedFigure? _applied = widget.applied;
  var _askingAgain = false;

  /// The rows (`FieldRow.id`) whose last change here was a redo: their undo is offered again.
  final _redone = <String>{};

  /// The part whose chip was tapped last (drawn strong on the sprite).
  int? _highlightedPart;
  var _findingParts = false;

  @override
  void didUpdateWidget(FigureFields old) {
    super.didUpdateWidget(old);
    if (!identical(old.figure, widget.figure)) {
      _figure = widget.figure;
      _name.show(widget.figure.name);
    }
    if (!identical(old.description, widget.description)) {
      _description = widget.description;
      _what.show(widget.description?.what);
      _summary.show(widget.description?.summary);
    }
    if (!identical(old.partsRecord, widget.partsRecord)) {
      _partsRecord = widget.partsRecord;
    }
    if (!identical(old.applied, widget.applied)) _applied = widget.applied;
  }

  @override
  void dispose() {
    // Closing keeps what was typed.
    _closing = true;
    _saveName();
    _saveText(FigureDescriptionField.what, _what);
    _saveText(FigureDescriptionField.summary, _summary);
    _name.dispose();
    _what.dispose();
    _summary.dispose();
    super.dispose();
  }

  void _set(VoidCallback change) {
    if (_closing) {
      change();
    } else {
      setState(change);
    }
  }

  void _failed() {
    showNote(context, AppLocalizations.of(context).actionFailed);
  }

  /// Shows [next] at once and writes it; a failure shows the figure before again.
  void _write(Figure next, Future<void> Function() write) {
    final previous = _figure;
    final serial = ++_writes;
    _set(() => _figure = next);
    write().catchError((Object _) {
      if (!mounted || serial != _writes) return;
      setState(() => _figure = previous);
      // A failed rename shows the name before (other writes leave the typing alone).
      if (next.name != previous.name) _name.show(previous.name);
      _failed();
    });
  }

  /// Marks row [id]'s change as a redo or not.
  void _mark(String id, bool redo) =>
      redo ? _redone.add(id) : _redone.remove(id);

  void _saveName() {
    final name = _name.takeChange();
    if (name == null) return;
    _mark('name', false);
    _write(_figure.withChanges(name: name, byFamily: true),
        () => widget.onRename(name));
  }

  /// Shows and writes [name] (an undo, or with [redo] the AI's name put back).
  void _putName(String? name, {bool redo = false}) {
    _mark('name', redo);
    _name.show(name);
    _write(_figure.withChanges(name: name ?? '', byFamily: true),
        () => widget.onRename(name ?? ''));
  }

  void _setRole(DefaultRole role, {bool? makesSounds, bool redo = false}) {
    if (role == _figure.defaultRole &&
        (makesSounds ?? _figure.makesSounds) == _figure.makesSounds) {
      return;
    }
    _mark('role', redo);
    final next = _figure.withChanges(
        defaultRole: role, makesSounds: makesSounds, byFamily: true);
    _write(
        next, () => widget.onDefaultRole(next.defaultRole, next.makesSounds));
  }

  void _setOrientation(FigureOrientation orientation, {bool redo = false}) {
    final write = widget.onOrientation;
    if (write == null || orientation == _figure.orientation) return;
    _mark('orientation', redo);
    _write(_figure.withChanges(orientation: orientation, byFamily: true),
        () => write(orientation));
  }

  /// Writes [next] as the family's change of [field] ([redo]: the AI's value put back).
  void _describe(FigureDescriptionField field, FigureDescription next,
      {bool redo = false, String? row}) {
    final write = widget.onDescription;
    if (write == null) return;
    _mark(row ?? field.name, redo);
    final previous = _description;
    final serial = ++_descriptionWrites;
    _set(() => _description =
        next.copyWith(editedByFamily: {...next.editedByFamily, field}));
    write(next).then((stored) {
      if (mounted && serial == _descriptionWrites) {
        setState(() => _description = stored);
      }
    }, onError: (Object _) {
      if (!mounted || serial != _descriptionWrites) return;
      // Only the written field goes back: text typed meanwhile in another field stays (code
      // review of PR #86).
      setState(() => _description = _reverted(field, previous));
      if (field == FigureDescriptionField.what) _what.show(previous?.what);
      if (field == FigureDescriptionField.summary) {
        _summary.show(previous?.summary);
      }
      _failed();
    });
  }

  /// The shown description with [field] (value and family mark) as in [previous].
  FigureDescription? _reverted(
      FigureDescriptionField field, FigureDescription? previous) {
    final current = _description;
    if (current == null) return previous;
    return current.withFieldFrom(field, previous).copyWith(editedByFamily: {
      for (final f in current.editedByFamily)
        if (f != field) f,
      if (previous?.editedByFamily.contains(field) ?? false) field,
    });
  }

  FigureDescription get _base =>
      _description ?? FigureDescription(source: DescriptionSource.family);

  void _setField(FigureDescriptionField field, FigureDescription from) =>
      _describe(field, _base.withFieldFrom(field, from));

  void _saveText(FigureDescriptionField field, FieldText text) {
    final value = text.takeChange();
    if (value == null) return;
    final from = FigureDescription(
      what: field == FigureDescriptionField.what && value.isNotEmpty
          ? value
          : null,
      summary: field == FigureDescriptionField.summary && value.isNotEmpty
          ? value
          : null,
      source: DescriptionSource.family,
    );
    _setField(field, from);
  }

  /// Asks for the parts and shows them once stored (the library wrote them as the AI's, the
  /// other fields as they were).
  Future<void> _findParts() async {
    final find = widget.onFindParts;
    if (find == null || _findingParts) return;
    setState(() => _findingParts = true);
    StoredParts? record;
    try {
      record = await find();
    } on Object {
      record = null;
    }
    if (!mounted) return;
    setState(() {
      _findingParts = false;
      if (record == null) return;
      _partsRecord = record;
      _highlightedPart = null;
      _mark(FigureDescriptionField.parts.name, false);
      final base = _base;
      _description = base
          .withFieldFrom(
              FigureDescriptionField.parts,
              FigureDescription(
                  parts: record.result.parts,
                  mouth: record.result.mouth,
                  source: DescriptionSource.ai))
          .copyWith(editedByFamily: {
        for (final f in base.editedByFamily)
          if (f != FigureDescriptionField.parts) f,
      });
    });
  }

  /// Asks the AI again and shows its answer once stored (the library applied it under the
  /// family's values; the undo follows it from now on).
  Future<void> _askAgain() async {
    final ask = widget.onAskAgain;
    if (ask == null || _askingAgain) return;
    // What was typed and not yet saved goes with the request.
    _saveName();
    _saveText(FigureDescriptionField.what, _what);
    _saveText(FigureDescriptionField.summary, _summary);
    setState(() => _askingAgain = true);
    Reassessed? result;
    try {
      result = await ask();
    } on Object {
      result = null;
    }
    if (!mounted) return;
    setState(() {
      _askingAgain = false;
      if (result == null) return;
      _applied = result.record.applied;
      _redone.clear();
      _figure = result.figure;
      _name.show(result.figure.name);
      _description = result.description;
      _what.show(result.description?.what);
      _summary.show(result.description?.summary);
    });
  }

  Widget _askAgainRow(BuildContext context, AppLocalizations l10n) {
    if (!canAssessFigure(_figure)) {
      return Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Text(l10n.askAgainTooSmall(AnalysisLimits.minPartsLongSide),
            key: const ValueKey('figureAskAgainTooSmall'),
            style: Theme.of(context).textTheme.bodyMedium),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: KritzelButton(
        key: const ValueKey('figureAskAgain'),
        label: l10n.askAgainButton,
        icon: KIcons.ai,
        rank: ActionRank.secondary,
        // While the question, consent and progress are open, the button waits.
        onPressed: _askingAgain ? null : _askAgain,
      ),
    );
  }

  /// Removes part [index] and offers to put it back (plan exploration-fixes, Decision 5): the
  /// snack bar's "Undo" writes the parts back as they were before this removal, while it shows.
  void _removePart(int index) {
    final parts = _description?.parts ?? const [];
    final mouth = _description?.mouth;
    if (index >= parts.length) return;
    // Whether the parts' undo to the AI's answer was offered before the removal: the put-back
    // offers it again (it counts like a redo, plan ai-review-fixes, Decision 4).
    final aiUndoBefore = _undoParts() != null;
    _highlightedPart = null;
    _setField(
        FigureDescriptionField.parts,
        FigureDescription(
            parts: withoutPart(parts, index),
            mouth: mouth,
            source: DescriptionSource.family));
    final l10n = AppLocalizations.of(context);
    showNote(context, l10n.partRemoved,
        key: const ValueKey('figurePartRemoved'),
        action: ActionSpec(
          key: const ValueKey('figurePartRemovedUndo'),
          label: l10n.partRemovedUndo,
          rank: ActionRank.secondary,
          onPressed: () {
            if (!mounted) return;
            _highlightedPart = null;
            _describe(
                FigureDescriptionField.parts,
                _base.withFieldFrom(
                    FigureDescriptionField.parts,
                    FigureDescription(
                        parts: parts,
                        mouth: _description?.mouth,
                        source: DescriptionSource.family)),
                redo: aiUndoBefore);
          },
        ));
  }

  /// Removes the mouth (a family edit of the parts field, plan mouths) and offers to put it
  /// back while the snack bar shows, like a part.
  void _removeMouth() {
    final mouth = _description?.mouth;
    if (mouth == null) return;
    final aiUndoBefore = _undoParts() != null;
    _highlightedPart = null;
    _setField(
        FigureDescriptionField.parts,
        FigureDescription(
            parts: _description?.parts ?? const [],
            source: DescriptionSource.family));
    final l10n = AppLocalizations.of(context);
    showNote(context, l10n.mouthRemoved,
        key: const ValueKey('figureMouthRemoved'),
        action: ActionSpec(
          key: const ValueKey('figureMouthRemovedUndo'),
          label: l10n.partRemovedUndo,
          rank: ActionRank.secondary,
          onPressed: () {
            if (!mounted) return;
            _highlightedPart = null;
            _describe(
                FigureDescriptionField.parts,
                _base.withFieldFrom(
                    FigureDescriptionField.parts,
                    FigureDescription(
                        parts: _description?.parts ?? const [],
                        mouth: mouth,
                        source: DescriptionSource.family)),
                redo: aiUndoBefore);
          },
        ));
  }

  VoidCallback? _undoParts() {
    final record = _partsRecord;
    final current = _description;
    if (record == null ||
        current == null ||
        !record.canUndo(current,
            afterRedo: _redone.contains(FigureDescriptionField.parts.name))) {
      return null;
    }
    return () {
      _highlightedPart = null;
      _describe(FigureDescriptionField.parts, record.undone(current));
    };
  }

  VoidCallback? _redoParts() {
    final record = _partsRecord;
    final current = _description;
    if (record == null || current == null || !record.canRedo(current)) {
      return null;
    }
    return () {
      _highlightedPart = null;
      _describe(FigureDescriptionField.parts, record.redone(current),
          redo: true);
    };
  }

  Widget _partsRow(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    final figure = _figure;
    final parts = _description?.parts ?? const [];
    final mouth = _description?.mouth;
    final find = widget.onFindParts;
    final allowed = canFindParts(figure);
    // While the question, consent and progress are open, the buttons wait.
    final onFind = _findingParts ? null : _findParts;
    if (parts.isEmpty && mouth == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
              allowed
                  ? l10n.figurePartsNone
                  : l10n.figurePartsTooSmall(AnalysisLimits.minPartsLongSide),
              key:
                  ValueKey(allowed ? 'figurePartsNone' : 'figurePartsTooSmall'),
              style: theme.textTheme.bodyMedium),
          if (find != null && allowed) ...[
            const SizedBox(height: 8),
            KritzelButton(
              key: const ValueKey('figureFindParts'),
              label: l10n.figureFindParts,
              icon: KIcons.ai,
              rank: ActionRank.secondary,
              onPressed: onFind,
            ),
          ],
        ],
      );
    }
    final highlighted = _highlightedPart;
    return Column(
      key: const ValueKey('figureParts'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 180,
          child: PartsOverlay(
              figure: figure,
              parts: parts,
              mouth: mouth,
              highlighted: highlighted == mouthHighlighted && mouth != null ||
                      highlighted != null &&
                          highlighted >= 0 &&
                          highlighted < parts.length
                  ? highlighted
                  : null),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < parts.length; i++)
              Tooltip(
                message: partTooltip(l10n, parts, i),
                child: RemovableChip(
                  key: ValueKey('figurePart-$i'),
                  avatar: CircleAvatar(backgroundColor: partColour(i)),
                  label: partLabel(l10n, parts, i),
                  selected: highlighted == i,
                  onSelected: (on) =>
                      setState(() => _highlightedPart = on ? i : null),
                  removeKey: ValueKey('figurePartRemove-$i'),
                  removeTooltip: l10n.partRemove(partLabel(l10n, parts, i)),
                  onRemove: () => _removePart(i),
                ),
              ),
            if (mouth != null)
              Tooltip(
                message: l10n.mouthTooltip,
                child: RemovableChip(
                  key: const ValueKey('figureMouth'),
                  avatar: const CircleAvatar(backgroundColor: mouthColour),
                  label: l10n.mouthLabel,
                  selected: highlighted == mouthHighlighted,
                  onSelected: (on) => setState(
                      () => _highlightedPart = on ? mouthHighlighted : null),
                  removeKey: const ValueKey('figureMouthRemove'),
                  removeTooltip: l10n.partRemove(l10n.mouthLabel),
                  onRemove: _removeMouth,
                ),
              ),
          ],
        ),
        Row(children: [
          Expanded(
            child: Text(l10n.figurePartsSuggested,
                style: theme.textTheme.bodySmall),
          ),
          if (find != null && allowed)
            PopupMenuButton<String>(
              key: const ValueKey('figurePartsMenu'),
              tooltip: l10n.figurePartsMenu,
              enabled: onFind != null,
              icon: const DrawnIcon(KIcons.more, size: 28),
              onSelected: (_) => onFind?.call(),
              itemBuilder: (context) => [
                PopupMenuItem(
                  key: const ValueKey('figureFindPartsAgain'),
                  value: 'again',
                  height: 56,
                  child: Text(l10n.figureFindPartsAgain),
                ),
              ],
            ),
        ]),
      ],
    );
  }

  /// [undo] while [field] (row [id]) holds the AI's value.
  VoidCallback? _undo(FigureField field, String id, VoidCallback undo) =>
      _applied?.canUndo(_figure, field, afterRedo: _redone.contains(id)) ??
              false
          ? undo
          : null;

  /// [redo] while [field] holds the value from before the AI.
  VoidCallback? _redo(FigureField field, VoidCallback redo) =>
      _applied?.canRedo(_figure, field) ?? false ? redo : null;

  VoidCallback? _undoDescription(FigureDescriptionField field) {
    final applied = _applied;
    final current = _description;
    if (applied == null ||
        current == null ||
        !applied.canUndoDescription(current, field,
            afterRedo: _redone.contains(field.name))) {
      return null;
    }
    return () {
      final undone = applied.undoneDescription(current, field);
      _showText(field, undone);
      _describe(field, undone);
    };
  }

  VoidCallback? _redoDescription(FigureDescriptionField field) {
    final applied = _applied;
    final current = _description;
    if (applied == null ||
        current == null ||
        !applied.canRedoDescription(current, field)) {
      return null;
    }
    return () {
      final redone = applied.redoneDescription(current, field);
      _showText(field, redone);
      _describe(field, redone, redo: true);
    };
  }

  /// Shows [field] of [description] in its text field, if it has one.
  void _showText(FigureDescriptionField field, FigureDescription description) {
    if (field == FigureDescriptionField.what) _what.show(description.what);
    if (field == FigureDescriptionField.summary) {
      _summary.show(description.summary);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final figure = _figure;
    final applied = _applied;
    final description = _description;
    final roleRedone = _redone.contains('role');
    final roleUndo = applied != null &&
        (applied.canUndo(figure, FigureField.defaultRole,
                afterRedo: roleRedone) ||
            applied.canUndo(figure, FigureField.makesSounds,
                afterRedo: roleRedone));
    final roleRedo = applied != null &&
        !roleUndo &&
        (applied.canRedo(figure, FigureField.defaultRole) ||
            applied.canRedo(figure, FigureField.makesSounds));
    return Column(
      key: const ValueKey('figureFields'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // The cut assist cut it from the AI scan's box (plan scan-follow-ups): the review's
        // sparkle, stored with the figure; nothing to change here.
        if (figure.foundByAi)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              key: const ValueKey('figureFoundByAi'),
              children: [
                const DrawnIcon(KIcons.ai, size: 28),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(l10n.reviewFoundByAiBadge,
                      style: Theme.of(context).textTheme.titleSmall),
                ),
              ],
            ),
          ),
        FieldRow(
          id: 'name',
          label: l10n.figureNameLabel,
          onUndo: _undo(
              FigureField.name,
              'name',
              () =>
                  _putName(applied!.beforeValue(FigureField.name) as String?)),
          onRedo: _redo(
              FigureField.name,
              () => _putName(applied!.redone(FigureField.name) as String?,
                  redo: true)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              FieldTextInput(
                inputKey: const ValueKey('figureName'),
                text: _name,
                limit: typedNameLimit(null),
                hint: figure.isPlate
                    ? l10n.figureBackgroundBadge
                    : roleLabel(l10n, figure.defaultRole),
                onSave: _saveName,
                prefix: Tooltip(
                  message: figure.isPlate
                      ? l10n.figureBackgroundBadge
                      : roleLabel(l10n, figure.defaultRole),
                  child: DrawnIcon(
                      figure.isPlate
                          ? KIcons.background
                          : roleIcon(figure.defaultRole),
                      key: const ValueKey('figureSheetRole'),
                      size: 32),
                ),
              ),
              // The AI scan's name, until the family types their own (plan ai-scan).
              if (figure.namedByAi)
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _name.controller,
                  builder: (context, value, _) =>
                      value.text.trim() == figure.name
                          ? Padding(
                              padding: const EdgeInsets.only(left: 44),
                              child: Text(l10n.figureNamedByAi,
                                  key: const ValueKey('figureNamedByAi'),
                                  style: Theme.of(context).textTheme.bodySmall),
                            )
                          : const SizedBox.shrink(),
                ),
            ],
          ),
        ),
        if (!figure.isPlate) ...[
          FieldRow(
            id: 'role',
            label: l10n.figureDefaultRoleHint,
            onUndo: roleUndo
                ? () => _setRole(
                      applied.canUndo(figure, FigureField.defaultRole,
                              afterRedo: roleRedone)
                          ? applied.beforeValue(FigureField.defaultRole)!
                              as DefaultRole
                          : figure.defaultRole,
                      makesSounds: applied.canUndo(
                              figure, FigureField.makesSounds,
                              afterRedo: roleRedone)
                          ? applied.beforeValue(FigureField.makesSounds)!
                              as bool
                          : figure.makesSounds,
                    )
                : null,
            onRedo: roleRedo
                ? () => _setRole(
                      applied.canRedo(figure, FigureField.defaultRole)
                          ? applied.redone(FigureField.defaultRole)!
                              as DefaultRole
                          : figure.defaultRole,
                      makesSounds:
                          applied.canRedo(figure, FigureField.makesSounds)
                              ? applied.redone(FigureField.makesSounds)! as bool
                              : figure.makesSounds,
                      redo: true,
                    )
                : null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                DefaultRoleTiles(
                    role: figure.defaultRole,
                    onChanged: (role) => _setRole(role)),
                SwitchListTile(
                  key: const ValueKey('figureMakesSounds'),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  minTileHeight: 56,
                  title: Text(l10n.stageSetMakesSounds),
                  secondary: const DrawnIcon(KIcons.speaks, size: 28),
                  value: figure.makesSounds,
                  onChanged: (on) =>
                      _setRole(figure.defaultRole, makesSounds: on),
                ),
              ],
            ),
          ),
          if (widget.onOrientation != null)
            FieldRow(
              id: 'orientation',
              label: l10n.rolesView,
              onUndo: _undo(
                  FigureField.orientation,
                  'orientation',
                  () => _setOrientation(
                      applied!.beforeValue(FigureField.orientation)!
                          as FigureOrientation)),
              onRedo: _redo(
                  FigureField.orientation,
                  () => _setOrientation(
                      applied!.redone(FigureField.orientation)!
                          as FigureOrientation,
                      redo: true)),
              child: OrientationChoice(
                orientation: figure.orientation,
                thumb: SizedBox.square(
                    dimension: 56, child: FigureSprite(figure: figure.id)),
                onChanged: _setOrientation,
              ),
            ),
          if (widget.onDescription != null) ...[
            FieldRow(
              id: 'sizeClass',
              label: l10n.figureSizeLabel,
              onUndo: _undoDescription(FigureDescriptionField.sizeClass),
              onRedo: _redoDescription(FigureDescriptionField.sizeClass),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final size in SizeClass.values)
                    ChoiceChip(
                      key: ValueKey('sizeClass-${size.name}'),
                      label: Text(sizeClassLabel(l10n, size),
                          style: Theme.of(context).textTheme.titleSmall),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 8),
                      selected: description?.sizeClass == size,
                      // Tapping the chosen size again clears it.
                      onSelected: (on) => _setField(
                          FigureDescriptionField.sizeClass,
                          FigureDescription(
                              sizeClass: on ? size : null,
                              source: DescriptionSource.family)),
                    ),
                ],
              ),
            ),
            FieldRow(
              id: 'what',
              label: l10n.figureWhatLabel,
              onUndo: _undoDescription(FigureDescriptionField.what),
              onRedo: _redoDescription(FigureDescriptionField.what),
              child: FieldTextInput(
                inputKey: const ValueKey('figureWhat'),
                text: _what,
                limit: AnalysisLimits.askedWhatLength,
                onSave: () => _saveText(FigureDescriptionField.what, _what),
              ),
            ),
            FieldRow(
              id: 'summary',
              label: l10n.descriptionLabel,
              onUndo: _undoDescription(FigureDescriptionField.summary),
              onRedo: _redoDescription(FigureDescriptionField.summary),
              child: FieldTextInput(
                inputKey: const ValueKey('figureSummary'),
                text: _summary,
                limit: AnalysisLimits.askedSummaryLength,
                multiline: true,
                onSave: () =>
                    _saveText(FigureDescriptionField.summary, _summary),
              ),
            ),
            FieldRow(
              id: 'tags',
              label: l10n.aiTagsLabel,
              onUndo: _undoDescription(FigureDescriptionField.tags),
              onRedo: _redoDescription(FigureDescriptionField.tags),
              child: AiTagChips(
                tags: description?.tags ?? TagSet.empty,
                onChanged: (tags) => _setField(
                    FigureDescriptionField.tags,
                    FigureDescription(
                        tags: tags, source: DescriptionSource.family)),
              ),
            ),
            LightFields(
              tags: description?.tags ?? TagSet.empty,
              description: description,
              applied: _applied,
              redone: _redone,
              onChanged: (tags, {required row, redo = false}) => _describe(
                  FigureDescriptionField.tags,
                  _base.withFieldFrom(
                      FigureDescriptionField.tags,
                      FigureDescription(
                          tags: tags, source: DescriptionSource.family)),
                  redo: redo,
                  row: row),
            ),
            FieldRow(
              id: 'parts',
              label: l10n.figurePartsLabel,
              onUndo: _undoParts(),
              onRedo: _redoParts(),
              child: _partsRow(context, l10n),
            ),
          ],
        ],
        if (widget.colours.isNotEmpty) ColourSwatches(colours: widget.colours),
        if (widget.onAskAgain != null && !figure.isPlate)
          _askAgainRow(context, l10n),
      ],
    );
  }
}

/// A figure's main colours: one drawn swatch per colour word, each word once (exploration
/// U31: two shades the same word names showed as "Black Black"), at most [maxMainColours].
/// A word's swatch is its largest share, the first in [colours]' order.
class ColourSwatches extends StatelessWidget {
  const ColourSwatches({super.key, required this.colours});

  final List<ColourShare> colours;

  /// [colours] with each colour word once, the first of each kept, at most [maxMainColours].
  static List<ColourShare> distinct(List<ColourShare> colours) {
    final seen = <ColourWord>{};
    return [
      for (final colour in colours)
        if (seen.add(colour.word)) colour,
    ].take(maxMainColours).toList();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      key: const ValueKey('figureColours'),
      padding: const EdgeInsets.only(top: 8),
      child: Semantics(
        label: l10n.figureColours,
        child: Wrap(
          spacing: 16,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(l10n.figureColours, style: theme.textTheme.titleSmall),
            for (final (i, colour) in distinct(colours).indexed)
              Row(
                key: ValueKey('figureColour-$i'),
                mainAxisSize: MainAxisSize.min,
                children: [
                  CustomPaint(
                    size: const Size.square(34),
                    painter: _SwatchPainter(
                        Color(colour.argb), theme.colorScheme.onSurface, i),
                  ),
                  const SizedBox(width: 6),
                  Text(colourWordLabel(l10n, colour.word),
                      style: theme.textTheme.bodyLarge),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// A dab of colour as a hand would leave it: an uneven blob with a thin outline in the
/// look's ink, so a white or a very pale colour still shows on the paper.
class _SwatchPainter extends CustomPainter {
  const _SwatchPainter(this.colour, this.ink, this.turn);

  final Color colour, ink;

  /// Which way the blob is turned, so three in a row don't look stamped.
  final int turn;

  static const _radii = [1.0, 0.86, 0.96, 0.82, 0.98, 0.9, 0.84, 0.94];

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 1.5;
    Offset at(int i) {
      final k = (i + turn * 3) % _radii.length;
      final angle = 2 * math.pi * i / _radii.length;
      return centre +
          Offset(math.cos(angle), math.sin(angle)) * (r * _radii[k]);
    }

    Offset between(int i) => (at(i) + at(i + 1)) / 2;
    final blob = Path()..moveTo(between(0).dx, between(0).dy);
    for (var i = 1; i <= _radii.length; i++) {
      final corner = at(i), next = between(i);
      blob.quadraticBezierTo(corner.dx, corner.dy, next.dx, next.dy);
    }
    blob.close();
    canvas
      ..drawPath(blob, Paint()..color = colour)
      ..drawPath(
          blob,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..strokeJoin = StrokeJoin.round
            ..color = ink.withValues(alpha: 0.7));
  }

  @override
  bool shouldRepaint(_SwatchPainter old) =>
      old.colour != colour || old.ink != ink || old.turn != turn;
}

/// The localized colour word.
String colourWordLabel(AppLocalizations l10n, ColourWord word) =>
    switch (word) {
      ColourWord.red => l10n.colourRed,
      ColourWord.orange => l10n.colourOrange,
      ColourWord.yellow => l10n.colourYellow,
      ColourWord.green => l10n.colourGreen,
      ColourWord.blue => l10n.colourBlue,
      ColourWord.purple => l10n.colourPurple,
      ColourWord.pink => l10n.colourPink,
      ColourWord.brown => l10n.colourBrown,
      ColourWord.black => l10n.colourBlack,
      ColourWord.grey => l10n.colourGrey,
      ColourWord.white => l10n.colourWhite,
    };
