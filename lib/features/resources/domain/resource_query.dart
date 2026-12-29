// SPDX-License-Identifier: AGPL-3.0-or-later

import 'tags.dart';

/// What a family typed and chose to find things in a library tab (ADR-0032): the search
/// [text], the search [targets] switched on, the filter choices per group ([chosen]), the
/// [sort] key with its direction and the [group]ing. A value, kept for the app run by its
/// owner; never stored or sent. Ids are open strings: one the owner's [ResourceFields] don't
/// know is ignored, never an error (ADR-0026).
final class ResourceQuery {
  const ResourceQuery({
    this.text = '',
    this.targets = const {},
    this.chosen = const {},
    this.sort,
    this.descending,
    this.group,
  });

  final String text;

  /// The ids of the search targets switched on; empty: all.
  final Set<String> targets;

  /// Filter group id -> the option ids chosen in it. A group without a choice is not a key.
  final Map<String, Set<String>> chosen;

  /// The sort key's id; null: the fields' first sort key.
  final String? sort;

  /// The direction; null: the sort key's own ([SortKey.descendingFirst]).
  final bool? descending;

  /// The grouping's id; null: one group.
  final String? group;

  /// How many filter groups have a choice (the number on the filter button).
  int get groupsInUse => chosen.values.where((c) => c.isNotEmpty).length;

  /// Whether the text or a filter leaves items out.
  bool get isNarrowing => text.trim().isNotEmpty || groupsInUse > 0;

  ResourceQuery withText(String text) => _copy(text: text);

  /// [targets] switched on; all of [all] (or none) reads as "all", the empty set.
  ResourceQuery withTargets(Set<String> targets, {Iterable<String>? all}) =>
      _copy(
          targets:
              targets.isEmpty || (all != null && all.every(targets.contains))
                  ? const {}
                  : Set.unmodifiable(targets));

  /// The choice of [group] replaced by [options] (empty: the group is not in use).
  ResourceQuery withChosen(String group, Set<String> options) => _copy(chosen: {
        for (final MapEntry(:key, :value) in chosen.entries)
          if (key != group) key: value,
        if (options.isNotEmpty) group: Set.unmodifiable(options),
      });

  /// [option] of [group] switched on or off.
  ResourceQuery toggled(String group, String option) {
    final now = {...?chosen[group]};
    if (!now.remove(option)) now.add(option);
    return withChosen(group, now);
  }

  ResourceQuery withSort(String? sort, {bool? descending}) => ResourceQuery(
      text: text,
      targets: targets,
      chosen: chosen,
      sort: sort,
      descending: descending,
      group: group);

  ResourceQuery withGroup(String? group) => ResourceQuery(
      text: text,
      targets: targets,
      chosen: chosen,
      sort: sort,
      descending: descending,
      group: group);

  /// Without the search text and every filter choice; targets, sort and grouping stay.
  ResourceQuery cleared() => _copy(text: '', chosen: const {});

  ResourceQuery _copy(
          {String? text,
          Set<String>? targets,
          Map<String, Set<String>>? chosen}) =>
      ResourceQuery(
          text: text ?? this.text,
          targets: targets ?? this.targets,
          chosen: chosen ?? this.chosen,
          sort: sort,
          descending: descending,
          group: group);

  @override
  bool operator ==(Object other) =>
      other is ResourceQuery &&
      other.text == text &&
      _sameSet(other.targets, targets) &&
      other.sort == sort &&
      other.descending == descending &&
      other.group == group &&
      other.chosen.length == chosen.length &&
      chosen.entries.every((e) {
        final theirs = other.chosen[e.key];
        return theirs != null && _sameSet(theirs, e.value);
      });

  @override
  int get hashCode => Object.hash(
      text,
      Object.hashAllUnordered(targets),
      sort,
      descending,
      group,
      Object.hashAllUnordered([
        for (final e in chosen.entries)
          Object.hash(e.key, Object.hashAllUnordered(e.value)),
      ]));

  @override
  String toString() =>
      'ResourceQuery("$text", targets: $targets, chosen: $chosen, sort: $sort, '
      'descending: $descending, group: $group)';
}

bool _sameSet(Set<String> a, Set<String> b) =>
    a.length == b.length && a.containsAll(b);

/// One thing the search reads of an item (its name, its tags): the texts [read] gives.
final class SearchTarget<T> {
  const SearchTarget(this.id, this.read);

  final String id;
  final Iterable<String> Function(T item) read;
}

/// One filter group: [read] gives the options an item has. With [options] the group offers
/// exactly these, in this order; null: the options the items have (tags, pictures), ordered
/// like tags.
final class FilterGroup<T> {
  const FilterGroup(this.id, this.read, {this.options});

  final String id;
  final List<String>? options;
  final Set<String> Function(T item) read;
}

/// One way to order the items: [compare] ascending; [descendingFirst] is the direction it
/// starts in (the newest, the longest, the most used first).
final class SortKey<T> {
  const SortKey(this.id, this.compare, {this.descendingFirst = false});

  final String id;
  final int Function(T a, T b) compare;
  final bool descendingFirst;
}

/// One way to group the items: [read] gives the keys of the groups an item is in (several: it
/// shows in each; none: it goes to the last group, whose key is null). The groups come in
/// [order] of their keys; null: like tags.
final class Grouping<T> {
  const Grouping(this.id, this.read, {this.order});

  final String id;
  final List<String> Function(T item) read;
  final int Function(String a, String b)? order;
}

/// What one kind of resource offers for finding it, and how each is read (ADR-0032). Described
/// by the kind's owner; values of another owner are read before and handed to the extractors,
/// so everything here is synchronous and pure.
final class ResourceFields<T> {
  const ResourceFields({
    this.targets = const [],
    this.filters = const [],
    this.sorts = const [],
    this.groupings = const [],
  });

  final List<SearchTarget<T>> targets;
  final List<FilterGroup<T>> filters;
  final List<SortKey<T>> sorts;
  final List<Grouping<T>> groupings;

  /// These fields for a chooser: the search targets and the sort keys, no filters or groups.
  ResourceFields<T> searchAndSort() =>
      ResourceFields<T>(targets: targets, sorts: sorts);

  /// The sort key [query] names, else the first; null without sort keys.
  SortKey<T>? sortOf(ResourceQuery query) =>
      sorts.where((s) => s.id == query.sort).firstOrNull ?? sorts.firstOrNull;

  /// Whether [query] orders downwards: its own direction, else the sort key's.
  bool descendingOf(ResourceQuery query) =>
      query.descending ?? sortOf(query)?.descendingFirst ?? false;

  /// The grouping [query] names; null: none, or one these fields don't know.
  Grouping<T>? groupingOf(ResourceQuery query) =>
      groupings.where((g) => g.id == query.group).firstOrNull;
}

/// One group of a result: its [key] (null: the items in no group, or everything when the
/// query doesn't group) and its items in sort order.
typedef ResourceGroup<T> = ({String? key, List<T> items});

/// The one text rule (ADR-0032): [text] is split into words at whitespace, and every word must
/// be found in at least one of [haystacks]; compared like tags ([foldText]: upper and lower
/// case, a letter with a diacritic and its base letter, ß and ss are the same). An empty text
/// matches everything.
bool matchesText(String text, Iterable<String> haystacks) {
  final words = _words(text);
  if (words.isEmpty) return true;
  final folded = [for (final h in haystacks) foldText(h)];
  return words.every((word) => folded.any((h) => h.contains(word)));
}

List<String> _words(String text) => [
      for (final word in text.trim().split(RegExp(r'\s+')))
        if (word.isNotEmpty) foldText(word),
    ];

bool _matchesSearch<T>(T item, ResourceFields<T> fields, ResourceQuery query) {
  if (query.text.trim().isEmpty) return true;
  final known = {for (final t in fields.targets) t.id};
  // only the targets these fields know count; none of them left: all
  final on = query.targets.where(known.contains).toSet();
  return matchesText(query.text, [
    for (final target in fields.targets)
      if (on.isEmpty || on.contains(target.id)) ...target.read(item),
  ]);
}

/// Whether [item] passes every filter group in use, [except] one (for its options' counts).
bool _matchesFilters<T>(T item, ResourceFields<T> fields, ResourceQuery query,
    {String? except}) {
  for (final group in fields.filters) {
    if (group.id == except) continue;
    final chosen = query.chosen[group.id];
    if (chosen == null || chosen.isEmpty) continue;
    final has = group.read(item);
    if (!chosen.any(has.contains)) return false;
  }
  return true;
}

/// The items [query] leaves, in its order and groups (ADR-0032, the one rule): the search text
/// against the switched-on targets ([matchesText]); the choices inside a filter group add up,
/// the groups narrow each other; then the sort (stable: equal items keep their order); then
/// the groups, an item in each group it belongs to. Without a grouping the result is one group
/// with the key null (also when nothing is left: its items are empty).
List<ResourceGroup<T>> applyQuery<T>(
    Iterable<T> items, ResourceFields<T> fields, ResourceQuery query) {
  final left = [
    for (final item in items)
      if (_matchesSearch(item, fields, query) &&
          _matchesFilters(item, fields, query))
        item,
  ];
  final sort = fields.sortOf(query);
  if (sort != null) {
    final sign = fields.descendingOf(query) ? -1 : 1;
    // a stable sort: List.sort is not
    final indexed = [for (final (i, item) in left.indexed) (i, item)];
    indexed.sort((a, b) {
      final by = sign * sort.compare(a.$2, b.$2);
      return by != 0 ? by : a.$1.compareTo(b.$1);
    });
    left
      ..clear()
      ..addAll([for (final (_, item) in indexed) item]);
  }
  final grouping = fields.groupingOf(query);
  if (grouping == null) return [(key: null, items: left)];
  final groups = <String, List<T>>{};
  final none = <T>[];
  for (final item in left) {
    final keys = grouping.read(item);
    if (keys.isEmpty) none.add(item);
    for (final key in keys) {
      final group = groups.putIfAbsent(key, () => []);
      if (group.isEmpty || !identical(group.last, item)) group.add(item);
    }
  }
  final keys = groups.keys.toList()..sort(grouping.order ?? compareTags);
  return [
    for (final key in keys) (key: key, items: groups[key]!),
    if (none.isNotEmpty) (key: null, items: none),
  ];
}

/// Per filter group and option how many items would remain if the option were chosen with the
/// query's text and its other groups (the sheet's counts). A group with fixed options lists
/// them all, in their order; an open one lists the options the items have, ordered like tags,
/// and the chosen ones even when no item has them any more.
Map<String, Map<String, int>> optionCounts<T>(
    Iterable<T> items, ResourceFields<T> fields, ResourceQuery query) {
  final list = items.toList();
  final searched = [
    for (final item in list)
      if (_matchesSearch(item, fields, query)) item,
  ];
  final counts = <String, Map<String, int>>{};
  for (final group in fields.filters) {
    final options = group.options ??
        ({
          for (final item in list) ...group.read(item),
          ...?query.chosen[group.id],
        }.toList()
          ..sort(compareTags));
    final of = {for (final option in options) option: 0};
    for (final item in searched) {
      if (!_matchesFilters(item, fields, query, except: group.id)) continue;
      for (final option in group.read(item)) {
        if (of.containsKey(option)) of[option] = of[option]! + 1;
      }
    }
    counts[group.id] = of;
  }
  return counts;
}

/// What to drop so that something shows again, when [query] leaves nothing of [items]: the
/// search text ([DropText]) and each filter group ([DropGroup]) whose removal alone leaves
/// items. Empty when no single removal helps (then "Clear" does), or nothing is narrowed.
List<QueryDrop> dropsThatHelp<T>(
    Iterable<T> items, ResourceFields<T> fields, ResourceQuery query) {
  final list = items.toList();
  bool leaves(ResourceQuery q) => list.any((item) =>
      _matchesSearch(item, fields, q) && _matchesFilters(item, fields, q));
  return [
    if (query.text.trim().isNotEmpty && leaves(query.withText('')))
      const DropText(),
    for (final group in fields.filters)
      if ((query.chosen[group.id]?.isNotEmpty ?? false) &&
          leaves(query.withChosen(group.id, const {})))
        DropGroup(group.id),
  ];
}

/// One thing to drop from a query ([dropsThatHelp]).
sealed class QueryDrop {
  const QueryDrop();
}

/// Drop the search text.
final class DropText extends QueryDrop {
  const DropText();
}

/// Drop the choices of the filter group [group].
final class DropGroup extends QueryDrop {
  const DropGroup(this.group);

  final String group;
}

/// One choice a query offers: its [id], whether it is [on] and, for a filter option, how many
/// items would remain with it ([count]).
typedef QueryChoice = ({String id, bool on, int? count});

/// Everything a query offers over some items, with what is chosen ([choicesOf]): what an
/// owner's presentation gives labels to.
final class QueryChoices {
  const QueryChoices({
    required this.targets,
    required this.groups,
    required this.sorts,
    required this.descending,
    required this.descendingFirst,
    required this.groupings,
  });

  final List<QueryChoice> targets;

  /// Filter group id -> its options, with their counts.
  final Map<String, List<QueryChoice>> groups;
  final List<QueryChoice> sorts;
  final bool descending;

  /// The sort keys that start downwards.
  final Set<String> descendingFirst;
  final List<QueryChoice> groupings;
}

/// What [fields] offer over [items] and what [query] chose of it: the targets (all on while the
/// query names none these fields know), the filter groups with their options' counts
/// ([optionCounts]), the sort keys with the one in use, and the groupings.
QueryChoices choicesOf<T>(
    Iterable<T> items, ResourceFields<T> fields, ResourceQuery query) {
  final known = {for (final t in fields.targets) t.id};
  final on = query.targets.where(known.contains).toSet();
  final sort = fields.sortOf(query);
  final grouping = fields.groupingOf(query);
  return QueryChoices(
    targets: [
      for (final t in fields.targets)
        (id: t.id, on: on.isEmpty || on.contains(t.id), count: null),
    ],
    groups: {
      for (final MapEntry(key: group, value: options)
          in optionCounts(items, fields, query).entries)
        group: [
          for (final MapEntry(key: option, value: count) in options.entries)
            (
              id: option,
              on: query.chosen[group]?.contains(option) ?? false,
              count: count
            ),
          // chosen, but on no item (any more): still shown, so it can be taken back
          for (final option in query.chosen[group] ?? const <String>{})
            if (!options.containsKey(option)) (id: option, on: true, count: 0),
        ],
    },
    sorts: [
      for (final s in fields.sorts)
        (id: s.id, on: s.id == sort?.id, count: null),
    ],
    descending: fields.descendingOf(query),
    descendingFirst: {
      for (final s in fields.sorts)
        if (s.descendingFirst) s.id,
    },
    groupings: [
      for (final g in fields.groupings)
        (id: g.id, on: g.id == grouping?.id, count: null),
    ],
  );
}

/// [groups] (as [applyQuery] gives them) in the order the family reads their headings, for a
/// grouping whose keys are ids: the groups with a label in [labels] by that label (like
/// tags), then the groups without one in the order they came, then the group without a key.
/// With [unknownAs] the groups without a label become one group with that key (things that
/// are gone), each item once.
List<ResourceGroup<T>> groupsByLabel<T>(
    List<ResourceGroup<T>> groups, Map<String, String> labels,
    {String? unknownAs}) {
  final named = [
    for (final g in groups)
      if (labels.containsKey(g.key)) g,
  ]..sort((a, b) {
      final byLabel = compareTags(labels[a.key]!, labels[b.key]!);
      return byLabel != 0 ? byLabel : a.key!.compareTo(b.key!);
    });
  final others = [
    for (final g in groups)
      if (g.key != null && !labels.containsKey(g.key)) g,
  ];
  final merged = <T>{for (final g in others) ...g.items}.toList();
  return [
    ...named,
    if (unknownAs != null && merged.isNotEmpty)
      (key: unknownAs, items: merged)
    else
      ...others,
    for (final g in groups)
      if (g.key == null) g,
  ];
}
