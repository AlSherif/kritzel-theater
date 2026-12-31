// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import 'glyph.dart';

import '../l10n/app_localizations.dart';

/// The smallest touch target of the clear button.
const searchClearTarget = 48.0;

/// The app's one search and text filter field (plan library-polish, Decision 5): a text field
/// with the search icon and, while it holds text, an "X" that clears it, tells the screen
/// ([onChanged] with '') and keeps the focus, so the list shows everything again at one tap.
/// Every search or text filter uses it (architecture §8; `search_field_guard_test.dart`).
/// The caller's [key] stays on this widget (finders and `enterText` reach the text field
/// inside it); the clear button is keyed `<key>-clear` when [key] is a [ValueKey] of a string
/// (tests and drivers tap it), else `searchFieldClear`.
class SearchField extends StatefulWidget {
  const SearchField({
    super.key,
    required this.hintText,
    required this.onChanged,
    this.controller,
    this.autofocus = false,
    this.prefixIcon,
    this.clearIcon,
    this.trailing,
    this.outlined = true,
    this.dense = false,
  });

  final String hintText;
  final ValueChanged<String> onChanged;

  /// The field's text; null: the field keeps its own.
  final TextEditingController? controller;
  final bool autofocus;

  /// The look's own search and clear marks (the module `themes`' filter bar draws them);
  /// null: Material's.
  final Widget? prefixIcon;
  final Widget? clearIcon;

  /// A button of the screen's at the field's end, after the X (the filter bar's "what the
  /// search looks at").
  final Widget? trailing;

  /// Whether the field draws its outline; false when the caller draws a line of its own.
  final bool outlined;
  final bool dense;

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  TextEditingController? _own;
  final _focus = FocusNode();

  TextEditingController get _controller =>
      widget.controller ?? (_own ??= TextEditingController());

  @override
  void initState() {
    super.initState();
    _controller.addListener(_changed);
  }

  @override
  void didUpdateWidget(SearchField old) {
    super.didUpdateWidget(old);
    final before = old.controller ?? _own;
    if (before != _controller) {
      before?.removeListener(_changed);
      _controller.addListener(_changed);
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_changed);
    _own?.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// Shows or hides the X as the text comes and goes.
  void _changed() => setState(() {});

  void _clear() {
    _controller.clear();
    widget.onChanged('');
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final key = widget.key;
    final clear = _controller.text.isEmpty
        ? null
        : IconButton(
            key: ValueKey(key is ValueKey<String>
                ? '${key.value}-clear'
                : 'searchFieldClear'),
            constraints: const BoxConstraints(
                minWidth: searchClearTarget, minHeight: searchClearTarget),
            tooltip: l10n.searchClear,
            icon: widget.clearIcon ?? const Glyph(GlyphId.close),
            onPressed: _clear,
          );
    final trailing = widget.trailing;
    return TextField(
      controller: _controller,
      focusNode: _focus,
      autofocus: widget.autofocus,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        prefixIcon: widget.prefixIcon ?? const Glyph(GlyphId.search),
        hintText: widget.hintText,
        isDense: widget.dense ? true : null,
        border: widget.outlined ? const OutlineInputBorder() : InputBorder.none,
        enabledBorder: widget.outlined ? null : InputBorder.none,
        focusedBorder: widget.outlined ? null : InputBorder.none,
        suffixIcon: trailing == null
            ? clear
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [if (clear != null) clear, trailing],
              ),
      ),
      onChanged: widget.onChanged,
    );
  }
}
