// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_localizations.dart';
import '../domain/drawing_analysis.dart'
    show AnalysisLimits, SizeClass, TagCategory, TagSet;
import '../domain/figure.dart';
import '../domain/figure_orientation.dart';
import '../domain/metadata.dart';
import '../domain/stored_analysis.dart';
import 'ai_labels.dart';
import 'figure_panel.dart' show OrientationChoice;
import 'figure_sprite.dart';
import 'library_widgets.dart' show typedNameLimit;
import 'role_tiles.dart';

/// One field of the shared figure and picture fields (plan ai-results-review): its [label], the
/// [child] that shows and edits the value and, while the value is the AI's, a small undo back to
/// the value it had before the AI ([onUndo]; null: no undo). Keys: `field-<id>` and
/// `fieldUndo-<id>`. A new field (e.g. a figure's parts) is one more row.
class FieldRow extends StatelessWidget {
  const FieldRow({
    super.key,
    required this.id,
    required this.label,
    required this.child,
    this.onUndo,
  });

  final String id;
  final String label;
  final Widget child;
  final VoidCallback? onUndo;

  @override
  Widget build(BuildContext context) {
    final onUndo = this.onUndo;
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
                  icon: const Icon(Icons.undo),
                  onPressed: onUndo,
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

/// The AI's tags by category as chips with the category's localized label and each word shown
/// localized ([tagWordLabel]); a chip's ✕ removes the word ([onChanged] gets the rest). The
/// family's own tags are not here (`TagEditor`, never touched by the AI).
class AiTagChips extends StatelessWidget {
  const AiTagChips({super.key, required this.tags, required this.onChanged});

  final TagSet tags;
  final ValueChanged<TagSet> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    if (tags.isEmpty) {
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
    Widget chip(String id, String label, TagSet without) => InputChip(
          key: ValueKey('aiTag-$id'),
          label: Text(label, style: theme.textTheme.titleSmall),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          deleteIcon:
              Icon(Icons.close, size: 22, key: ValueKey('aiTagRemove-$id')),
          deleteButtonTooltipMessage: l10n.tagRemove(label),
          onDeleted: () => onChanged(without),
        );
    return Column(
      key: const ValueKey('aiTags'),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final category in TagCategory.values)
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
/// the measured colours (read-only). A background plate has only its name and colours. Every
/// field the AI set shows a small undo while it still holds the AI's value ([AppliedFigure]
/// of [applied]); an edit or an undo is the family's (the AI never overwrites it).
///
/// Writes happen at once (a name when it is submitted or left, or when the fields close), through
/// the callbacks; without [onOrientation] or [onDescription] those rows are left out. A failed
/// write shows the value before again.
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
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).actionFailed)));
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

  void _saveName() {
    final name = _name.takeChange();
    if (name == null) return;
    _write(_figure.withChanges(name: name, byFamily: true),
        () => widget.onRename(name));
  }

  void _setRole(DefaultRole role, {bool? makesSounds}) {
    if (role == _figure.defaultRole &&
        (makesSounds ?? _figure.makesSounds) == _figure.makesSounds) {
      return;
    }
    final next = _figure.withChanges(
        defaultRole: role, makesSounds: makesSounds, byFamily: true);
    _write(
        next, () => widget.onDefaultRole(next.defaultRole, next.makesSounds));
  }

  void _setOrientation(FigureOrientation orientation) {
    final write = widget.onOrientation;
    if (write == null || orientation == _figure.orientation) return;
    _write(_figure.withChanges(orientation: orientation, byFamily: true),
        () => write(orientation));
  }

  /// Writes [next] as the family's change of [field].
  void _describe(FigureDescriptionField field, FigureDescription next) {
    final write = widget.onDescription;
    if (write == null) return;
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
      setState(() => _description = previous);
      _what.show(previous?.what);
      _summary.show(previous?.summary);
      _failed();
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

  VoidCallback? _undo(FigureField field, VoidCallback undo) =>
      widget.applied?.canUndo(_figure, field) ?? false ? undo : null;

  VoidCallback? _undoDescription(FigureDescriptionField field) {
    final applied = widget.applied;
    final current = _description;
    if (applied == null ||
        current == null ||
        !applied.canUndoDescription(current, field)) {
      return null;
    }
    return () {
      final undone = applied.undoneDescription(current, field);
      if (field == FigureDescriptionField.what) _what.show(undone.what);
      if (field == FigureDescriptionField.summary) {
        _summary.show(undone.summary);
      }
      _describe(field, undone);
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final figure = _figure;
    final applied = widget.applied;
    final description = _description;
    final roleUndo = applied != null &&
        (applied.canUndo(figure, FigureField.defaultRole) ||
            applied.canUndo(figure, FigureField.makesSounds));
    return Column(
      key: const ValueKey('figureFields'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        FieldRow(
          id: 'name',
          label: l10n.figureNameLabel,
          onUndo: _undo(FigureField.name, () {
            final before = applied!.beforeValue(FigureField.name) as String?;
            _name.show(before);
            _write(figure.withChanges(name: before ?? '', byFamily: true),
                () => widget.onRename(before ?? ''));
          }),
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
                  child: Icon(
                      figure.isPlate
                          ? Icons.wallpaper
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
                      applied.canUndo(figure, FigureField.defaultRole)
                          ? applied.beforeValue(FigureField.defaultRole)!
                              as DefaultRole
                          : figure.defaultRole,
                      makesSounds:
                          applied.canUndo(figure, FigureField.makesSounds)
                              ? applied.beforeValue(FigureField.makesSounds)!
                                  as bool
                              : figure.makesSounds,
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
                  secondary: const Icon(Icons.record_voice_over),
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
                  () => _setOrientation(
                      applied!.beforeValue(FigureField.orientation)!
                          as FigureOrientation)),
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
              child: AiTagChips(
                tags: description?.tags ?? TagSet.empty,
                onChanged: (tags) => _setField(
                    FigureDescriptionField.tags,
                    FigureDescription(
                        tags: tags, source: DescriptionSource.family)),
              ),
            ),
          ],
        ],
        if (widget.colours.isNotEmpty) ColourSwatches(colours: widget.colours),
      ],
    );
  }
}

/// Up to three colour swatches, each with its localized colour word.
class ColourSwatches extends StatelessWidget {
  const ColourSwatches({super.key, required this.colours});

  final List<ColourShare> colours;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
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
            Text(l10n.figureColours, style: textTheme.titleSmall),
            for (final (i, colour) in colours.take(maxMainColours).indexed)
              Row(
                key: ValueKey('figureColour-$i'),
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: Color(colour.argb),
                      shape: BoxShape.circle,
                      border: Border.all(
                          color: Theme.of(context).colorScheme.outline),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(colourWordLabel(l10n, colour.word),
                      style: textTheme.bodyLarge),
                ],
              ),
          ],
        ),
      ),
    );
  }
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
