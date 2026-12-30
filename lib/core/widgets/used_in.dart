// SPDX-License-Identifier: AGPL-3.0-or-later

import '../l10n/app_localizations.dart';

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
