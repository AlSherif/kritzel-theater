// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'glyph.dart';

import '../l10n/app_localizations.dart';

/// One field of the shared figure, picture and stage set fields (plans ai-results-review,
/// stage-set-drafts): its [label], the
/// [child] that shows and edits the value and, while the value is the AI's, a small undo back to
/// the value it had before the AI ([onUndo]; null: no undo); after an undo a redo back to the
/// AI's value ([onRedo], plan ai-review-fixes; the undo wins if both are given). Keys:
/// `field-<id>`, `fieldUndo-<id>` and `fieldRedo-<id>`. A new field (e.g. a figure's parts) is
/// one more row.
class FieldRow extends StatelessWidget {
  const FieldRow({
    super.key,
    required this.id,
    required this.label,
    required this.child,
    this.onUndo,
    this.onRedo,
  });

  final String id;
  final String label;
  final Widget child;
  final VoidCallback? onUndo;
  final VoidCallback? onRedo;

  @override
  Widget build(BuildContext context) {
    final onUndo = this.onUndo;
    final onRedo = onUndo == null ? this.onRedo : null;
    return Padding(
      key: ValueKey('field-$id'),
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // As high as the undo button, so a row doesn't jump when its undo goes.
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(children: [
              Expanded(
                child:
                    Text(label, style: Theme.of(context).textTheme.titleSmall),
              ),
              if (onUndo != null)
                IconButton(
                  key: ValueKey('fieldUndo-$id'),
                  tooltip: AppLocalizations.of(context).aiFieldUndo,
                  constraints:
                      const BoxConstraints(minWidth: 48, minHeight: 48),
                  icon: const Glyph(GlyphId.undo),
                  onPressed: onUndo,
                )
              else if (onRedo != null)
                IconButton(
                  key: ValueKey('fieldRedo-$id'),
                  tooltip: AppLocalizations.of(context).aiFieldRedo,
                  constraints:
                      const BoxConstraints(minWidth: 48, minHeight: 48),
                  icon: const Glyph(GlyphId.redo),
                  onPressed: onRedo,
                ),
            ]),
          ),
          child,
        ],
      ),
    );
  }
}

/// A text field's controller and the value last saved from it.
class FieldText {
  FieldText(String? value)
      : controller = TextEditingController(text: value ?? ''),
        _saved = (value ?? '').trim();

  final TextEditingController controller;
  String _saved;

  /// The value last saved (or shown).
  String get saved => _saved;

  /// The typed text, trimmed, if it differs from the saved value (it counts as saved from now
  /// on); null if nothing changed.
  String? takeChange() {
    final text = controller.text.trim();
    if (text == _saved) return null;
    _saved = text;
    return text;
  }

  /// Shows [value] as saved (after an undo or a failed write).
  void show(String? value) {
    _saved = (value ?? '').trim();
    if (controller.text != (value ?? '')) controller.text = value ?? '';
  }

  void dispose() => controller.dispose();
}

/// The text input of a field: [text]'s controller, at most [limit] typed characters (more when
/// the value shown is longer: an AI value is never cut, owner 2026-12-15), saved through
/// [onSave] when submitted or left.
class FieldTextInput extends StatelessWidget {
  const FieldTextInput({
    super.key,
    this.inputKey,
    required this.text,
    required this.limit,
    required this.onSave,
    this.label,
    this.hint,
    this.multiline = false,
    this.prefix,
  });

  /// The key of the text field itself.
  final Key? inputKey;
  final FieldText text;
  final int limit;
  final VoidCallback onSave;
  final String? label;
  final String? hint;
  final bool multiline;
  final Widget? prefix;

  @override
  Widget build(BuildContext context) {
    final field = TextField(
      key: inputKey,
      controller: text.controller,
      maxLength: math.max(limit, text.saved.characters.length),
      maxLengthEnforcement: MaxLengthEnforcement.enforced,
      minLines: 1,
      maxLines: multiline ? 5 : 1,
      textInputAction: TextInputAction.done,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint ?? AppLocalizations.of(context).aiFieldEmpty,
      ),
      onSubmitted: (_) => onSave(),
      onTapOutside: (_) {
        onSave();
        FocusManager.instance.primaryFocus?.unfocus();
      },
    );
    final prefix = this.prefix;
    if (prefix == null) return field;
    return Row(
        children: [prefix, const SizedBox(width: 12), Expanded(child: field)]);
  }
}
