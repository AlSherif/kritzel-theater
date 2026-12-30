// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/resources/resources.dart';

typedef _Item = ({String name, List<String> tags, String kind, int size});

const _Item _dragon = (
  name: 'Drache Grünling',
  tags: ['Ritter', 'Wald'],
  kind: 'figure',
  size: 3
);
const _Item _knight =
    (name: 'Ritter Fuß', tags: ['ritter'], kind: 'figure', size: 1);
const _Item _castle = (name: 'Burg', tags: [], kind: 'background', size: 9);
const _Item _tree = (name: 'baum', tags: ['Wald'], kind: 'background', size: 5);
const _items = [_dragon, _knight, _castle, _tree];

final _fields = ResourceFields<_Item>(
  targets: [
    SearchTarget('name', (i) => [i.name]),
    SearchTarget('tags', (i) => i.tags),
  ],
  filters: [
    FilterGroup('kind', (i) => {i.kind},
        options: const ['figure', 'background']),
    FilterGroup('tags', (i) => {for (final t in i.tags) t.toLowerCase()}),
    FilterGroup('big', (i) => {i.size > 4 ? 'yes' : 'no'},
        options: const ['yes', 'no']),
  ],
  sorts: [
    SortKey('size', (a, b) => a.size.compareTo(b.size), descendingFirst: true),
    SortKey(
        'name', (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())),
  ],
  groupings: [
    Grouping('tag', (i) => [for (final t in i.tags) t.toLowerCase()]),
    Grouping('kind', (i) => [i.kind], order: (a, b) => b.compareTo(a)),
  ],
);

List<String> _names(ResourceQuery query) => [
      for (final group in applyQuery(_items, _fields, query))
        for (final item in group.items) item.name,
    ];

void main() {
  group('matchesText', () {
    test('an empty text matches everything', () {
      expect(matchesText('', const []), isTrue);
      expect(matchesText('   ', const ['x']), isTrue);
    });

    test('upper and lower case make no difference', () {
      expect(matchesText('DRACHE', const ['drache']), isTrue);
      expect(matchesText('drache', const ['Der DRACHE']), isTrue);
    });

    test('a letter with a diacritic equals its base letter, both ways', () {
      expect(matchesText('grunling', const ['Grünling']), isTrue);
      expect(matchesText('Grünling', const ['Grunling']), isTrue);
      expect(matchesText('cafe', const ['Café']), isTrue);
    });

    test('ß equals ss, both ways', () {
      expect(matchesText('fuss', const ['Fuß']), isTrue);
      expect(matchesText('Fuß', const ['FUSS']), isTrue);
    });

    test('every word must be found, each in any haystack', () {
      expect(matchesText('ritter wald', const ['Ritter', 'Im Wald']), isTrue);
      expect(matchesText('ritter  meer', const ['Ritter', 'Im Wald']), isFalse);
      expect(matchesText('rit', const ['Ritter']), isTrue,
          reason: 'a part of a word is enough');
    });

    test('nothing to read matches no word', () {
      expect(matchesText('x', const []), isFalse);
    });
  });

  group('ResourceQuery', () {
    test('counts the groups in use and knows when it narrows', () {
      const empty = ResourceQuery();
      expect(empty.groupsInUse, 0);
      expect(empty.isNarrowing, isFalse);
      final q = empty.toggled('kind', 'figure').toggled('tags', 'wald');
      expect(q.groupsInUse, 2);
      expect(q.isNarrowing, isTrue);
      expect(q.toggled('kind', 'figure').groupsInUse, 1);
      expect(q.toggled('kind', 'figure').chosen.containsKey('kind'), isFalse);
      expect(empty.withText(' a ').isNarrowing, isTrue);
      expect(empty.withSort('name').withGroup('tag').isNarrowing, isFalse);
    });

    test('all targets on reads as the empty set', () {
      const q = ResourceQuery();
      expect(q.withTargets({'name'}, all: ['name', 'tags']).targets, {'name'});
      expect(q.withTargets({'name', 'tags'}, all: ['name', 'tags']).targets,
          isEmpty);
    });

    test('cleared drops the text and the filters, keeps the rest', () {
      final q = const ResourceQuery(text: 'x', targets: {'name'})
          .toggled('kind', 'figure')
          .withSort('name', descending: true)
          .withGroup('tag');
      final cleared = q.cleared();
      expect(cleared.text, '');
      expect(cleared.chosen, isEmpty);
      expect(cleared.targets, {'name'});
      expect(cleared.sort, 'name');
      expect(cleared.descending, isTrue);
      expect(cleared.group, 'tag');
    });

    test('is a value', () {
      final a = const ResourceQuery(text: 'x').toggled('kind', 'figure');
      final b = const ResourceQuery(text: 'x').toggled('kind', 'figure');
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(b.toggled('kind', 'background')));
    });
  });

  group('applyQuery', () {
    test('without anything: everything, by the first sort key in its direction',
        () {
      expect(_names(const ResourceQuery()),
          ['Burg', 'baum', 'Drache Grünling', 'Ritter Fuß']);
    });

    test('the text is read in every target, or only in those switched on', () {
      expect(_names(const ResourceQuery(text: 'ritter')),
          ['Drache Grünling', 'Ritter Fuß']);
      expect(_names(const ResourceQuery(text: 'ritter', targets: {'name'})),
          ['Ritter Fuß']);
      expect(
          _names(const ResourceQuery(text: 'ritter', targets: {'elsewhere'})),
          ['Drache Grünling', 'Ritter Fuß'],
          reason: 'a target the fields do not know is ignored');
    });

    test('choices in a group add up, groups narrow each other', () {
      final wald = const ResourceQuery().toggled('tags', 'wald');
      expect(_names(wald), ['baum', 'Drache Grünling']);
      expect(_names(wald.toggled('tags', 'ritter')),
          ['baum', 'Drache Grünling', 'Ritter Fuß']);
      expect(_names(wald.toggled('kind', 'figure')), ['Drache Grünling']);
    });

    test('an unknown group or sort is ignored', () {
      expect(
          _names(
              const ResourceQuery(sort: 'colour').toggled('weather', 'rain')),
          hasLength(4));
    });

    test('the sort and its direction', () {
      expect(_names(const ResourceQuery(sort: 'name')),
          ['baum', 'Burg', 'Drache Grünling', 'Ritter Fuß']);
      expect(_names(const ResourceQuery(sort: 'name', descending: true)),
          ['Ritter Fuß', 'Drache Grünling', 'Burg', 'baum']);
      expect(_names(const ResourceQuery(sort: 'size', descending: false)),
          ['Ritter Fuß', 'Drache Grünling', 'baum', 'Burg']);
    });

    test('groups: an item in each of its groups, those without one last', () {
      final groups =
          applyQuery(_items, _fields, const ResourceQuery(group: 'tag'));
      expect([for (final g in groups) g.key], ['ritter', 'wald', null]);
      expect([for (final i in groups[0].items) i.name],
          ['Drache Grünling', 'Ritter Fuß']);
      expect([for (final i in groups[1].items) i.name],
          ['baum', 'Drache Grünling']);
      expect([for (final i in groups[2].items) i.name], ['Burg']);
    });

    test('groups come in the grouping\'s own order', () {
      final groups =
          applyQuery(_items, _fields, const ResourceQuery(group: 'kind'));
      expect([for (final g in groups) g.key], ['figure', 'background']);
    });

    test('nothing left is one empty group; an unknown grouping is none', () {
      final groups =
          applyQuery(_items, _fields, const ResourceQuery(text: 'zzz'));
      expect(groups.single.items, isEmpty);
      expect(
          applyQuery(_items, _fields, const ResourceQuery(group: 'colour'))
              .single
              .items,
          hasLength(4));
    });
  });

  group('optionCounts', () {
    test('counts what would remain with the text and the other groups', () {
      final counts = optionCounts(_items, _fields, const ResourceQuery());
      expect(counts['kind'], {'figure': 2, 'background': 2});
      expect(counts['tags'], {'ritter': 2, 'wald': 2});
      expect(counts['big'], {'yes': 2, 'no': 2});
      expect(counts['kind']!.keys, ['figure', 'background'],
          reason: 'fixed options keep their order');
    });

    test('a group\'s own choice does not lower its counts; others do', () {
      final q = const ResourceQuery().toggled('kind', 'figure');
      final counts = optionCounts(_items, _fields, q);
      expect(counts['kind'], {'figure': 2, 'background': 2});
      expect(counts['tags'], {'ritter': 2, 'wald': 1});
      expect(counts['big'], {'yes': 0, 'no': 2});
      expect(optionCounts(_items, _fields, q.withText('drache'))['kind'],
          {'figure': 1, 'background': 0});
    });

    test('a chosen open option no item has stays listed', () {
      final q = const ResourceQuery().toggled('tags', 'meer');
      expect(optionCounts(_items, _fields, q)['tags'],
          {'meer': 0, 'ritter': 2, 'wald': 2});
    });
  });

  group('dropsThatHelp', () {
    test('names the text or the group whose removal leaves something', () {
      final q = const ResourceQuery(text: 'burg').toggled('kind', 'figure');
      final drops = dropsThatHelp(_items, _fields, q);
      expect(drops, hasLength(2), reason: 'either removal leaves something');
      expect(drops.first, isA<DropText>());
      expect((drops.last as DropGroup).group, 'kind');
      final one = dropsThatHelp(
          _items, _fields, q.toggled('big', 'yes').withText('drache'));
      expect((one.single as DropGroup).group, 'big');
      final text =
          dropsThatHelp(_items, _fields, const ResourceQuery(text: 'zzz'));
      expect(text.single, isA<DropText>());
    });

    test('is empty when no single removal helps', () {
      final q = const ResourceQuery(text: 'zzz').toggled('tags', 'meer');
      expect(dropsThatHelp(_items, _fields, q), isEmpty);
    });
  });

  group('choicesOf', () {
    test('offers every target, sort and grouping, with what is on', () {
      final c = choicesOf(_items, _fields, const ResourceQuery());
      expect(c.targets.every((t) => t.on), isTrue,
          reason: 'no target chosen searches them all');
      expect([for (final s in c.sorts) (s.id, s.on)],
          [('size', true), ('name', false)]);
      expect(c.descending, isTrue, reason: "the first key's own direction");
      expect(c.descendingFirst, {'size'});
      expect(c.groupings.any((g) => g.on), isFalse);

      final narrowed = choicesOf(
          _items,
          _fields,
          const ResourceQuery(
              targets: {'tags', 'gone'}, sort: 'name', group: 'kind'));
      expect([for (final t in narrowed.targets) (t.id, t.on)],
          [('name', false), ('tags', true)]);
      expect(narrowed.descending, isFalse);
      expect([for (final g in narrowed.groupings) (g.id, g.on)],
          [('tag', false), ('kind', true)]);
    });

    test('counts each option and marks the chosen ones', () {
      final c = choicesOf(
          _items, _fields, const ResourceQuery().toggled('kind', 'background'));
      expect([for (final o in c.groups['kind']!) (o.id, o.on, o.count)],
          [('figure', false, 2), ('background', true, 2)]);
      // The other groups count within the backgrounds.
      expect([for (final o in c.groups['big']!) (o.id, o.count)],
          [('yes', 2), ('no', 0)]);
    });

    test('a chosen option no item carries is still offered, to take it back',
        () {
      final c = choicesOf(
          _items, _fields, const ResourceQuery().toggled('tags', 'meer'));
      expect(c.groups['tags'], contains((id: 'meer', on: true, count: 0)));
    });

    test('a chooser\'s fields keep the targets and sorts only', () {
      final chooser = _fields.searchAndSort();
      expect(chooser.filters, isEmpty);
      expect(chooser.groupings, isEmpty);
      final c = choicesOf(_items, chooser, const ResourceQuery());
      expect(c.groups, isEmpty);
      expect(c.targets, hasLength(2));
      expect(c.sorts, hasLength(2));
    });
  });

  group('groupsByLabel', () {
    const List<ResourceGroup<String>> groups = [
      (key: 'id-1', items: ['a']),
      (key: 'id-2', items: ['b', 'c']),
      (key: 'id-3', items: ['c', 'd']),
      (key: 'id-4', items: ['e']),
      (key: null, items: ['f']),
    ];

    test('orders by label, then the unnamed, then the group without a key', () {
      final ordered = groupsByLabel(
          groups, {'id-1': 'Zoo', 'id-2': 'beach', 'id-4': 'Äpfel'});
      expect([for (final g in ordered) g.key],
          ['id-4', 'id-2', 'id-1', 'id-3', null]);
    });

    test('makes one group of the unknown ones, each item once', () {
      final ordered = groupsByLabel(groups, {'id-1': 'Zoo'}, unknownAs: 'gone');
      expect([for (final g in ordered) g.key], ['id-1', 'gone', null]);
      expect(ordered[1].items, ['b', 'c', 'd', 'e']);
      // Nothing unknown: no such group.
      expect([
        for (final g in groupsByLabel(groups.sublist(0, 1), {'id-1': 'Zoo'},
            unknownAs: 'gone'))
          g.key
      ], [
        'id-1'
      ]);
    });
  });
}
