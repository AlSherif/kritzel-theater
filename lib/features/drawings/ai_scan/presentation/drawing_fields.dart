// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';
import 'package:kritzel_theater/features/resources/resources.dart' show TagSet;

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/widgets/field_row.dart';
import '../../library/library.dart';
import 'figure_fields.dart';

/// A picture's fields in the AI results (plan ai-results-review, Decision 1), built from the
/// same rows as [FigureFields]: title, description, the AI's tags by category, the title for a
/// stage set and where it takes place. Each field the AI set shows a small undo while it still
/// holds the AI's value ([AppliedAnalysis.canUndoDrawing] of [applied]), and after an undo a
/// redo back to the AI's value ([AppliedAnalysis.canRedoDrawing]; plan ai-review-fixes); an
/// edit, an undo or a redo is the family's. Writes happen at once through [onDescription] (texts when submitted, left or
/// when the fields close); a failed write shows the value before again.
class DrawingFields extends StatefulWidget {
  const DrawingFields({
    super.key,
    required this.description,
    required this.onDescription,
    this.applied,
  });

  /// The picture's description (null: none yet).
  final DrawingDescription? description;

  /// What the AI scan applied (null: no undo).
  final AppliedAnalysis? applied;

  /// Writes a new description (as the family's) and returns it as stored.
  final Future<DrawingDescription> Function(DrawingDescription description)
      onDescription;

  @override
  State<DrawingFields> createState() => _DrawingFieldsState();
}

class _DrawingFieldsState extends State<DrawingFields> {
  late DrawingDescription? _description = widget.description;
  late final Map<DrawingDescriptionField, FieldText> _texts = {
    for (final field in _textFields)
      field: FieldText(_textOf(_description, field)),
  };
  var _writes = 0;
  var _closing = false;

  /// The fields whose last change here was a redo: their undo is offered again.
  final _redone = <DrawingDescriptionField>{};

  static const _textFields = [
    DrawingDescriptionField.title,
    DrawingDescriptionField.summary,
    DrawingDescriptionField.stageSetTitle,
    DrawingDescriptionField.setting,
  ];

  static String? _textOf(
          DrawingDescription? description, DrawingDescriptionField field) =>
      switch (field) {
        DrawingDescriptionField.title => description?.title,
        DrawingDescriptionField.summary => description?.summary,
        DrawingDescriptionField.stageSetTitle => description?.stageSetTitle,
        DrawingDescriptionField.setting => description?.setting,
        DrawingDescriptionField.tags => null,
      };

  @override
  void didUpdateWidget(DrawingFields old) {
    super.didUpdateWidget(old);
    if (!identical(old.description, widget.description)) {
      _description = widget.description;
      _showTexts(_description);
    }
  }

  void _showTexts(DrawingDescription? description) {
    for (final MapEntry(key: field, value: text) in _texts.entries) {
      text.show(_textOf(description, field));
    }
  }

  @override
  void dispose() {
    // Closing keeps what was typed.
    _closing = true;
    for (final field in _textFields) {
      _saveText(field);
    }
    for (final text in _texts.values) {
      text.dispose();
    }
    super.dispose();
  }

  /// Writes [next] as the family's change of [field] ([redo]: the AI's value put back).
  void _describe(DrawingDescriptionField field, DrawingDescription next,
      {bool redo = false}) {
    redo ? _redone.add(field) : _redone.remove(field);
    final previous = _description;
    final serial = ++_writes;
    void show() => _description =
        next.copyWith(editedByFamily: {...next.editedByFamily, field});
    _closing ? show() : setState(show);
    widget.onDescription(next).then((stored) {
      if (mounted && serial == _writes) setState(() => _description = stored);
    }, onError: (Object _) {
      if (!mounted || serial != _writes) return;
      // Only the written field goes back: text typed meanwhile in another field stays (code
      // review of PR #86).
      setState(() {
        final current = _description;
        _description = current == null
            ? previous
            : current.withFieldFrom(field, previous).copyWith(editedByFamily: {
                for (final f in current.editedByFamily)
                  if (f != field) f,
                if (previous?.editedByFamily.contains(field) ?? false) field,
              });
      });
      _texts[field]?.show(_textOf(previous, field));
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).actionFailed)));
    });
  }

  void _setField(DrawingDescriptionField field, DrawingDescription from) =>
      _describe(
          field,
          (_description ?? DrawingDescription(source: DescriptionSource.family))
              .withFieldFrom(field, from));

  void _saveText(DrawingDescriptionField field) {
    final value = _texts[field]!.takeChange();
    if (value == null) return;
    String? of(DrawingDescriptionField f) =>
        f == field && value.isNotEmpty ? value : null;
    _setField(
        field,
        DrawingDescription(
          title: of(DrawingDescriptionField.title),
          summary: of(DrawingDescriptionField.summary),
          stageSetTitle: of(DrawingDescriptionField.stageSetTitle),
          setting: of(DrawingDescriptionField.setting),
          source: DescriptionSource.family,
        ));
  }

  VoidCallback? _undo(DrawingDescriptionField field) {
    final applied = widget.applied;
    final current = _description;
    if (applied == null ||
        current == null ||
        !applied.canUndoDrawing(current, field,
            afterRedo: _redone.contains(field))) {
      return null;
    }
    return () {
      final undone = applied.undoneDrawing(current, field);
      _texts[field]?.show(_textOf(undone, field));
      _describe(field, undone);
    };
  }

  VoidCallback? _redo(DrawingDescriptionField field) {
    final applied = widget.applied;
    final current = _description;
    if (applied == null ||
        current == null ||
        !applied.canRedoDrawing(current, field)) {
      return null;
    }
    return () {
      final redone = applied.redoneDrawing(current, field);
      _texts[field]?.show(_textOf(redone, field));
      _describe(field, redone, redo: true);
    };
  }

  Widget _text(DrawingDescriptionField field, String label, int limit,
          {bool multiline = false}) =>
      FieldRow(
        id: field.name,
        label: label,
        onUndo: _undo(field),
        onRedo: _redo(field),
        child: FieldTextInput(
          inputKey: ValueKey('drawingField-${field.name}'),
          text: _texts[field]!,
          limit: limit,
          multiline: multiline,
          onSave: () => _saveText(field),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      key: const ValueKey('drawingFields'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _text(DrawingDescriptionField.title, l10n.drawingTitleLabel,
            AnalysisLimits.askedTitleLength),
        _text(DrawingDescriptionField.summary, l10n.descriptionLabel,
            AnalysisLimits.askedSummaryLength,
            multiline: true),
        FieldRow(
          id: DrawingDescriptionField.tags.name,
          label: l10n.aiTagsLabel,
          onUndo: _undo(DrawingDescriptionField.tags),
          onRedo: _redo(DrawingDescriptionField.tags),
          child: AiTagChips(
            tags: _description?.tags ?? TagSet.empty,
            onChanged: (tags) => _setField(
                DrawingDescriptionField.tags,
                DrawingDescription(
                    tags: tags, source: DescriptionSource.family)),
          ),
        ),
        _text(DrawingDescriptionField.stageSetTitle,
            l10n.drawingStageSetTitleLabel, AnalysisLimits.askedTitleLength),
        _text(DrawingDescriptionField.setting, l10n.drawingSettingLabel,
            AnalysisLimits.askedSettingLength,
            multiline: true),
      ],
    );
  }
}
