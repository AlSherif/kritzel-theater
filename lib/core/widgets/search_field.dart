// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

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
  });

  final String hintText;
  final ValueChanged<String> onChanged;

  /// The field's text; null: the field keeps its own.
  final TextEditingController? controller;
  final bool autofocus;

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
    return TextField(
      controller: _controller,
      focusNode: _focus,
      autofocus: widget.autofocus,
      decoration: InputDecoration(
        prefixIcon: const Icon(Icons.search),
        hintText: widget.hintText,
        border: const OutlineInputBorder(),
        suffixIcon: _controller.text.isEmpty
            ? null
            : IconButton(
                key: ValueKey(key is ValueKey<String>
                    ? '${key.value}-clear'
                    : 'searchFieldClear'),
                constraints: const BoxConstraints(
                    minWidth: searchClearTarget, minHeight: searchClearTarget),
                tooltip: l10n.searchClear,
                icon: const Icon(Icons.close),
                onPressed: _clear,
              ),
      ),
      onChanged: widget.onChanged,
    );
  }
}
