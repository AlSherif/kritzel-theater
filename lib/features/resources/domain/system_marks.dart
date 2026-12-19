// SPDX-License-Identifier: AGPL-3.0-or-later

/// A system mark: a reserved word the app sets on a resource to say what it is to the app, kept
/// apart from the family's tags (owner, 2026-12-19). One closed set for every kind of resource
/// (ADR-0020's admission rule); only stories store marks today, other kinds use this set when
/// they need it.
///
/// Marks can't be typed, renamed or confused with tags: they are stored in their own list (the
/// story format's `marks`, sorted by name, no duplicates), never sent to the AI (the writer's
/// input leaves them out) and don't count against `TagLimits`. A new mark is added by a format
/// bump of each kind that stores it (schema, fixtures, migration); an unknown mark is rejected
/// at its path like any unknown value.
enum SystemMark {
  /// A story the writer made that the family hasn't finished yet: kept across restarts, listed
  /// under "Drafts", not shared.
  draft,

  /// A sample that comes with the app (origin demo).
  sample;

  /// [marks] in their stored order: by name, each once.
  static List<SystemMark> sorted(Iterable<SystemMark> marks) =>
      List.unmodifiable(
          marks.toSet().toList()..sort((a, b) => a.name.compareTo(b.name)));
}
