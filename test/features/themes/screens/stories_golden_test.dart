// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart'
    show aiAccountConnectedProvider;
import 'package:kritzel_theater/features/audio/audio.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/stories/one_tap/one_tap.dart';
import 'package:kritzel_theater/features/stories/playwright/playwright.dart'
    show playwrightProvider;
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_flats.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_set_editor_screen.dart';
import 'package:kritzel_theater/features/stories/stage_sets/stage_sets.dart'
    show stageSetFlatsProvider;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart';
import 'package:kritzel_theater/features/themes/themes.dart'
    show KritzelButton, themedRoute;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/made_together.dart';
import '../../audio/dictation/dictation_fakes.dart';
import '../../drawings/ai_scan/fake_analyzer.dart' show aiTestConsent;
import '../../drawings/library_tabs/library_tab_harness.dart';
import '../../stories/playwright/craft_deck_fixture.dart';
import '../../stories/playwright/fake_playwright.dart';
import '../../stories/writing/fake_find_figures.dart';
import '../../stories/writing/fake_script_author.dart';
import '../../stories/writing/look_vocabulary_fixture.dart';
import 'screen_golden.dart';

/// The goldens of the stories' screens (plan design-stories-editor, plan 10's "Checks for a
/// converted screen"): "Create a story", one tap, "Make a story" with its wait and its
/// review, the stage set editor with the way sheet and the add-scene dialog, and "stage set
/// from an image", in the kids' preset at a phone's and a tablet's size; "Make a story" (the
/// group's main screen) in every other preset.
///
/// Everything shown is made up: the picture is one of the made-up drawings in
/// `test/fixtures/drawings/photos/`, the figures the painted animal of
/// `tool/themes_gallery/made_up.dart`, the story the fake writer's.
void main() {
  final h = LibraryTabHarness.install();
  final beach =
      File('test/fixtures/drawings/photos/beach-day.jpg').readAsBytesSync();
  late FakeScriptAuthor author;

  setUp(() {
    SharedPreferences.setMockInitialValues(aiTestConsent);
    h.remover.painted = beach;
    author = FakeScriptAuthor();
  });

  /// The made-up picture in the library with four made-up figures, and a stage set of two
  /// scenes on paper with Mia and the tree.
  Future<void> fill(WidgetTester tester) async {
    final sprite = await madeUpSprite(tester);
    h.inspect = (jpeg) async => (width: 1250, height: 930, thumbnail: jpeg);
    FigureDraft draft(DefaultRole role, String name, int x) => FigureDraft(
          spritePng: sprite,
          maskPng: libraryTestPng,
          box: PixelBox(x: x, y: 380, width: 240, height: 320),
          defaultRole: role,
          name: name,
        );
    await tester.runAsync(() async {
      h.room = await h.library.addDrawing(beach);
      final saved = await h.library.saveFigures(h.room.id, [
        draft(DefaultRole.actor, 'Mia', 140),
        draft(DefaultRole.actor, 'Fox', 400),
        draft(DefaultRole.fixed, 'Tree', 660),
        draft(DefaultRole.movable, 'Ball', 920),
      ]);
      h.figures = {for (final f in saved) f.name!: f};
      PlacedFigure placed(String name, double x, StageRole role) =>
          PlacedFigure(
              figure: FigureRef(h.figures[name]!.id.value),
              x: x,
              y: 0.8,
              role: role,
              makesSounds: role == StageRole.actor);
      await h.stageSets.save(StageSet(
        id: const StageSetId('garden'),
        title: 'Garden',
        screens: [
          StageScreen(base: const PaperScreenBase(), figures: [
            placed('Mia', 0.35, StageRole.actor),
            placed('Tree', 0.75, StageRole.fixed),
          ]),
          StageScreen(
              base: const PaperScreenBase(),
              way: ScreenWay(toward: ScreenDirection.right),
              figures: [placed('Fox', 0.5, StageRole.actor)]),
        ],
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      ));
    });
  }

  List<Override> overrides() => [
        ...h.plainOverrides,
        findFiguresProvider.overrideWithValue(FakeFindFigures(h)),
        scriptAuthorProvider.overrideWithValue(author),
        playwrightProvider.overrideWithValue(FakePlaywright()),
        ...lookVocabularyOverrides(shippedVocabulary),
        ...craftDeckOverrides(),
        dictationProvider
            .overrideWithValue(FakeDictation(DictationAvailability.onDevice)),
        photoSourceProvider.overrideWithValue(_NoPhotos()),
        stageSetFlatsProvider
            .overrideWithValue(StageSetFlats(h.stageSets, _Painter(beach))),
        aiAccountConnectedProvider.overrideWith((ref) async => true),
        ...storyOpensInReview(),
        // The shell's pickers: with them the chooser offers all four ways.
        ...pickForOneTapOverrides(PickForOneTap(
            pictures: (context) async => null,
            stageSet: (context) async => null)),
      ];

  /// A start screen with one button that opens what [open] opens: the screens are shown as
  /// in the app, on top of another one (with their back mark).
  Future<void> pumpOpened(WidgetTester tester, Size size,
      Future<void> Function(BuildContext context) open,
      {String preset = 'kids',
      Locale locale = const Locale('en'),
      double textScale = 1}) async {
    await pumpScreen(tester,
        size: size,
        preset: preset,
        locale: locale,
        textScale: textScale,
        overrides: overrides(),
        home: Scaffold(
          body: Builder(
              builder: (context) => Center(
                    child: KritzelButton(
                        key: const ValueKey('open'),
                        label: 'Open',
                        onPressed: () => open(context)),
                  )),
        ));
    await _settle(tester, h);
    await tester.tap(find.byKey(const ValueKey('open')));
    await _settle(tester, h);
  }

  Future<void> tap(WidgetTester tester, String key) async {
    final finder = find.byKey(ValueKey(key)).first;
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await _settle(tester, h);
  }

  Future<void> scrollTo(WidgetTester tester, String key) async {
    await tester.scrollUntilVisible(find.byKey(ValueKey(key)), 120,
        scrollable: find.byType(Scrollable).first);
    await _settle(tester, h);
  }

  Future<void> openMaker(WidgetTester tester, Size size,
          {String preset = 'kids',
          Locale locale = const Locale('en'),
          double textScale = 1,
          List<OwnLine>? ownLines}) =>
      pumpOpened(
          tester,
          size,
          preset: preset,
          locale: locale,
          textScale: textScale,
          (context) => Navigator.of(context).push(themedRoute<void>((_) =>
              StoryMakerScreen(
                  inputs: MakerInputs(
                      stageSets: const [StageSetId('garden')],
                      figures: [FigureRef(h.figures['Ball']!.id.value)],
                      ownLinesMode: ownLines != null,
                      ownLines: ownLines ?? const [],
                      language: locale.languageCode)))));

  /// The family's own lines with every kind of speaker (ADR-0044): Mia, the narrator, one of
  /// Mia and the fox, anyone.
  List<OwnLine> ownLines() {
    FigureSpeaks speaks(String name) =>
        FigureSpeaks(name, ref: FigureRef(h.figures[name]!.id.value));
    return [
      OwnLine(speaks('Mia'), 'Where is my ball?'),
      const OwnLine(NarratorSpeaks(), 'And then it began to rain.'),
      OwnLine(OneOfSpeaks([speaks('Mia'), speaks('Fox')]), 'I found it!'),
      const OwnLine(AnyoneSpeaks(), 'Hooray!'),
    ];
  }

  Future<void> openEditor(WidgetTester tester, Size size,
      {Locale locale = const Locale('en'), double textScale = 1}) async {
    final set = (await tester.runAsync(h.stageSets.stageSets))!.single;
    await pumpOpened(
        tester,
        size,
        locale: locale,
        textScale: textScale,
        (context) => Navigator.of(context).push(
            themedRoute<void>((_) => StageSetEditorScreen(stageSet: set))));
    expect(find.byKey(const ValueKey('stageSetCanvas')), findsOneWidget);
  }

  const sizes = [('phone', screenPhone), ('tablet', screenTablet)];

  for (final (name, size) in sizes) {
    testWidgets('"Create a story" and one tap\'s start, kids, $name',
        (tester) async {
      await fill(tester);
      await pumpOpened(tester, size, openCreateStory);
      expect(find.byKey(const ValueKey('createFromPicture')), findsOneWidget);
      await expectScreenGolden(tester, 'screen_create_story_kids_$name');
      await tap(tester, 'createFromPicture');
      expect(find.byKey(const ValueKey('oneTapTakePhoto')), findsOneWidget);
      await expectScreenGolden(tester, 'screen_one_tap_start_kids_$name');
    });

    testWidgets(
        'one tap from a saved picture: who plays, one left out, kids, '
        '$name', (tester) async {
      await fill(tester);
      await pumpOpened(tester, size,
          (context) => openOneTap(context, FromPictures([h.room.id])));
      expect(find.byType(OneTapScreen), findsOneWidget);
      await scrollTo(tester, 'oneTapPlayers');
      await tap(tester, 'oneTapPlayer-${h.figures['Fox']!.id.value}');
      await expectScreenGolden(tester, 'screen_one_tap_players_kids_$name');
    });

    testWidgets('"Make a story", its wait and the review, kids, $name',
        (tester) async {
      await fill(tester);
      await openMaker(tester, size);
      expect(find.byKey(const ValueKey('makerWrite')), findsOneWidget);
      await expectScreenGolden(tester, 'screen_story_maker_kids_$name');
      await scrollTo(tester, 'makerWrite');
      await expectScreenGolden(tester, 'screen_story_maker_end_kids_$name');

      author.hold();
      final write = find.byKey(const ValueKey('makerWrite'));
      await tester.tap(write);
      for (var i = 0; i < 8; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byKey(const ValueKey('writingBusy')), findsOneWidget);
      await expectScreenGolden(tester, 'screen_story_writing_kids_$name');

      author.release();
      await _settle(tester, h);
      expect(find.byKey(const ValueKey('storyReview')), findsOneWidget);
      await expectScreenGolden(tester, 'screen_story_review_kids_$name');
    });

    testWidgets('"My own lines" and the speaker picker, kids, $name',
        (tester) async {
      await fill(tester);
      await openMaker(tester, size, ownLines: ownLines());
      // The rows from the first one down.
      await scrollTo(tester, 'ownLineSpeaker-0');
      // The rows from the first one down, below the screen's heading.
      await tester.runAsync(() => Scrollable.ensureVisible(
          tester.element(find.byKey(const ValueKey('ownLineSpeaker-0'))),
          alignment: 0.2));
      await _settle(tester, h);
      expect(find.byKey(const ValueKey('ownLineSpeaker-0')), findsOneWidget);
      await expectScreenGolden(tester, 'screen_own_lines_kids_$name');

      await tap(tester, 'ownLineSpeaker-2');
      expect(find.byKey(const ValueKey('speakerPickerList')), findsOneWidget);
      await expectScreenGolden(tester, 'screen_speaker_picker_kids_$name');
      await tap(tester, 'speakerOneOf');
      expect(find.byKey(const ValueKey('speakerOneOfDone')), findsOneWidget);
      await expectScreenGolden(tester, 'screen_speaker_one_of_kids_$name');
    });

    testWidgets(
        'the stage set editor, the way sheet and "Add scene", kids, '
        '$name', (tester) async {
      await fill(tester);
      await openEditor(tester, size);
      await expectScreenGolden(tester, 'screen_stage_set_editor_kids_$name');

      // Further down: the selected figure's panel, the figures to add and the background.
      await tap(tester, 'stageSetFigure-0');
      await tester.ensureVisible(find.byKey(const ValueKey('stageSetPlates')));
      await _settle(tester, h);
      await expectScreenGolden(
          tester, 'screen_stage_set_editor_panel_kids_$name');

      await tap(tester, 'stageSetWay-1');
      expect(find.byKey(const ValueKey('waySheet')), findsOneWidget);
      await tap(tester, 'wayTile');
      await tap(tester, 'wayTileFigure-${h.figures['Tree']!.id.value}');
      await tap(tester, 'wayScreensMore');
      expect(find.byKey(const ValueKey('wayPreview')), findsOneWidget);
      await expectScreenGolden(tester, 'screen_way_sheet_kids_$name');
      await tap(tester, 'wayDone');

      await tap(tester, 'stageSetAddScreen');
      expect(find.byKey(const ValueKey('addSceneDialog')), findsOneWidget);
      await expectScreenGolden(tester, 'screen_add_scene_kids_$name');
    });

    testWidgets('"stage set from an image", kids, $name', (tester) async {
      await fill(tester);
      await pumpOpened(
          tester,
          size,
          (context) => Navigator.of(context).push(themedRoute<void>(
              (_) => StageSetFromImageScreen(drawing: h.room.id))));
      expect(find.byKey(const ValueKey('fromImageNext')), findsOneWidget);
      await tap(tester, 'chooserFigure-${h.figures['Mia']!.id.value}');
      await expectScreenGolden(
          tester, 'screen_stage_set_from_image_kids_$name');
    });
  }

  testWidgets('the stage set editor held sideways, kids, phone',
      (tester) async {
    await fill(tester);
    await openEditor(tester, screenPhoneLandscape);
    await expectScreenGolden(tester, 'screen_stage_set_editor_kids_phone_wide');
  });

  testWidgets('"Create a story" held sideways, kids, phone', (tester) async {
    await fill(tester);
    await pumpOpened(tester, screenPhoneLandscape, openCreateStory);
    await expectScreenGolden(tester, 'screen_create_story_kids_phone_wide');
  });

  // Plan 10's "Checks for a converted screen", with the looks' real fonts: a phone and a
  // tablet, both ways round, English at text scale 1.0 and German at 2.0; nothing overflows
  // and what can be tapped is at least 48 points. A list builds what is far below only when
  // it is scrolled to, so each target is brought into view first.
  Future<void> expectTargets(WidgetTester tester, List<String> keys) async {
    for (final key in keys) {
      final finder = find.byKey(ValueKey(key));
      if (finder.evaluate().isEmpty) {
        await tester.scrollUntilVisible(finder, 120,
            scrollable: find.byType(Scrollable).first);
      }
      expect(finder, findsOneWidget, reason: key);
      await tester.ensureVisible(finder);
      await tester.pump();
      final size = tester.getSize(finder);
      expect(size.width >= 48 && size.height >= 48, isTrue,
          reason: '$key is $size');
    }
    await _settle(tester, h);
  }

  for (final (label, size) in const [
    ('phone portrait', Size(390, 844)),
    ('phone landscape', Size(844, 390)),
    ('tablet portrait', Size(1024, 1366)),
    ('tablet landscape', Size(1366, 1024)),
  ]) {
    for (final (code, scale) in const [('en', 1.0), ('de', 2.0)]) {
      final name = '$label, $code, text scale $scale';
      final locale = Locale(code);

      testWidgets('"Create a story" and one tap fit ($name)', (tester) async {
        await fill(tester);
        await pumpOpened(tester, size, openCreateStory,
            locale: locale, textScale: scale);
        await expectTargets(tester, [
          'screenHeadingBack',
          'createFromPicture',
          'createFromIdea',
          'createFromLibrary',
          'createFromStageSet',
        ]);
        expect(tester.takeException(), isNull, reason: 'the chooser');
        await tap(tester, 'createFromPicture');
        await expectTargets(tester, [
          'oneTapPrompt',
          'dictationButton',
          'oneTapTakePhoto',
          'oneTapPickPhotos'
        ]);
        expect(tester.takeException(), isNull, reason: 'one tap');
      });

      testWidgets('one tap from a saved picture fits ($name)', (tester) async {
        await fill(tester);
        await pumpOpened(tester, size,
            (context) => openOneTap(context, FromPictures([h.room.id])),
            locale: locale, textScale: scale);
        await expectTargets(tester, [
          'oneTapPlayer-${h.figures['Fox']!.id.value}',
          'oneTapEveryonePlays',
          'oneTapGo',
        ]);
        expect(tester.takeException(), isNull);
      });

      testWidgets('"Make a story" fits ($name)', (tester) async {
        await fill(tester);
        await openMaker(tester, size, locale: locale, textScale: scale);
        await expectTargets(tester, [
          'makerAddStageSet',
          'makerAddFigures',
          'makerPrompt',
          'dictationButton',
          'makerSurprise',
          'makerWrite',
        ]);
        expect(tester.takeException(), isNull, reason: 'the maker');
        await tap(tester, 'makerAddFigures');
        await expectTargets(tester, ['makerChooseDone', 'makerChooserClose']);
        expect(tester.takeException(), isNull, reason: 'the chooser');
      });

      testWidgets('"My own lines" and the speaker picker fit ($name)',
          (tester) async {
        await fill(tester);
        await openMaker(tester, size,
            locale: locale, textScale: scale, ownLines: ownLines());
        await expectTargets(tester, [
          for (var i = 0; i < 4; i++) ...[
            'ownLineSpeaker-$i',
            'ownLineUp-$i',
            'ownLineDown-$i',
            'ownLineDelete-$i',
            'ownLineText-$i',
          ],
          'ownLineAdd',
          'makerWrite',
        ]);
        expect(tester.takeException(), isNull, reason: 'the rows');
        await tap(tester, 'ownLineAdd');
        expect(find.byKey(const ValueKey('speakerPickerList')), findsOneWidget);
        await expectTargets(tester, ['speakerPickerClose']);
        expect(tester.takeException(), isNull, reason: 'the picker');
        final list = find.descendant(
            of: find.byKey(const ValueKey('speakerPickerList')),
            matching: find.byType(Scrollable));
        await tester.scrollUntilVisible(
            find.byKey(const ValueKey('speakerOneOf')), 80,
            scrollable: list);
        await tap(tester, 'speakerOneOf');
        for (final key in const ['speakerOneOfBack', 'speakerOneOfDone']) {
          final target = tester.getSize(find.byKey(ValueKey(key)));
          expect(target.width >= 48 && target.height >= 48, isTrue,
              reason: '$key is $target');
        }
        expect(tester.takeException(), isNull, reason: 'one of these');
      });

      testWidgets(
          'the stage set editor, the way sheet and "Add scene" fit '
          '($name)', (tester) async {
        await fill(tester);
        await openEditor(tester, size, locale: locale, textScale: scale);
        await expectTargets(tester, [
          'screenHeadingBack',
          'stageSetSave',
          'stageSetPlayThrough',
          'stageSetWay-1',
          'stageSetAddScreen',
        ]);
        expect(tester.takeException(), isNull, reason: 'the editor');
        await tap(tester, 'stageSetWay-1');
        await tap(tester, 'wayTile');
        await tap(tester, 'wayTileFigure-${h.figures['Tree']!.id.value}');
        for (final key in ['wayScreensLess', 'wayScreensMore', 'wayDone']) {
          final finder = find.byKey(ValueKey(key));
          await tester.ensureVisible(finder);
          await tester.pump();
          final target = tester.getSize(finder);
          expect(target.width >= 48 && target.height >= 48, isTrue,
              reason: '$key is $target');
        }
        expect(tester.takeException(), isNull, reason: 'the way sheet');
        await tap(tester, 'wayDone');
        await tap(tester, 'stageSetAddScreen');
        expect(find.byKey(const ValueKey('addSceneDialog')), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'the add-scene dialog');
      });

      testWidgets('"stage set from an image" fits ($name)', (tester) async {
        await fill(tester);
        await pumpOpened(
            tester,
            size,
            locale: locale,
            textScale: scale,
            (context) => Navigator.of(context).push(themedRoute<void>(
                (_) => StageSetFromImageScreen(drawing: h.room.id))));
        await expectTargets(tester, ['screenHeadingBack', 'fromImageNext']);
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final preset in const ['little', 'teens', 'grown']) {
    testWidgets('"Make a story", $preset, phone', (tester) async {
      await fill(tester);
      await openMaker(tester, screenPhone, preset: preset);
      await expectScreenGolden(tester, 'screen_story_maker_${preset}_phone');
    });
  }
}

/// Lets the real reads finish and the pictures decode (both real work, outside the fake
/// clock), then the screen come to rest.
Future<void> _settle(WidgetTester tester, LibraryTabHarness h) async {
  await h.settle(tester);
  for (var i = 0; i < 12; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 50));
  }
  await h.settle(tester);
}

class _NoPhotos implements PhotoSource {
  @override
  Future<PickedPhoto?> takePhoto() async => null;

  @override
  Future<List<PickedPhoto>> pickPhotos(
          {int limit = maxPhotosPerSession}) async =>
      const [];
}

/// A stage set's flat picture: the made-up drawing.
class _Painter implements FlatPainter {
  _Painter(this.picture);

  final Uint8List picture;

  @override
  Future<String> stamp(FlatRecipe recipe) async => 'v1';

  @override
  Future<PictureArea?> pictureArea(FlatRecipe recipe) async => null;

  @override
  Future<Uint8List> paint(FlatRecipe recipe) async => picture;
}
