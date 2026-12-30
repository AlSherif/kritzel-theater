// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/services.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/widgets/removable_chip.dart';

/// Most suggestions shown at once.
const _maxSuggestions = 12;

/// Edits the family's tags of one item: chips with ✕, an "Add tag" field and the library's tags
/// as suggestions. Every change is written at once through [onChanged], which returns the tags
/// as stored (normalized); no parent gate (organising, not settings or deleting).
class TagEditor extends StatefulWidget {
  const TagEditor({
    super.key,
    required this.tags,
    required this.suggestions,
    required this.onChanged,
  });

  final List<String> tags;

  /// Tags in use in the library (for suggestions).
  final List<TagCount> suggestions;

  final Future<List<String>> Function(List<String> tags) onChanged;

  @override
  State<TagEditor> createState() => TagEditorState();
}

/// [TagEditor]'s state; a page that goes on to another screen while it stays open [commit]s
/// first.
class TagEditorState extends State<TagEditor> {
  late List<String> _tags = widget.tags;

  /// The tags as last stored (shown again if a write fails).
  late List<String> _stored = widget.tags;

  /// Counts writes, so only the newest one's result is shown.
  var _writes = 0;

  final _controller = TextEditingController();
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    // Closing keeps a typed tag, like a typed name.
    if (normalizeTag(_controller.text) != null && !_full) {
      widget.onChanged(normalizeTags([..._tags, _controller.text])).catchError(
          (Object _) => const <String>[],
          test: (error) => error is ArgumentError);
    }
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  bool get _full => _tags.length >= TagLimits.maxPerItem;

  Future<void> _write(List<String> tags) async {
    // Shown at once, so a quick second change builds on this one; an older write's result
    // never replaces a newer change.
    final write = ++_writes;
    setState(() => _tags = normalizeTags(tags));
    try {
      _stored = await widget.onChanged(_tags);
    } on ArgumentError {
      // The item is gone (deleted elsewhere): show what was stored.
    }
    if (mounted && write == _writes) setState(() => _tags = _stored);
  }

  Future<void> _add(String text) async {
    if (normalizeTag(text) == null || _full) return;
    _controller.clear();
    await _write([..._tags, text]);
  }

  /// Adds a tag that is typed but not added yet, as closing does; completes once it is
  /// stored. For a screen that stays open under the next one (a page that opens an editor).
  Future<void> commit() => _add(_controller.text);

  List<String> _suggested() {
    final own = {for (final tag in _tags) tagKey(tag)};
    final typed = tagKey(_controller.text.trim());
    final matches = [
      for (final s in widget.suggestions)
        if (!own.contains(tagKey(s.tag)) && tagKey(s.tag).contains(typed)) s
    ]..sort((a, b) => a.count != b.count
        ? b.count.compareTo(a.count)
        : compareTags(a.tag, b.tag));
    return [for (final s in matches.take(_maxSuggestions)) s.tag];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final suggested = _full ? const <String>[] : _suggested();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(l10n.tagsTitle, style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        if (_tags.isNotEmpty) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final tag in _tags)
                RemovableChip(
                  key: ValueKey('tagChip-$tag'),
                  label: tag,
                  labelStyle: theme.textTheme.titleMedium,
                  removeKey: ValueKey('tagRemove-$tag'),
                  removeTooltip: l10n.tagRemove(tag),
                  onRemove: () => _write([
                    for (final t in _tags)
                      if (t != tag) t
                  ]),
                ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const ValueKey('tagAddField'),
                controller: _controller,
                focusNode: _focus,
                enabled: !_full,
                // Counted in code points, like the domain cuts.
                inputFormatters: const [_CodePointLimit(TagLimits.maxLength)],
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  labelText: l10n.tagAddHint,
                  helperText:
                      _full ? l10n.tagsLimit(TagLimits.maxPerItem) : null,
                  prefixIcon: const _FieldMark(KIcons.tag),
                ),
                onSubmitted: (text) async {
                  await _add(text);
                  if (mounted && !_full) _focus.requestFocus();
                },
              ),
            ),
            const SizedBox(width: 8),
            IconAction(
              key: const ValueKey('tagAddButton'),
              icon: KIcons.add,
              label: l10n.tagAdd,
              target: 56,
              onPressed: _full || normalizeTag(_controller.text) == null
                  ? null
                  : () => _add(_controller.text),
            ),
          ],
        ),
        if (suggested.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(l10n.tagSuggestions, style: theme.textTheme.labelLarge),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final tag in suggested)
                ActionChip(
                  key: ValueKey('tagSuggestion-$tag'),
                  avatar: const DrawnIcon(KIcons.add, size: 20),
                  label: Text(tag, style: theme.textTheme.titleMedium),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                  onPressed: () => _add(tag),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Rejects an edit that makes the text longer than [max] Unicode code points.
class _CodePointLimit extends TextInputFormatter {
  const _CodePointLimit(this.max);

  final int max;

  @override
  TextEditingValue formatEditUpdate(
          TextEditingValue oldValue, TextEditingValue newValue) =>
      newValue.text.runes.length <= max ||
              newValue.text.runes.length <= oldValue.text.runes.length
          ? newValue
          : oldValue;
}

/// A drawn icon at the front of a text field, in the 48-point place a field gives it.
class _FieldMark extends StatelessWidget {
  const _FieldMark(this.icon);

  final IconId icon;

  @override
  Widget build(BuildContext context) => SizedBox.square(
      dimension: 48, child: Center(child: DrawnIcon(icon, size: 24)));
}
