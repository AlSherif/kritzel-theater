// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/golden.dart';
import '../../../support/look.dart';
import '../../../support/media.dart';

/// The tab's choices as a test keeps them.
class _State {
  String text = '';
  Set<String> targets = {'name', 'tags'};
  Map<String, Set<String>> chosen = {};
  String? grouping;
  String sort = 'newest';
  bool descending = true;

  FindValues values({bool german = false, bool filters = true}) => FindValues(
        text: text,
        targets: [
          ChoiceSpec(
              id: 'name', label: 'Name', selected: targets.contains('name')),
          ChoiceSpec(
              id: 'tags',
              label: german ? 'Schlagwörter' : 'Tags',
              selected: targets.contains('tags')),
        ],
        groups: [
          if (filters) ...[
            FilterGroupSpec(
                id: 'kind',
                label: german ? 'Art' : 'Kind',
                choices: [
                  for (final (id, label, count) in [
                    ('animal', german ? 'Tier' : 'Animal', 3),
                    ('thing', german ? 'Ding' : 'Thing', 1),
                  ])
                    ChoiceSpec(
                        id: id,
                        label: label,
                        // the other group narrows the counts
                        count: chosen['used']?.isNotEmpty ?? false ? 1 : count,
                        selected: chosen['kind']?.contains(id) ?? false),
                ]),
            FilterGroupSpec(
                id: 'used',
                label: german ? 'Verwendet' : 'Used',
                choices: [
                  ChoiceSpec(
                      id: 'no',
                      label: german ? 'Noch nicht verwendet' : 'Not used yet',
                      count: 2,
                      selected: chosen['used']?.contains('no') ?? false),
                ]),
            FilterGroupSpec(
                id: 'picture',
                label: german ? 'Aus Bild' : 'From picture',
                choices: [
                  ChoiceSpec(
                      id: 'forest',
                      label: german ? 'Wald' : 'Forest',
                      count: 2,
                      selected: chosen['picture']?.contains('forest') ?? false),
                ]),
          ],
        ],
        groupings: [
          if (filters)
            ChoiceSpec(
                id: 'picture',
                label: german ? 'Bild' : 'Picture',
                selected: grouping == 'picture'),
        ],
        sorts: [
          ChoiceSpec(
              id: 'newest',
              label: german ? 'Datum' : 'Date',
              selected: sort == 'newest'),
          ChoiceSpec(id: 'name', label: 'Name', selected: sort == 'name'),
        ],
        descending: descending,
        descendingFirst: const {'newest'},
        namedInMarks: const {'picture'},
        quick: filters ? (group: 'used', choice: 'no') : null,
      );
}

/// A [FindBar] over a [_State], rebuilt on every change as a tab does.
class _Bar extends StatefulWidget {
  const _Bar(this.state,
      {this.german = false, this.filters = true, this.door = true});

  final _State state;
  final bool german, filters, door;

  @override
  State<_Bar> createState() => _BarState();
}

class _BarState extends State<_Bar> {
  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    void change(VoidCallback f) => setState(f);
    return FindBar(
      values: s.values(german: widget.german, filters: widget.filters),
      onText: (t) => change(() => s.text = t),
      onTargets: (t) => change(() => s.targets = t),
      onChosen: (g, c) => change(() => s.chosen[g] = c),
      onGrouping: (g) => change(() => s.grouping = g),
      onSort: (c) => change(() {
        s.sort = c.key;
        s.descending = c.descending;
      }),
      onClear: () => change(s.chosen.clear),
      door: widget.door
          ? ActionSpec(
              key: const ValueKey('door'),
              label: widget.german ? 'Geschichte erstellen' : 'Create a story',
              icon: KIcons.storyCreate,
              onPressed: () {})
          : null,
      extras: [
        KritzelThemeScope.of(context).shapes.smallAction(ActionSpec(
            key: const ValueKey('pick'),
            label: widget.german ? 'Auswählen' : 'Pick',
            icon: KIcons.select,
            onPressed: () {})),
      ],
    );
  }
}

void main() {
  Future<MediaResources> ready(WidgetTester tester, Size size) async {
    final media = await loadTestMedia(tester);
    await tester.runAsync(loadThemeFonts);
    setGoldenView(tester, size, pixelRatio: 1);
    return media;
  }

  for (final size in {
    'a small phone': const Size(320, 640),
    ...goldenSizes,
  }.entries) {
    testWidgets(
        'the bar never overflows on ${size.key}: German and English, text '
        'scale 1.0 and 2.0, with marks; the field keeps its width and the '
        'buttons their size', (tester) async {
      final media = await ready(tester, size.value);
      for (final preset in testPresets) {
        for (final german in [false, true]) {
          for (final scale in [1.0, 2.0]) {
            final state = _State()
              ..chosen = {
                'kind': {'animal'},
                'picture': {'forest'},
              };
            await tester.pumpWidget(lookTestApp(media,
                preset: preset,
                textScale: scale,
                locale: Locale(german ? 'de' : 'en'),
                child: Padding(
                    key: ValueKey('$preset $german $scale'),
                    padding: const EdgeInsets.all(12),
                    child: _Bar(state, german: german))));
            await tester.pump();
            final why = '$preset, ${german ? 'de' : 'en'}, text scale $scale';
            expect(tester.takeException(), isNull, reason: why);
            expect(
                tester
                    .getSize(find.byKey(const ValueKey('filterBarSearch')))
                    .width,
                greaterThanOrEqualTo(FilterBar.minFieldWidth),
                reason: why);
            for (final key in [
              'filterBarFilter',
              'filterBarSort',
              'filterBarTargets',
              'door',
              'pick',
              'findQuick',
              'filterMark-kind-animal',
            ]) {
              final box = tester.getSize(find.byKey(ValueKey(key)));
              expect(box.width, greaterThanOrEqualTo(48), reason: '$key, $why');
              expect(box.height, greaterThanOrEqualTo(48),
                  reason: '$key, $why');
            }
          }
        }
      }
    });
  }

  testWidgets('it says what is in use: filters, sort, targets and each mark',
      (tester) async {
    final handle = tester.ensureSemantics();
    final media = await ready(tester, goldenSizes['phone portrait']!);
    final state = _State()
      ..sort = 'name'
      ..descending = false
      ..chosen = {
        'kind': {'animal'},
        'picture': {'forest'},
      };
    await tester.pumpWidget(lookTestApp(media, child: _Bar(state)));
    await tester.pump();
    expect(find.bySemanticsLabel('Filter, 2 in use'), findsOneWidget);
    expect(find.bySemanticsLabel('Sorted by Name'), findsOneWidget);
    expect(find.byTooltip('Searching in: Name, Tags'), findsOneWidget);
    expect(find.bySemanticsLabel('Remove filter Animal'), findsOneWidget);
    // A mark of an open group names its group.
    expect(find.bySemanticsLabel('Remove filter From picture: Forest'),
        findsOneWidget);
    // All targets are on: no mark on the targets' button.
    expect(find.byKey(const ValueKey('filterBarTargetsMark')), findsNothing);

    // One target off: the button says so and shows its mark; the last one stays on.
    await tester.tap(find.byKey(const ValueKey('filterBarTargets')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('filterBarTarget-tags')));
    await tester.pumpAndSettle();
    expect(state.targets, {'name'});
    expect(find.byTooltip('Searching in: Name'), findsOneWidget);
    expect(find.byKey(const ValueKey('filterBarTargetsMark')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('filterBarTargets')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('filterBarTarget-name')));
    await tester.pumpAndSettle();
    expect(state.targets, {'name'}, reason: 'a search reads something');
    handle.dispose();
  });

  testWidgets(
      'the quick mark sets its filter, a mark takes one back, "Clear" all; '
      'the sheet ticks and its counts follow', (tester) async {
    final media = await ready(tester, goldenSizes['tablet portrait']!);
    final state = _State();
    await tester.pumpWidget(lookTestApp(media, child: _Bar(state)));
    await tester.pump();
    expect(find.byKey(const ValueKey('filterMarksClear')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('findQuick')));
    await tester.pumpAndSettle();
    expect(state.chosen['used'], {'no'});
    expect(find.byKey(const ValueKey('findQuick')), findsNothing,
        reason: 'in use it is a mark');
    expect(find.byKey(const ValueKey('filterMark-used-no')), findsOneWidget);

    // The sheet: the other group's counts are those within "Not used yet".
    await tester.tap(find.byKey(const ValueKey('filterBarFilter')));
    await tester.pumpAndSettle();
    expect(find.text('Animal (1)'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('filter-used-no')));
    await tester.pumpAndSettle();
    expect(state.chosen['used'], isEmpty);
    expect(find.text('Animal (3)'), findsOneWidget,
        reason: 'the open sheet follows the choices');
    await tester.tap(find.byKey(const ValueKey('filter-kind-animal')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('filter-picture-forest')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('group-picture')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('filterSheetDone')));
    await tester.pumpAndSettle();
    expect(state.grouping, 'picture');
    expect(state.chosen['kind'], {'animal'});

    await tester.tap(find.byKey(const ValueKey('filterMark-kind-animal')));
    await tester.pumpAndSettle();
    expect(state.chosen['kind'], isEmpty);
    expect(find.byKey(const ValueKey('filterMark-picture-forest')),
        findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('filterMark-picture-forest')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('findQuick')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('another sort key starts in its own direction', (tester) async {
    final media = await ready(tester, goldenSizes['phone portrait']!);
    final state = _State();
    await tester.pumpWidget(lookTestApp(media, child: _Bar(state)));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('filterBarSort')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sort-name')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sortDone')));
    await tester.pumpAndSettle();
    expect((state.sort, state.descending), ('name', false));
    // Back to the date: downwards again (the newest first); "Ascending" turns it round.
    await tester.tap(find.byKey(const ValueKey('filterBarSort')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sort-newest')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sortDone')));
    await tester.pumpAndSettle();
    expect((state.sort, state.descending), ('newest', true));
    await tester.tap(find.byKey(const ValueKey('filterBarSort')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sort-ascending')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sortDone')));
    await tester.pumpAndSettle();
    expect((state.sort, state.descending), ('newest', false));
  });

  testWidgets('a chooser searches and sorts: no filter button, no quick mark',
      (tester) async {
    final media = await ready(tester, goldenSizes['phone portrait']!);
    final state = _State();
    await tester.pumpWidget(
        lookTestApp(media, child: _Bar(state, filters: false, door: false)));
    await tester.pump();
    expect(find.byKey(const ValueKey('filterBarSearch')), findsOneWidget);
    expect(find.byKey(const ValueKey('filterBarSort')), findsOneWidget);
    expect(find.byKey(const ValueKey('filterBarFilter')), findsNothing);
    expect(find.byKey(const ValueKey('findQuick')), findsNothing);
    await tester.enterText(find.byType(TextField), 'fox');
    expect(state.text, 'fox');
  });

  testWidgets('nothing found: what to try without, and one tap back',
      (tester) async {
    final media = await ready(tester, goldenSizes['phone portrait']!);
    var cleared = 0;
    await tester.pumpWidget(lookTestApp(media,
        child: NothingFound(
            drops: const ['the word “fox”', 'the filter “Kind”'],
            onClear: () => cleared++)));
    await tester.pump();
    expect(find.byKey(const ValueKey('nothingFound')), findsOneWidget);
    expect(find.textContaining('the word “fox”'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('nothingFoundClear')));
    expect(cleared, 1);
    // Nothing would help alone: no "Try without".
    await tester.pumpWidget(lookTestApp(media,
        child: NothingFound(drops: const [], onClear: () {})));
    await tester.pump();
    expect(find.byKey(const ValueKey('nothingFoundTry')), findsNothing);
  });
}
