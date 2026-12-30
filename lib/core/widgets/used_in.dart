// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'glyph.dart';

/// How many users a "Used in" line names before it says "and N more".
const usedInShown = 2;

/// The line that names who uses something before it is deleted (plan story-store, Decision 5):
/// "Used in “Dragon trip”, “Bedtime” and 2 more."; up to three [names] are all named. Null when
/// [names] is empty.
String? usedInText(AppLocalizations l10n, List<String> names) {
  if (names.isEmpty) return null;
  final quoted = [for (final n in names) l10n.usedInQuoted(n)];
  final List<String> head;
  final String last;
  if (quoted.length <= usedInShown + 1) {
    head = quoted.sublist(0, quoted.length - 1);
    last = quoted.last;
  } else {
    head = quoted.sublist(0, usedInShown);
    last = l10n.usedInMore(quoted.length - usedInShown);
  }
  final list = head.isEmpty ? last : l10n.usedInListAnd(head.join(', '), last);
  return l10n.usedInLine(list);
}

/// One thing in a row of links ("Made from", "Made into", "Used in"; ADR-0033): its small
/// [picture] (or [icon] when it has none) over its [title]. With [onOpen] a tap opens the
/// thing's page; without, it only names it. At least 48 px high and wide.
class LinkTile extends StatelessWidget {
  const LinkTile({
    super.key,
    required this.title,
    this.picture,
    this.placeholder,
    this.onOpen,
  });

  final String title;
  final Widget? picture;

  /// What stands for the thing without a [picture] (the look's drawn icon of its kind);
  /// null: the mark of a picture.
  final Widget? placeholder;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final body = Column(
      children: [
        Expanded(
          child: Center(
            child: picture ??
                placeholder ??
                const Glyph(GlyphId.picture, size: 36),
          ),
        ),
        Text(title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall),
      ],
    );
    return Semantics(
      button: onOpen != null,
      label: onOpen == null ? title : l10n.linkOpen(title),
      excludeSemantics: true,
      child: Material(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            child: Padding(padding: const EdgeInsets.all(4), child: body),
          ),
        ),
      ),
    );
  }
}
