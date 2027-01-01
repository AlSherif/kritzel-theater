// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';

// The adapter from an owner's fields and labels to the look's components (ADR-0032, Decision
// 3): `themes` takes plain values and knows no query, `resources` knows no widget. Used by the
// tabs and choosers of `drawings` and, through the module's entry, of `stories`.

/// What a family typed and chose on one library tab, kept for the app run (ADR-0032, Decision
/// 4; the owner's answer 7): never disposed while the app runs, nothing on disk; a restart
/// starts with nothing set.
class FindNotifier extends Notifier<ResourceQuery> {
  /// Starts with [_first] (a library opened with a filter set).
  FindNotifier([this._first = const ResourceQuery()]);

  final ResourceQuery _first;

  @override
  ResourceQuery build() => _first;

  void set(ResourceQuery query) => state = query;
}

typedef FindProvider = NotifierProvider<FindNotifier, ResourceQuery>;

/// A tab's query. Scoped again for a trip into the library (`dependencies`), so a trip
/// doesn't change what the tab had set.
FindProvider findProvider() =>
    NotifierProvider<FindNotifier, ResourceQuery>(FindNotifier.new,
        dependencies: const []);

/// The Figures tab's query.
final figuresFindProvider = findProvider();

/// The Pictures tab's query.
final picturesFindProvider = findProvider();

/// The labels of one kind's fields: each id as the family reads it.
final class FindLabels {
  const FindLabels({
    required this.target,
    required this.group,
    required this.choice,
    required this.sort,
    required this.grouping,
    this.namedInMarks = const {},
    this.quick,
  });

  final String Function(String id) target, group, sort, grouping;
  final String Function(String group, String id) choice;

  /// The groups whose marks under the bar say the group too ("From picture: Forest").
  final Set<String> namedInMarks;

  /// The tab's quick mark: the choice that is always offered under the bar.
  final ({String group, String choice})? quick;
}

/// What [fields] offer over [items] with what [query] chose, labelled: the plain values of
/// the look's [FindBar]. An open group without any option (no item has a tag) is left out.
FindValues findValuesOf<T>(Iterable<T> items, ResourceFields<T> fields,
    ResourceQuery query, FindLabels labels) {
  final choices = choicesOf(items, fields, query);
  // An open group's options are ids (a picture, a stage set, a tag's key): the family reads
  // them in the order of their labels.
  final open = {
    for (final g in fields.filters)
      if (g.options == null) g.id,
  };
  return FindValues(
    text: query.text,
    targets: [
      for (final t in choices.targets)
        ChoiceSpec(id: t.id, label: labels.target(t.id), selected: t.on),
    ],
    groups: [
      for (final MapEntry(key: group, value: options) in choices.groups.entries)
        if (options.isNotEmpty)
          FilterGroupSpec(
              id: group,
              label: labels.group(group),
              choices: [
                for (final o in options)
                  ChoiceSpec(
                      id: o.id,
                      label: labels.choice(group, o.id),
                      selected: o.on,
                      count: o.count),
              ]..sortIf(open.contains(group))),
    ],
    groupings: [
      for (final g in choices.groupings)
        ChoiceSpec(id: g.id, label: labels.grouping(g.id), selected: g.on),
    ],
    sorts: [
      for (final s in choices.sorts)
        ChoiceSpec(id: s.id, label: labels.sort(s.id), selected: s.on),
    ],
    descending: choices.descending,
    descendingFirst: choices.descendingFirst,
    namedInMarks: labels.namedInMarks,
    quick: labels.quick,
  );
}

extension on List<ChoiceSpec> {
  /// By label, if [open].
  void sortIf(bool open) {
    if (open) sort((a, b) => compareTags(a.label, b.label));
  }
}

/// The one bar of a library tab or a chooser over [items] (design system section 9): search,
/// targets, filters with marks, sort and the [door]; every change gives the new [query] to
/// [onQuery].
class LibraryFindBar<T> extends StatelessWidget {
  const LibraryFindBar({
    super.key,
    required this.items,
    required this.fields,
    required this.query,
    required this.onQuery,
    required this.labels,
    this.door,
    this.extras = const [],
  });

  final List<T> items;
  final ResourceFields<T> fields;
  final ResourceQuery query;
  final ValueChanged<ResourceQuery> onQuery;
  final FindLabels labels;
  final ActionSpec? door;
  final List<Widget> extras;

  @override
  Widget build(BuildContext context) => FindBar(
        values: findValuesOf(items, fields, query, labels),
        onText: (text) => onQuery(query.withText(text)),
        onTargets: (targets) => onQuery(query
            .withTargets(targets, all: [for (final t in fields.targets) t.id])),
        onChosen: (group, chosen) => onQuery(query.withChosen(group, chosen)),
        onGrouping: (group) => onQuery(query.withGroup(group)),
        onSort: (sort) =>
            onQuery(query.withSort(sort.key, descending: sort.descending)),
        onClear: () => onQuery(ResourceQuery(
            text: query.text,
            targets: query.targets,
            sort: query.sort,
            descending: query.descending,
            group: query.group)),
        door: door,
        extras: extras,
      );
}

/// The note of a tab the [query] leaves nothing of: which search word or filter to drop
/// ([dropsThatHelp]) and "Clear".
Widget nothingFoundOf<T>(BuildContext context, Iterable<T> items,
    ResourceFields<T> fields, ResourceQuery query, FindLabels labels,
    {required ValueChanged<ResourceQuery> onQuery}) {
  final l10n = AppLocalizations.of(context);
  return NothingFound(
    drops: [
      for (final drop in dropsThatHelp(items, fields, query))
        switch (drop) {
          DropText() => l10n.lookSearchWord(query.text.trim()),
          DropGroup(:final group) => l10n.lookFilterNamed(labels.group(group)),
        },
    ],
    onClear: () => onQuery(query.cleared()),
  );
}

/// The "Pick" button under a tab's bar: starts pick mode (a long press on an item does too).
Widget pickButton(BuildContext context,
        {required String keyName, required VoidCallback onPressed}) =>
    KritzelThemeScope.of(context).shapes.smallAction(ActionSpec(
        key: ValueKey(keyName),
        label: AppLocalizations.of(context).lookPick,
        icon: KIcons.select,
        onPressed: onPressed));

/// Says that [count] picked items had no room for every tag (nothing if 0).
void showTagsNoRoom(BuildContext context, int count) {
  if (count == 0) return;
  showNote(context,
      AppLocalizations.of(context).findTagsNoRoom(count, TagLimits.maxPerItem),
      key: const ValueKey('tagsNoRoom'));
}

/// Asks for the tags to add to [count] picked items (the family's tags, [suggestions] from the
/// library); null if cancelled, else the tags typed (normalized by the caller's store).
Future<List<String>?> askTagsToAdd(BuildContext context,
        {required int count, required List<TagCount> suggestions}) =>
    showPaperDialog<List<String>>(context,
        builder: (_) =>
            _TagsToAddDialog(count: count, suggestions: suggestions));

class _TagsToAddDialog extends StatefulWidget {
  const _TagsToAddDialog({required this.count, required this.suggestions});

  final int count;
  final List<TagCount> suggestions;

  @override
  State<_TagsToAddDialog> createState() => _TagsToAddDialogState();
}

class _TagsToAddDialogState extends State<_TagsToAddDialog> {
  var _tags = const <String>[];
  final _field = TextEditingController();

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  void _add(String text) {
    if (normalizeTag(text) == null) return;
    setState(() {
      _tags = normalizeTags([..._tags, text]);
      _field.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final own = {for (final tag in _tags) tagKey(tag)};
    final suggested = [
      for (final s in widget.suggestions)
        if (!own.contains(tagKey(s.tag))) s.tag,
    ].take(12);
    return PaperDialog(
      key: const ValueKey('tagsToAddDialog'),
      title: l10n.findTagsToAdd(widget.count),
      body: SizedBox(
        width: 420,
        child: Builder(
          builder: (context) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final tag in _tags)
                  InputChip(
                    key: ValueKey('tagsToAdd-$tag'),
                    label: Text(tag),
                    onDeleted: () => setState(() => _tags = [
                          for (final t in _tags)
                            if (t != tag) t,
                        ]),
                  ),
              ]),
              TextField(
                key: const ValueKey('tagsToAddField'),
                controller: _field,
                autofocus: true,
                maxLength: TagLimits.maxLength,
                decoration: InputDecoration(
                    labelText: l10n.tagAddHint,
                    prefixIcon: const SizedBox.square(
                        dimension: 48,
                        child: Center(child: DrawnIcon(KIcons.tag, size: 24)))),
                onSubmitted: _add,
              ),
              if (suggested.isNotEmpty)
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final tag in suggested)
                    ActionChip(
                      key: ValueKey('tagsToAddSuggestion-$tag'),
                      avatar: const DrawnIcon(KIcons.add, size: 20),
                      label: Text(tag),
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      onPressed: () => _add(tag),
                    ),
                ]),
            ],
          ),
        ),
      ),
      actions: [
        ActionSpec(
          key: const ValueKey('tagsToAddCancel'),
          label: l10n.cancel,
          rank: ActionRank.secondary,
          onPressed: () => Navigator.of(context).pop(),
        ),
        ActionSpec(
          key: const ValueKey('tagsToAddOk'),
          label: l10n.findTagsAdd,
          // a tag still in the field counts too
          onPressed: () =>
              Navigator.of(context).pop(normalizeTags([..._tags, _field.text])),
        ),
      ],
    );
  }
}
