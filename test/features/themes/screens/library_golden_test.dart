// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/item_links.dart';
import 'package:kritzel_theater/app/library_home_screen.dart';
import 'package:kritzel_theater/app/made_together_wiring.dart';
import 'package:kritzel_theater/app/usage_wiring.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show SystemMark;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/themes/components/presentation/shapes/tab_box.dart'
    show TabBox;
import 'package:kritzel_theater/features/themes/themes.dart' show DrawnTabs;
import 'package:material_ui/material_ui.dart';

import '../../../support/finding.dart';
import '../../drawings/library_tabs/library_tab_harness.dart';
import 'screen_golden.dart';

/// The goldens of the library (plan design-home-library, "Checks for a converted screen"):
/// its five tabs and the things' pages in the kids' preset at a phone's and a tablet's size,
/// the Figures tab in every other preset, and per preset the filter sheet (a bottom sheet on a
/// phone, a side panel on a phone held sideways), a tab with two filter marks and the empty
/// result.
///
/// Everything shown is made up: the pictures are two of the made-up drawings in
/// `test/fixtures/drawings/photos/`, the figures the painted animal of
/// `tool/themes_gallery/made_up.dart`.
void main() {
  final h = LibraryTabHarness.install();
  final beach =
      File('test/fixtures/drawings/photos/beach-day.jpg').readAsBytesSync();
  final pony = File('test/fixtures/drawings/photos/pony-under-a-rainbow.jpg')
      .readAsBytesSync();

  /// Two pictures with five figures, a stage set, two stories and two sounds.
  Future<void> fill(WidgetTester tester) async {
    final sprite = await madeUpSprite(tester);
    final wide = await madeUpSprite(tester, width: 160, height: 120);
    // A picture's small picture is the picture itself: no decoder runs in a widget test.
    h.inspect = (jpeg) async => (width: 1250, height: 930, thumbnail: jpeg);
    FigureDraft draft(DefaultRole role, String name, Uint8List png, int x) =>
        FigureDraft(
          spritePng: png,
          maskPng: libraryTestPng,
          box: PixelBox(x: x, y: 300, width: 240, height: 320),
          defaultRole: role,
          name: name,
        );
    await tester.runAsync(() async {
      h.room = await h.library.addDrawing(beach);
      h.sheet = await h.library.addDrawing(pony);
      final saved = [
        ...await h.library.saveFigures(h.room.id, [
          draft(DefaultRole.actor, 'Mia', sprite, 120),
          draft(DefaultRole.fixed, 'Tree', sprite, 520),
          draft(DefaultRole.fixed, 'House', wide, 880),
        ]),
        ...await h.library.saveFigures(h.sheet.id, [
          draft(DefaultRole.actor, 'Bo', sprite, 200),
          draft(DefaultRole.movable, 'Ball', wide, 700),
        ]),
      ];
      h.figures = {for (final f in saved) f.name!: f};
      await h.library.setFigureTags(h.figures['Mia']!.id, ['forest', 'friend']);
      await h.stageSets.save(StageSet(
        id: const StageSetId('garden'),
        title: 'Garden',
        screens: [
          StageScreen(
              id: const ScreenId('one'),
              base: const PaperScreenBase(),
              figures: [
                PlacedFigure(
                    figure: FigureRef(h.figures['Tree']!.id.value),
                    x: 0.25,
                    y: 0.8,
                    role: StageRole.fixed,
                    makesSounds: false),
                PlacedFigure(
                    figure: FigureRef(h.figures['Mia']!.id.value),
                    x: 0.6,
                    y: 0.85,
                    role: StageRole.actor,
                    makesSounds: true),
              ]),
        ],
        createdAt: DateTime.utc(2026, 12, 1),
        updatedAt: DateTime.utc(2026, 12, 1),
      ));
      Story story(String id, String title,
              {List<DrawingRef> sources = const [],
              Set<SystemMark> marks = const {}}) =>
          Story(
            id: StoryId(id),
            title: title,
            language: 'en',
            createdAt: DateTime.utc(2026, 12, 1),
            updatedAt: DateTime.utc(2026, 12, 1),
            sources: sources,
            marks: marks,
            content: ScriptedStory(StoryScript(cast: [
              CastMember(
                  id: const RoleId('mia'),
                  name: 'Mia',
                  figure: FigureRef(h.figures['Mia']!.id.value)),
            ], scenes: [
              Scene(
                  id: 'one',
                  backdrop: const ScreenBackdrop(ScreenRef('garden/one')),
                  timeline: const [SayStep(Narrator(), 'Once.')]),
            ])),
          );
      await h.stories.save(
          story('trip', 'Dragon trip', sources: [DrawingRef(h.room.id.value)]));
      await h.stories.save(
          story('party', 'The owl gives a party', marks: {SystemMark.draft}));
    });
    h.recordings
      ..seed('roar', name: 'Roar', tags: ['dragon'])
      ..seed('hello',
          name: 'Hello there', duration: const Duration(seconds: 2));
  }

  /// The library at [size] in [preset], on [tab].
  Future<void> open(WidgetTester tester, Size size,
      {String preset = 'kids',
      String tab = 'stories',
      Locale locale = const Locale('en')}) async {
    await fill(tester);
    await pumpScreen(tester,
        size: size,
        preset: preset,
        locale: locale,
        home: LibraryHomeScreen(
            onTryOnStage: (_, __) {}, onTryStageSet: (_, __) {}),
        overrides: [
          ...usageOverrides(),
          ...itemLinksOverrides(),
          ...madeTogetherOverrides(),
          ...h.plainOverrides,
        ]);
    await settle(tester, h);
    if (tab != 'stories') {
      await h.tapKey(tester, 'libraryTab-$tab');
      await settle(tester, h);
    }
  }

  Future<void> tap(WidgetTester tester, String key) async {
    await h.tapKey(tester, key);
    await settle(tester, h);
  }

  const sizes = [('phone', screenPhone), ('tablet', screenTablet)];
  const presets = ['kids', 'little', 'teens', 'grown'];

  for (final (name, size) in sizes) {
    for (final tab in const [
      'stories',
      'images',
      'figures',
      'stageSets',
      'sounds'
    ]) {
      testWidgets('the library, $tab, kids, $name', (tester) async {
        await open(tester, size, tab: tab);
        await expectScreenGolden(tester, 'screen_library_${tab}_kids_$name');
      });
    }

    testWidgets('the figure\'s page, kids, $name', (tester) async {
      await open(tester, size, tab: 'figures');
      await tap(tester, 'figure-${h.figures['Mia']!.id.value}');
      expect(find.byKey(const ValueKey('figureSheet')), findsOneWidget);
      await expectScreenGolden(tester, 'screen_figure_page_kids_$name');
    });

    testWidgets('the picture\'s page, kids, $name', (tester) async {
      await open(tester, size, tab: 'images');
      await tap(tester, 'openDrawing-${h.room.id.value}');
      expect(find.byKey(const ValueKey('pictureSheet')), findsOneWidget);
      await expectScreenGolden(tester, 'screen_picture_page_kids_$name');
    });

    testWidgets('"Find parts", kids, $name', (tester) async {
      // The figures' masks as ovals (the harness's own are 4 × 8 blocks, whose outline is
      // a block too).
      final oval = Uint8List(64 * 96);
      for (var y = 0; y < 96; y++) {
        for (var x = 0; x < 64; x++) {
          final dx = (x + 0.5 - 32) / 32, dy = (y + 0.5 - 48) / 48;
          if (dx * dx + dy * dy <= 1) oval[y * 64 + x] = 255;
        }
      }
      h.cutter.maskOf = (_) => Mask(64, 96, oval);
      addTearDown(() => h.cutter.maskOf = null);
      await open(tester, size, tab: 'images');
      await tap(tester, 'openDrawing-${h.room.id.value}');
      await tap(tester, 'drawingFindParts');
      expect(find.byKey(const ValueKey('findPartsList')), findsOneWidget);
      await expectScreenGolden(tester, 'screen_find_parts_kids_$name');
    });

    testWidgets('"Made together", kids, $name', (tester) async {
      await open(tester, size, tab: 'images');
      await tap(tester, 'openDrawing-${h.room.id.value}');
      await tap(tester, 'madeTogetherLink');
      expect(find.byKey(const ValueKey('madeTogetherPage')), findsOneWidget);
      await expectScreenGolden(tester, 'screen_made_together_kids_$name');
    });

    testWidgets('the stage set\'s page, kids, $name', (tester) async {
      await open(tester, size, tab: 'stageSets');
      await tap(tester, 'stageSet-garden');
      expect(find.byKey(const ValueKey('stageSetSheetClose')), findsOneWidget);
      await expectScreenGolden(tester, 'screen_stage_set_page_kids_$name');
    });

    testWidgets('the story\'s page, kids, $name', (tester) async {
      await open(tester, size);
      // On the story's name: the card's middle may be the round "Play" button's.
      await tester.tap(find.descendant(
          of: find.byKey(const ValueKey('playStory-trip')),
          matching: find.text('Dragon trip')));
      await settle(tester, h);
      expect(find.byKey(const ValueKey('storyPage')), findsOneWidget);
      await expectScreenGolden(tester, 'screen_story_page_kids_$name');
    });

    testWidgets('the sound\'s page, kids, $name', (tester) async {
      await open(tester, size, tab: 'sounds');
      await tap(tester, 'sound-roar');
      expect(find.byKey(const ValueKey('soundPage')), findsOneWidget);
      await expectScreenGolden(tester, 'screen_sound_page_kids_$name');
    });
  }

  // With the looks' real fonts (the other library tests measure the test font, whose letters
  // are squares): German has the longest tab names.
  for (final preset in presets) {
    testWidgets(
        'German on a phone, $preset: no tab\'s name is written smaller than four '
        'fifths of its size', (tester) async {
      await open(tester, screenPhone,
          preset: preset, locale: const Locale('de'));
      final scrolls =
          find.byKey(const ValueKey('drawnTabsScroll')).evaluate().isNotEmpty;
      for (final tab in const [
        'stories',
        'images',
        'figures',
        'stageSets',
        'sounds'
      ]) {
        final name = tester.widget<Text>(find.descendant(
            of: find.byKey(ValueKey('libraryTab-$tab')),
            matching: find.byType(Text)));
        final full = TabBox.labelStyleOf(tester.element(find.byType(DrawnTabs)))
            .fontSize!;
        expect(name.style!.fontSize! / full,
            greaterThanOrEqualTo(DrawnTabs.smallestLabel * 0.97),
            reason: tab);
        if (!scrolls) {
          expect(find.byKey(ValueKey('libraryTab-$tab')).hitTestable(),
              findsOneWidget);
        }
      }
      // The kids' look (the default) shows all five without scrolling.
      if (preset == 'kids') expect(scrolls, isFalse);
      expect(tester.takeException(), isNull);
    });
  }

  for (final preset in presets) {
    if (preset != 'kids') {
      testWidgets('the library, figures, $preset, phone', (tester) async {
        await open(tester, screenPhone, preset: preset, tab: 'figures');
        await expectScreenGolden(
            tester, 'screen_library_figures_${preset}_phone');
      });
    }

    testWidgets('the filter sheet as a bottom sheet, $preset', (tester) async {
      await open(tester, screenPhone, preset: preset, tab: 'figures');
      await tap(tester, 'filterBarFilter');
      expect(find.byKey(const ValueKey('filterSheetDone')), findsOneWidget);
      await expectScreenGolden(
          tester, 'screen_library_filter_sheet_${preset}_phone');
    });

    testWidgets('the filter sheet as a side panel, $preset', (tester) async {
      await open(tester, screenPhoneLandscape, preset: preset, tab: 'figures');
      await tap(tester, 'filterBarFilter');
      expect(find.byKey(const ValueKey('paperSidePanel')), findsOneWidget);
      await expectScreenGolden(
          tester, 'screen_library_filter_panel_${preset}_phone_landscape');
    });

    testWidgets('a tab with two filter marks, $preset', (tester) async {
      await open(tester, screenPhone, preset: preset, tab: 'figures');
      await inFilterSheet(tester, ['filter-role-fixed', 'filter-used-no'],
          settle: (tester) => settle(tester, h));
      expect(find.text('House'), findsOneWidget);
      expect(find.text('Mia'), findsNothing);
      await expectScreenGolden(
          tester, 'screen_library_filter_marks_${preset}_phone');
    });

    testWidgets('the empty result, $preset', (tester) async {
      await open(tester, screenPhone, preset: preset, tab: 'figures');
      await searchFor(tester, 'giraffe', settle: (tester) => settle(tester, h));
      expect(find.byKey(const ValueKey('nothingFound')), findsOneWidget);
      await expectScreenGolden(
          tester, 'screen_library_nothing_found_${preset}_phone');
    });
  }
}

/// Lets the library's real reads finish and its pictures decode (both real work, outside the
/// fake clock), then the screen come to rest.
Future<void> settle(WidgetTester tester, LibraryTabHarness h) async {
  await h.settle(tester);
  for (var i = 0; i < 12; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 50));
  }
  await h.settle(tester);
}
