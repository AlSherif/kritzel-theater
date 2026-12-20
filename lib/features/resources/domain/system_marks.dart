// SPDX-License-Identifier: AGPL-3.0-or-later

/// A system mark: a word the app sets on a resource to say what it is to the app, kept apart
/// from the family's tags (owner, 2026-12-19). One rule for every kind of resource (ADR-0020's
/// admission rule); only stories store marks today.
///
/// Marks are open (ADR-0026, owner 2026-12-20: "we want to accept new different tags, even
/// system tags easily, whether they are used is a different question"): any well-formed word
/// ([isWellFormed]) is read, kept and written back unchanged; the app reacts only to the marks
/// it knows ([known]), so a new mark needs no format change. They can't be typed, renamed or
/// confused with tags: they are stored in their own list (the story format's `marks`, sorted by
/// name, no duplicates), never sent to the AI (the writer's input leaves them out) and don't
/// count against `TagLimits`.
extension type const SystemMark(String name) {
  /// A story the writer made that the family hasn't finished yet: kept across restarts, listed
  /// under "Drafts", not shared.
  static const draft = SystemMark('draft');

  /// A sample that comes with the app (origin demo).
  static const sample = SystemMark('sample');

  /// The marks this app version reacts to; others are kept and ignored.
  static const known = [draft, sample];

  /// The longest mark, in characters.
  static const maxLength = 40;

  /// The most marks one resource keeps.
  static const maxCount = 16;

  static final _pattern = RegExp(r'^[a-z][a-z0-9]*(-[a-z0-9]+)*$');

  /// Whether [name] is a mark: lower-case letters and digits in words joined by single hyphens,
  /// starting with a letter, at most [maxLength] characters.
  static bool isWellFormed(String name) =>
      name.length <= maxLength && _pattern.hasMatch(name);

  /// Whether this app version reacts to the mark.
  bool get isKnown => known.contains(this);

  /// [marks] in their stored order: by name, each once.
  static List<SystemMark> sorted(Iterable<SystemMark> marks) =>
      List.unmodifiable(
          marks.toSet().toList()..sort((a, b) => a.name.compareTo(b.name)));
}
