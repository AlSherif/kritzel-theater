// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/themes/components/presentation/parts.dart';
import 'package:kritzel_theater/features/themes/components/presentation/theme_data.dart'
    show paperWhite;
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../tool/themes_gallery/component_demos.dart';
import '../../../../tool/themes_gallery/made_up.dart';
import '../../../support/golden.dart';
import '../../../support/look.dart';
import '../../../support/media.dart';

/// The components' acceptance (plan theme-components): sizes, text scale, touch targets,
/// semantics, contrast and the finding and page components' rules.
void main() {
  Future<MediaResources> ready(WidgetTester tester, Size size) async {
    final media = await loadTestMedia(tester);
    await tester.runAsync(loadThemeFonts);
    setGoldenView(tester, size, pixelRatio: 1);
    return media;
  }

  Widget scrolling(Widget child) =>
      SingleChildScrollView(padding: const EdgeInsets.all(12), child: child);

  for (final size in goldenSizes.entries) {
    testWidgets(
        'every component fits ${size.key} in every preset, in German and English, '
        'also at text scale 2.0', (tester) async {
      final media = await ready(tester, size.value);
      final figure = await madeUpCutOut(tester);
      addTearDown(figure.dispose);
      final demos = componentDemos(RawImageProvider(figure));
      for (final preset in testPresets) {
        for (final locale in const [Locale('de'), Locale('en')]) {
          for (final scale in [1.0, 2.0]) {
            for (final demo in demos) {
              await tester.pumpWidget(lookTestApp(media,
                  preset: preset,
                  locale: locale,
                  textScale: scale,
                  fill: true,
                  child: KeyedSubtree(
                      key: ValueKey('$preset $locale $scale ${demo.id}'),
                      child: scrolling(Builder(builder: demo.builder)))));
              await tester.pump();
              expect(tester.takeException(), isNull,
                  reason: '${demo.id} in $preset, $locale, text scale $scale');
            }
          }
        }
      }
    });
  }

  testWidgets(
      'what can be tapped is at least 48 by 48, a primary action 64 high, '
      'in every preset and at a tablet\'s scale', (tester) async {
    final media = await ready(tester, goldenSizes['tablet portrait']!);
    for (final preset in testPresets) {
      for (final scale in [1.0, 1.7]) {
        for (final demo in componentDemos(null)) {
          await tester.pumpWidget(lookTestApp(media,
              preset: preset,
              scale: scale,
              fill: true,
              child: KeyedSubtree(
                  key: ValueKey('$preset $scale ${demo.id}'),
                  child: scrolling(Builder(builder: demo.builder)))));
          await tester.pump();
          for (final e in find.byType(Pressable).evaluate()) {
            final box = e.renderObject! as RenderBox;
            expect(box.size.width, greaterThanOrEqualTo(48),
                reason: '${(e.widget as Pressable).label} in $preset');
            expect(box.size.height, greaterThanOrEqualTo(48),
                reason: '${(e.widget as Pressable).label} in $preset');
          }
          if (demo.id == 'button') {
            expect(
                tester
                    .getSize(find.byKey(const ValueKey('demoPrimary')))
                    .height,
                greaterThanOrEqualTo(64),
                reason: preset);
          }
        }
      }
    }
  });

  testWidgets(
      'a button\'s label takes two lines before it shrinks, and is never cut',
      (tester) async {
    final media = await ready(tester, const Size(700, 600));
    for (final preset in testPresets) {
      Future<Size> at(double width) async {
        await tester.pumpWidget(lookTestApp(media,
            preset: preset,
            child: SizedBox(
              width: width,
              child: KritzelButton(
                  key: ValueKey('$preset $width'),
                  label: 'Geschichte erstellen',
                  onPressed: () {}),
            )));
        await tester.pump();
        expect(tester.takeException(), isNull, reason: '$preset at $width');
        return tester.getSize(find.byType(KritzelButton));
      }

      final one = await at(640);
      final two = await at(230);
      expect(two.width, lessThanOrEqualTo(230), reason: preset);
      // two lines at full size make it higher; one line of smaller letters would not
      expect(two.height, greaterThan(one.height), reason: preset);
    }
  });

  testWidgets('a written label wraps at full size and shrinks only then',
      (tester) async {
    final fonts = testPenFonts.fonts;
    final look = testLook('kids');
    const text =
        DrawableText('Geschichte erstellen', penFont: 'tech', size: 26);
    final style = look.writing(text.text);
    final wide = fitWritten(text, style, fonts, width: 400);
    expect(wide.lines, 1);
    expect(wide.text.size, 26);
    final two = fitWritten(text, style, fonts, width: 200);
    expect(two.lines, 2);
    expect(two.text.size, 26, reason: 'two lines at full size');
    expect(two.size.height, greaterThan(wide.size.height));
    // a word wider than the line: the lines shrink to the width, no word is cut
    final tight = fitWritten(text, style, fonts, width: 90);
    expect(tight.lines, 2);
    expect(tight.size.width, lessThanOrEqualTo(90));
    // more than two lines: smaller letters
    final long = fitWritten(
        const DrawableText('Eine Geschichte aus der Bibliothek zusammenbauen',
            penFont: 'tech', size: 26),
        style,
        fonts,
        width: 200);
    expect(long.text.size, lessThan(26));
    final scaled = fitWritten(text, style, fonts, width: 400, textScale: 2);
    expect(scaled.size.height, greaterThan(wide.size.height));
    expect(scaled.size.width, lessThanOrEqualTo(400));
  });

  testWidgets(
      'semantics: a heading once, a button once, an icon silent unless labelled',
      (tester) async {
    final handle = tester.ensureSemantics();
    final media = await ready(tester, goldenSizes['phone portrait']!);
    await tester.pumpWidget(lookTestApp(media,
        child: Column(children: [
          const ScreenHeading('Meine Geschichten'),
          KritzelButton(
              label: 'Geschichte erstellen',
              icon: KIcons.storyCreate,
              onPressed: () {}),
          const DrawnIcon(KIcons.scan),
          const DrawnIcon(KIcons.settings, semanticLabel: 'Einstellungen'),
          const WrittenText('Hallo Welt'),
          const DrawnLogo(size: 60),
        ])));
    await tester.pump();
    expect(find.bySemanticsLabel('Meine Geschichten'), findsOneWidget);
    expect(tester.getSemantics(find.bySemanticsLabel('Meine Geschichten')),
        matchesSemantics(label: 'Meine Geschichten', isHeader: true));
    expect(find.bySemanticsLabel('Geschichte erstellen'), findsOneWidget);
    expect(
        tester.getSemantics(find.bySemanticsLabel('Geschichte erstellen')),
        matchesSemantics(
            label: 'Geschichte erstellen',
            isButton: true,
            hasEnabledState: true,
            isEnabled: true,
            isFocusable: true,
            hasTapAction: true));
    expect(find.bySemanticsLabel('Einstellungen'), findsOneWidget);
    expect(find.bySemanticsLabel('Hallo Welt'), findsOneWidget);
    // nothing else speaks: the unlabelled icon and the logo are silent
    final labels = <String>[];
    void visit(SemanticsNode node) {
      if (node.label.isNotEmpty) labels.add(node.label);
      node.visitChildren((child) {
        visit(child);
        return true;
      });
    }

    visit(tester
        .binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!);
    expect(labels..sort(), [
      'Einstellungen',
      'Geschichte erstellen',
      'Hallo Welt',
      'Meine Geschichten',
    ]);
    handle.dispose();
  });

  testWidgets('a button can be tapped while it is drawing in', (tester) async {
    final media = await ready(tester, goldenSizes['phone portrait']!);
    var taps = 0;
    await tester.pumpWidget(lookTestApp(media,
        look: testLook('kids', drawIn: DrawIn.first),
        child: KritzelButton(
            label: 'Geschichte erstellen',
            icon: KIcons.storyCreate,
            onPressed: () => taps++)));
    await tester.pump(const Duration(milliseconds: 50));
    expect(SchedulerBinding.instance.transientCallbackCount, greaterThan(0));
    await tester.tap(find.byType(KritzelButton));
    expect(taps, 1);
    // "less motion": simply there
    await tester.pumpWidget(lookTestApp(media,
        lessMotion: true,
        look: testLook('kids', drawIn: DrawIn.first),
        child: KritzelButton(
            key: const ValueKey('still'),
            label: 'Geschichte erstellen',
            onPressed: () {})));
    await tester.pump();
    expect(SchedulerBinding.instance.transientCallbackCount, 0);
  });

  test('contrast: reading text at least 4.5 : 1, written words and icons 3 : 1',
      () {
    for (final preset in testPresets) {
      final look = testLook(preset);
      final c = look.colours;
      final t = look.material;
      int v(Color colour) => colour.toARGB32();
      void reading(int text, int on, String what) =>
          expect(contrastRatio(text, on), greaterThanOrEqualTo(4.5),
              reason: '$preset: $what');
      void written(int text, int on, String what) =>
          expect(contrastRatio(text, on), greaterThanOrEqualTo(3),
              reason: '$preset: $what');
      reading(c.ink, c.ground, 'ink on the ground');
      reading(c.ink, c.surface, 'ink on a surface');
      reading(c.ink, c.quiet, 'ink on a quiet fill');
      reading(c.accent, c.ground, 'the accent on the ground');
      reading(c.onAccent, c.accent, 'text on the accent');
      reading(c.error, c.ground, 'the error colour');
      final s = t.colorScheme;
      reading(v(s.onSurface), v(t.scaffoldBackgroundColor), 'onSurface');
      reading(v(s.onSurface), v(s.surface), 'onSurface on surface');
      reading(v(s.onPrimary), v(s.primary), 'onPrimary');
      reading(v(s.onSurfaceVariant), v(t.scaffoldBackgroundColor),
          'onSurfaceVariant');
      reading(v(s.onError), v(s.error), 'onError');
      for (var i = 0; i < 5; i++) {
        reading(c.on(c.tint(i), colour: c.ink, ratio: 4.5), c.tint(i),
            'a label on tint $i');
      }
      for (final colour in look.writingPalette) {
        written(colour, c.ground, 'a written word');
      }
      written(look.iconPalette.first, c.ground, 'an icon\'s line');
      final form = look.icons.form(look.preset.iconForm);
      if (form?.looseLine case final line?) {
        written(line, c.ground, 'the form\'s loose line');
      }
      written(c.on(c.main, colour: paperWhite), c.main,
          'the label on a strip in the main colour');
      for (final tone in CaptionTone.values) {
        final caption = CaptionColours.of(look, tone);
        reading(caption.text, caption.plate, 'a caption, ${tone.name}');
        expect(
            caption.worstContrast(CaptionFill.solid), greaterThanOrEqualTo(4.5),
            reason: '$preset: a solid caption over any picture');
        written(caption.line, caption.plate, 'a caption\'s outline');
      }
    }
  });

  group('FilterBar', () {
    Widget bar({int inUse = 2, Widget? door}) => FilterBar(
          text: '',
          onText: (_) {},
          targets: const [
            ChoiceSpec(id: 'name', label: 'Name', selected: true),
            ChoiceSpec(id: 'tags', label: 'Schlagwörter'),
          ],
          onTargets: (_) {},
          filtersInUse: inUse,
          onFilters: () {},
          sortLabel: 'Zuletzt geändert',
          onSort: () {},
          door: door,
        );

    testWidgets(
        'never overflows in phone portrait at text scale 2.0: the buttons fall '
        'back to icons and the field keeps 160', (tester) async {
      final media = await ready(tester, goldenSizes['phone portrait']!);
      for (final preset in testPresets) {
        for (final width in [320.0, 390.0]) {
          for (final scale in [1.0, 2.0]) {
            setGoldenView(tester, Size(width, 844), pixelRatio: 1);
            await tester.pumpWidget(lookTestApp(media,
                preset: preset,
                textScale: scale,
                child: Padding(
                    key: ValueKey('$preset $width $scale'),
                    padding: const EdgeInsets.all(8),
                    child: bar(
                        door: const DrawnIcon(KIcons.add,
                            size: 40, semanticLabel: 'Neu')))));
            await tester.pump();
            final why = '$preset at $width, text scale $scale';
            expect(tester.takeException(), isNull, reason: why);
            expect(
                tester
                    .getSize(find.byKey(const ValueKey('filterBarSearch')))
                    .width,
                greaterThanOrEqualTo(FilterBar.minFieldWidth),
                reason: why);
            for (final key in ['filterBarFilter', 'filterBarSort']) {
              final size = tester.getSize(find.byKey(ValueKey(key)));
              expect(size.width, greaterThanOrEqualTo(48), reason: why);
              expect(size.height, greaterThanOrEqualTo(48), reason: why);
            }
          }
        }
      }
    });

    testWidgets('shows labels where there is room, on a tablet',
        (tester) async {
      final media = await ready(tester, goldenSizes['tablet landscape']!);
      await tester
          .pumpWidget(lookTestApp(media, preset: 'grown', child: bar()));
      await tester.pump();
      expect(find.text('Filter'), findsOneWidget);
      expect(find.text('Zuletzt geändert'), findsOneWidget);
    });

    testWidgets(
        'a rebuild for another reason never takes typed letters; the owner\'s '
        'new text is shown', (tester) async {
      final media = await ready(tester, goldenSizes['phone portrait']!);
      Widget shown({required String text, required int inUse}) =>
          lookTestApp(media,
              child: FilterBar(
                text: text,
                onText: (_) {},
                targets: const [],
                onTargets: (_) {},
                filtersInUse: inUse,
                onFilters: () {},
                sortLabel: 'Name',
                onSort: () {},
              ));
      await tester.pumpWidget(shown(text: '', inUse: 0));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'dra');
      // the owner has not caught up; the count changes
      await tester.pumpWidget(shown(text: '', inUse: 1));
      await tester.pump();
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
          'dra');
      // the owner sets another text (a search from elsewhere, or cleared)
      await tester.pumpWidget(shown(text: 'owl', inUse: 1));
      await tester.pump();
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
          'owl');
    });

    testWidgets('the search\'s X clears it and tells the owner',
        (tester) async {
      final media = await ready(tester, goldenSizes['phone portrait']!);
      final texts = <String>[];
      await tester.pumpWidget(lookTestApp(media,
          child: FilterBar(
            text: 'dra',
            onText: texts.add,
            targets: const [],
            onTargets: (_) {},
            filtersInUse: 0,
            onFilters: () {},
            sortLabel: 'Name',
            onSort: () {},
          )));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('filterBarSearch-clear')));
      await tester.pump();
      expect(texts, ['']);
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
          '');
    });

    testWidgets('says how many filters are in use, and calls back',
        (tester) async {
      final handle = tester.ensureSemantics();
      final media = await ready(tester, goldenSizes['phone portrait']!);
      var filters = 0, sorts = 0;
      String? typed;
      Set<String>? targets;
      await tester.pumpWidget(lookTestApp(media,
          child: FilterBar(
            text: '',
            onText: (t) => typed = t,
            targets: const [
              ChoiceSpec(id: 'name', label: 'Name', selected: true),
              ChoiceSpec(id: 'tags', label: 'Tags'),
            ],
            onTargets: (t) => targets = t,
            filtersInUse: 2,
            onFilters: () => filters++,
            sortLabel: 'Newest',
            onSort: () => sorts++,
          )));
      await tester.pump();
      expect(find.bySemanticsLabel('Filter, 2 in use'), findsOneWidget);
      expect(find.byType(CountBadge), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('filterBarFilter')));
      await tester.tap(find.byKey(const ValueKey('filterBarSort')));
      expect((filters, sorts), (1, 1));
      await tester.enterText(find.byType(TextField), 'Mimi');
      expect(typed, 'Mimi');
      await tester.tap(find.byKey(const ValueKey('filterBarTargets')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(CheckedPopupMenuItem<String>).last);
      await tester.pumpAndSettle();
      expect(targets, {'name', 'tags'});
      handle.dispose();
    });
  });

  testWidgets(
      'FilterMark: three shapes, each announced as "Remove filter …" and removable',
      (tester) async {
    final handle = tester.ensureSemantics();
    final media = await ready(tester, goldenSizes['phone portrait']!);
    final sizes = <String, Size>{};
    for (final preset in ['kids', 'little', 'teens']) {
      var removed = 0, cleared = 0;
      await tester.pumpWidget(lookTestApp(media,
          preset: preset,
          child: FilterMarks(
              key: ValueKey(preset),
              marks: [
                FilterMark(label: 'Tier', onRemove: () => removed++),
                FilterMark(label: 'Spielt mit', onRemove: () {}),
              ],
              onClear: () => cleared++)));
      await tester.pump();
      final mark = find.bySemanticsLabel('Remove filter Tier');
      expect(mark, findsOneWidget, reason: preset);
      expect(
          tester.getSemantics(mark),
          matchesSemantics(
              label: 'Remove filter Tier',
              isButton: true,
              hasEnabledState: true,
              isEnabled: true,
              isFocusable: true,
              hasTapAction: true),
          reason: preset);
      final size = tester.getSize(find.byType(FilterMark).first);
      expect(size.height, greaterThanOrEqualTo(48), reason: preset);
      sizes[preset] = size;
      await tester.tap(find.byType(FilterMark).first);
      expect(removed, 1, reason: preset);
      await tester.tap(find.byKey(const ValueKey('filterMarksClear')));
      expect(cleared, 1, reason: preset);
    }
    // tape, ribbon and neon word are three shapes, not one
    final shapes = {
      for (final preset in ['kids', 'little', 'teens'])
        testLook(preset).shapes.runtimeType,
    };
    expect(shapes, hasLength(3));
    handle.dispose();
  });

  group('FilterSheet', () {
    Future<void> open(WidgetTester tester, MediaResources media,
        {void Function(String, Set<String>)? onChanged,
        void Function(String?)? onGrouping,
        VoidCallback? onClear}) async {
      await tester.pumpWidget(lookTestApp(media,
          child: Builder(
              builder: (context) => KritzelButton(
                  key: UniqueKey(),
                  label: 'Open',
                  onPressed: () => showFilterSheet(context,
                      groups: demoFilterGroups,
                      groupings: demoGroupings,
                      onChanged: onChanged ?? (_, __) {},
                      onGrouping: onGrouping,
                      onClear: onClear)))));
      await tester.pump();
      await tester.tap(find.byType(KritzelButton));
      await tester.pumpAndSettle();
    }

    testWidgets(
        'a bottom sheet in phone portrait, a side panel in phone landscape and '
        'on a tablet', (tester) async {
      for (final size in goldenSizes.entries) {
        final media = await ready(tester, size.value);
        await open(tester, media);
        final side = size.key != 'phone portrait';
        expect(find.byKey(const ValueKey('paperSidePanel')),
            side ? findsOneWidget : findsNothing,
            reason: size.key);
        expect(find.byKey(const ValueKey('paperBottomSheet')),
            side ? findsNothing : findsOneWidget,
            reason: size.key);
        if (side) {
          final panel =
              tester.getRect(find.byKey(const ValueKey('paperSidePanel')));
          expect(panel.right, size.value.width, reason: size.key);
          expect(panel.height, size.value.height, reason: size.key);
        }
        expect(tester.takeException(), isNull, reason: size.key);
        await tester
            .ensureVisible(find.byKey(const ValueKey('filterSheetDone')));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('filterSheetDone')));
        await tester.pumpAndSettle();
        expect(find.byType(FilterSheet), findsNothing, reason: size.key);
      }
    });

    testWidgets('choices change at once, with counts; grouping and clearing',
        (tester) async {
      final media = await ready(tester, goldenSizes['phone portrait']!);
      final changes = <(String, Set<String>)>[];
      final groupings = <String?>[];
      var cleared = 0;
      await open(tester, media,
          onChanged: (g, ids) => changes.add((g, ids)),
          onGrouping: groupings.add,
          onClear: () => cleared++);
      expect(find.text('Tier (12)'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('filter-kind-person')));
      await tester.pump();
      expect(changes.last.$1, 'kind');
      expect(changes.last.$2, {'animal', 'person'});
      await tester.tap(find.byKey(const ValueKey('filter-kind-animal')));
      await tester.pump();
      expect(changes.last.$2, {'person'});
      await tester.tap(find.byKey(const ValueKey('group-kind')));
      await tester.pump();
      expect(groupings.last, 'kind');
      await tester.tap(find.byKey(const ValueKey('group-none')));
      await tester.pump();
      expect(groupings.last, isNull);
      await tester
          .ensureVisible(find.byKey(const ValueKey('filterSheetClear')));
      await tester.tap(find.byKey(const ValueKey('filterSheetClear')));
      await tester.pump();
      expect(cleared, 1);
    });
  });

  testWidgets(
      'a filter sheet built again takes a new group and a selection its '
      'owner changed, and keeps what was ticked in it', (tester) async {
    final media = await ready(tester, const Size(500, 900));
    FilterGroupSpec group(String id, {bool owl = false}) =>
        FilterGroupSpec(id: id, label: id, choices: [
          ChoiceSpec(id: 'owl', label: '$id owl', selected: owl),
          ChoiceSpec(id: 'fox', label: '$id fox'),
        ]);
    Widget shown(List<FilterGroupSpec> groups) => lookTestApp(media,
        child: SingleChildScrollView(
            child: FilterSheet(groups: groups, onChanged: (_, __) {})));
    bool ticked(String key) =>
        tester.widget<FilterChip>(find.byKey(ValueKey(key))).selected;

    await tester.pumpWidget(shown([group('a', owl: true)]));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('filter-a-fox')));
    await tester.pump();
    expect((ticked('filter-a-owl'), ticked('filter-a-fox')), (true, true));
    // a new group arrives: no error, and what was ticked here stays
    await tester.pumpWidget(shown([group('a', owl: true), group('b')]));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect((ticked('filter-a-owl'), ticked('filter-a-fox')), (true, true));
    expect(ticked('filter-b-owl'), isFalse);
    // the owner takes a filter away itself (a mark removed): the sheet follows
    await tester.pumpWidget(shown([group('a'), group('b')]));
    await tester.pump();
    expect((ticked('filter-a-owl'), ticked('filter-a-fox')), (false, false));
  });

  testWidgets('the sort dialog gives the key and the direction',
      (tester) async {
    final media = await ready(tester, goldenSizes['phone portrait']!);
    SortChoice? choice;
    await tester.pumpWidget(lookTestApp(media,
        child: Builder(
            builder: (context) => KritzelButton(
                label: 'Open',
                onPressed: () async => choice = await showSortDialog(context,
                    keys: const [
                      ChoiceSpec(id: 'new', label: 'Newest'),
                      ChoiceSpec(id: 'name', label: 'Name'),
                    ],
                    chosen: 'new',
                    descending: true)))));
    await tester.pump();
    await tester.tap(find.byType(KritzelButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sort-name')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('sort-ascending')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('sortDone')));
    await tester.pumpAndSettle();
    expect(choice, (key: 'name', descending: false));
  });

  testWidgets('PickBar: the count, all, none, the actions and done',
      (tester) async {
    final handle = tester.ensureSemantics();
    final media = await ready(tester, goldenSizes['phone portrait']!);
    final calls = <String>[];
    await tester.pumpWidget(lookTestApp(media,
        child: PickBar(
            count: 3,
            onAll: () => calls.add('all'),
            onNone: () => calls.add('none'),
            onDone: () => calls.add('done'),
            actions: [
              ActionSpec(
                  key: const ValueKey('delete'),
                  label: 'Delete',
                  icon: KIcons.delete,
                  onPressed: () => calls.add('delete')),
            ])));
    await tester.pump();
    expect(find.text('3 picked'), findsOneWidget);
    for (final key in ['pickBarAll', 'pickBarNone', 'delete', 'pickBarDone']) {
      await tester.tap(find.byKey(ValueKey(key)));
    }
    expect(calls, ['all', 'none', 'delete', 'done']);
    handle.dispose();
  });

  testWidgets(
      'ItemPage: the zones under the picture when narrow, beside it when wide',
      (tester) async {
    for (final size in goldenSizes.entries) {
      final media = await ready(tester, size.value);
      await tester.pumpWidget(lookTestApp(media,
          fill: true,
          child: KeyedSubtree(
              key: ValueKey(size.key), child: const ItemPageDemo())));
      await tester.pump();
      expect(tester.takeException(), isNull, reason: size.key);
      final picture =
          tester.getRect(find.byKey(const ValueKey('itemPagePicture')));
      final about = tester.getRect(find.byKey(const ValueKey('itemPageAbout')));
      final belongs =
          tester.getRect(find.byKey(const ValueKey('itemPageBelongsTo')));
      final actions =
          tester.getRect(find.byKey(const ValueKey('itemPageActions')));
      expect(picture.height, greaterThan(100), reason: size.key);
      // the three zones in their order: what it is, what it belongs to, what you can do
      expect(about.bottom, lessThanOrEqualTo(belongs.top), reason: size.key);
      expect(belongs.bottom, lessThanOrEqualTo(actions.top), reason: size.key);
      if (size.value.width >= ItemPage.wideFrom) {
        expect(about.left, greaterThanOrEqualTo(picture.right),
            reason: size.key);
        expect(about.top, lessThan(picture.bottom), reason: size.key);
      } else {
        expect(about.top, greaterThanOrEqualTo(picture.bottom),
            reason: size.key);
      }
    }
  });

  testWidgets('ItemPage: the less used actions sit under "more"',
      (tester) async {
    final media = await ready(tester, goldenSizes['phone portrait']!);
    await tester.pumpWidget(
        lookTestApp(media, fill: true, child: const ItemPageDemo()));
    await tester.pump();
    expect(find.text('Löschen'), findsNothing);
    await tester.ensureVisible(find.byKey(const ValueKey('itemPageMore')));
    await tester.tap(find.byKey(const ValueKey('itemPageMore')));
    await tester.pumpAndSettle();
    expect(find.text('Löschen'), findsOneWidget);
    expect(find.text('Keine Figur'), findsOneWidget);
  });

  testWidgets('a menu opened below another look draws its items in that look',
      (tester) async {
    final media = await ready(tester, goldenSizes['phone portrait']!);
    // the app in the kids' look, the page in the grown-ups' (the parents' area)
    await tester.pumpWidget(lookTestApp(media,
        fill: true,
        child: LookScope(
            look: testLook('grown'),
            themed: true,
            child: const ItemPageDemo())));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const ValueKey('itemPageMore')));
    await tester.tap(find.byKey(const ValueKey('itemPageMore')));
    await tester.pumpAndSettle();
    final item = tester.element(find.text('Löschen'));
    expect(KritzelThemeScope.of(item).preset.id, PresetId.grown);
  });

  testWidgets(
      'written text keeps to its box at a text size beyond the largest the '
      'components count with', (tester) async {
    final media = await ready(tester, goldenSizes['phone portrait']!);
    for (final preset in testPresets) {
      await tester.pumpWidget(lookTestApp(media,
          preset: preset,
          textScale: 3.1,
          child: Column(
              key: ValueKey(preset),
              mainAxisSize: MainAxisSize.min,
              children: [
                const ScreenHeading('Meine Bibliothek'),
                KritzelButton(label: 'Geschichte erstellen', onPressed: () {}),
              ])));
      await tester.pump();
      expect(tester.takeException(), isNull, reason: preset);
      // every written text is laid out at the scale its box was measured with
      final written = tester
          .widgetList<DrawnBox>(find.byType(DrawnBox))
          .where((b) => b.drawable is DrawableText);
      expect(written, isNotEmpty, reason: preset);
      for (final box in written) {
        expect(box.textScale, 2.0, reason: preset);
      }
    }
  });

  testWidgets(
      'a field that names its own outline keeps it in every state; the '
      'look\'s own line is an underline or the book\'s rounded field',
      (tester) async {
    for (final preset in testPresets) {
      final theme = testLook(preset).material.inputDecorationTheme;
      expect(theme.enabledBorder, isNull, reason: preset);
      expect(theme.focusedBorder, isNull, reason: preset);
      expect(theme.border, isA<WidgetStateInputBorder>(), reason: preset);
      final book = testLook(preset).theme.shapes == ThemeShapes.bookPages;
      expect(theme.border!.isOutline, book, reason: preset);
      final focused = (theme.border! as WidgetStateInputBorder)
          .resolve({WidgetState.focused});
      expect(focused.borderSide.width, 2, reason: preset);
    }
  });

  testWidgets('RelationRow: a way to all of them', (tester) async {
    final media = await ready(tester, goldenSizes['phone portrait']!);
    var all = 0;
    await tester.pumpWidget(lookTestApp(media,
        child: RelationRow(
            label: 'Made from',
            onAll: () => all++,
            items: const [SizedBox(width: 80, height: 80)])));
    await tester.pump();
    expect(find.text('Made from'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('relationRowAll')));
    expect(all, 1);
  });

  testWidgets('StepRow: seven states, each with its mark and its name',
      (tester) async {
    final handle = tester.ensureSemantics();
    final media = await ready(tester, goldenSizes['phone portrait']!);
    expect(StepStatus.values, hasLength(7));
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    final names = <String>{};
    final marks = <IconId>{};
    for (final state in StepStatus.values) {
      var opened = 0, again = 0;
      await tester.pumpWidget(lookTestApp(media,
          disableAnimations: true,
          child: StepRow(
              key: ValueKey(state),
              label: 'Cut the figures',
              detail: state == StepStatus.partly ? '3 of 5' : null,
              state: state,
              onOpen: state == StepStatus.done ? () => opened++ : null,
              action: state == StepStatus.failed
                  ? ActionSpec(
                      key: const ValueKey('again'),
                      label: 'Again',
                      rank: ActionRank.secondary,
                      onPressed: () => again++)
                  : null)));
      await tester.pump();
      final name = StepRow.nameOf(l10n, state);
      names.add(name);
      marks.add(StepRow.markOf(state));
      expect(find.textContaining(name), findsOneWidget, reason: state.name);
      expect(find.bySemanticsLabel(RegExp('^Cut the figures, $name')),
          findsOneWidget,
          reason: state.name);
      if (state == StepStatus.done) {
        await tester.tap(find.byKey(const ValueKey('stepRowOpen')));
        expect(opened, 1);
      }
      if (state == StepStatus.failed) {
        await tester.tap(find.byKey(const ValueKey('again')));
        expect(again, 1);
      }
      expect(tester.takeException(), isNull, reason: state.name);
    }
    expect(names, hasLength(7));
    expect(marks, hasLength(7));
    handle.dispose();
  });

  testWidgets('DrawnTabs: a row or a rail; the chosen tab says so',
      (tester) async {
    final handle = tester.ensureSemantics();
    final media = await ready(tester, goldenSizes['phone landscape']!);
    for (final preset in testPresets) {
      for (final axis in Axis.values) {
        int? chosen;
        await tester.pumpWidget(lookTestApp(media,
            preset: preset,
            child: SizedBox(
              key: ValueKey('$preset $axis'),
              height: axis == Axis.vertical ? 380 : null,
              child: DrawnTabs(
                  tabs: demoTabs,
                  index: 1,
                  axis: axis,
                  onChanged: (i) => chosen = i),
            )));
        await tester.pump();
        expect(tester.takeException(), isNull, reason: '$preset $axis');
        final first =
            tester.getCenter(find.bySemanticsLabel(RegExp('^Geschichten')));
        final second =
            tester.getCenter(find.bySemanticsLabel(RegExp('^Bilder')));
        if (axis == Axis.vertical) {
          expect(second.dy, greaterThan(first.dy));
          expect(tester.getSize(find.byType(DrawnTabs)).width,
              lessThanOrEqualTo(DrawnTabs.railWidth * 1.7));
        } else {
          expect(second.dx, greaterThan(first.dx));
        }
        expect(
            tester
                .getSemantics(find.bySemanticsLabel(RegExp('^Bilder')))
                .flagsCollection
                .isSelected,
            ui.Tristate.isTrue,
            reason: '$preset $axis');
        await tester.tap(find.bySemanticsLabel(RegExp('^Figuren')));
        expect(chosen, 2, reason: '$preset $axis');
      }
    }
    handle.dispose();
  });

  testWidgets('a dialog\'s actions are one row or one column, never mixed',
      (tester) async {
    final media = await ready(tester, goldenSizes['phone portrait']!);
    for (final (width, row) in [(390.0, true), (300.0, false)]) {
      setGoldenView(tester, Size(width, 844), pixelRatio: 1);
      await tester.pumpWidget(lookTestApp(media,
          preset: 'grown',
          child: KeyedSubtree(
              key: ValueKey(width),
              child: PaperDialog(title: 'Leave?', actions: [
                ActionSpec(
                    key: const ValueKey('a'),
                    label: row ? 'Leave' : 'Leave the story now',
                    rank: ActionRank.secondary,
                    onPressed: () {}),
                ActionSpec(
                    key: const ValueKey('b'),
                    label: row ? 'Stay' : 'Stay with the story',
                    rank: ActionRank.secondary,
                    onPressed: () {}),
              ]))));
      await tester.pump();
      expect(tester.takeException(), isNull);
      final a = tester.getRect(find.byKey(const ValueKey('a')));
      final b = tester.getRect(find.byKey(const ValueKey('b')));
      if (row) {
        expect(b.left, greaterThanOrEqualTo(a.right));
        expect((a.center.dy - b.center.dy).abs(), lessThan(8));
      } else {
        expect(b.top, greaterThanOrEqualTo(a.bottom));
      }
    }
  });
}
