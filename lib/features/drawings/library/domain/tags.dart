// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/resources/resources.dart';

/// One section of a grouped library view.
typedef LibrarySection<K, T> = ({K key, List<T> items});

/// [items] grouped by tag: one section per tag (alphabetical, case-insensitive; the spelling
/// that sorts first names it), an item under every tag it has, and the items without a tag in
/// a last section with the key null (left out if there are none). Items keep their order.
List<LibrarySection<String?, T>> groupByTag<T>(
    List<T> items, List<String> Function(T item) tagsOf) {
  final spelling = <String, String>{};
  final sections = <String, List<T>>{};
  final untagged = <T>[];
  for (final item in items) {
    final tags = tagsOf(item);
    if (tags.isEmpty) untagged.add(item);
    for (final tag in tags) {
      final key = tagKey(tag);
      final known = spelling[key];
      if (known == null || compareTags(tag, known) < 0) spelling[key] = tag;
      final section = sections.putIfAbsent(key, () => []);
      if (section.isEmpty || !identical(section.last, item)) section.add(item);
    }
  }
  final keys = sections.keys.toList()
    ..sort((a, b) => compareTags(spelling[a]!, spelling[b]!));
  return [
    for (final key in keys) (key: spelling[key], items: sections[key]!),
    if (untagged.isNotEmpty) (key: null, items: untagged),
  ];
}

/// [items] grouped by the drawing [drawingOf] gives, in the order of [drawings] with [first]
/// (if it is one of them) at the front (sections without items left out); items without a
/// drawing (null, or one not in [drawings]) go to a last section with the key null. Items keep
/// their order.
List<LibrarySection<D?, T>> groupByDrawing<D, T>(
    List<D> drawings, List<T> items, D? Function(T item) drawingOf,
    {D? first}) {
  final sections = {
    if (first != null && drawings.contains(first)) first: <T>[],
    for (final drawing in drawings)
      if (drawing != first) drawing: <T>[],
  };
  final other = <T>[];
  for (final item in items) {
    final section = sections[drawingOf(item)];
    (section ?? other).add(item);
  }
  return [
    for (final MapEntry(:key, :value) in sections.entries)
      if (value.isNotEmpty) (key: key, items: value),
    if (other.isNotEmpty) (key: null, items: other),
  ];
}
