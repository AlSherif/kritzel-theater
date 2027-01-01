// SPDX-License-Identifier: AGPL-3.0-or-later

// The page "Made together" (plan made-together, T2) at phone and tablet sizes, portrait and
// landscape, in English and German, at text scale 1.0 and 2.0: the chain of a picture and of
// a story as rows, what a done row made and where it leads, each open row's flow and the
// row done when the flow comes back, the page following the library, and what the app
// doesn't offer (a trip from the story maker). A fake chain and a fake writer: nothing
// leaves the device. Synthetic pictures only.

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/core/l10n/app_localizations_de.dart';
import 'package:kritzel_theater/core/l10n/app_localizations_en.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart'
    show aiAccountConnectedProvider;
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/library_tabs/presentation/find_parts_screen.dart';
import 'package:kritzel_theater/features/drawings/review/review.dart'
    show FigureReviewScreen;
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/one_tap/one_tap.dart';
import 'package:kritzel_theater/features/stories/one_tap/presentation/one_tap_providers.dart'
    show oneTapRunsProvider;
import 'package:kritzel_theater/features/stories/playwright/playwright.dart'
    show playwrightProvider;
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_flats.dart';
import 'package:kritzel_theater/features/stories/stage_sets/stage_sets.dart'
    show
        ItemLinks,
        StageSetLibrary,
        stageSetFlatsProvider,
        storiesItemLinksProvider;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../drawings/ai_scan/fake_analyzer.dart' show aiTestConsent;
import '../../drawings/library_tabs/library_tab_harness.dart';
import '../playwright/craft_deck_fixture.dart';
import '../playwright/fake_playwright.dart';
import '../writing/fake_find_figures.dart';
import '../writing/fake_script_author.dart';
import '../writing/look_vocabulary_fixture.dart';
import '../../../support/finding.dart';

class _Painter implements FlatPainter {
  @override
  Future<String> stamp(FlatRecipe recipe) async => 'v1';

  @override
  Future<PictureArea?> pictureArea(FlatRecipe recipe) async => null;

  @override
  Future<Uint8List> paint(FlatRecipe recipe) async =>
      Uint8List.fromList([0xFF, 0xD8, 0xFF, 1]);
}

/// An editor that only notes which story it was opened for.
final class _Editing implements StoryEditing {
  final edited = <StoryId>[];

  @override
  Future<void> edit(BuildContext context, StoryId story,
          {LinePath? at}) async =>
      edited.add(story);
}

void main() {
  final h = LibraryTabHarness.install();
  late FakeFindFigures chain;
  late FakeScriptAuthor author;
  late _Editing editing;
  late ResourceRef subject;
  final opened = <ResourceRef>[];
  final filtered = <(ResourceKind, DrawingId)>[];

  setUp(() {
    SharedPreferences.setMockInitialValues(aiTestConsent);
    h.remover.painted = libraryRealJpeg;
    chain = FakeFindFigures(h)..parts = true;
    author = FakeScriptAuthor(title: 'Mimi im Garten')..repairBrings = 99;
    editing = _Editing();
    opened.clear();
    filtered.clear();
  });

  /// A page a link opens: the tests see which thing it shows.
  Future<void> open(BuildContext context, ResourceRef item) {
    opened.add(item);
    return Navigator.of(context).push(MaterialPageRoute<void>(
        settings: ItemLinks.routeOf(item),
        builder: (_) => Scaffold(
            appBar: AppBar(),
            body: Text('page of ${item.id}',
                key: ValueKey('page-${item.kind.name}')))));
  }

  /// The app's doors to "Story in one tap", as the shell wires them from the home.
  final oneTapDoors = <Override>[
    storyInOneTapProvider.overrideWithValue((context, pictures) {}),
    stageSetOneTapProvider.overrideWithValue((context, stageSet) {}),
    thingsOfPictureProvider.overrideWithValue(
        (context, kind, picture) async => filtered.add((kind, picture))),
  ];

  Future<void> pumpHome(WidgetTester tester, Size size,
      {String locale = 'en',
      double textScale = 1,
      List<Override>? doors}) async {
    await h.pump(
        tester,
        size,
        Builder(
            builder: (context) => TextButton(
                key: const ValueKey('openTogether'),
                onPressed: () => openMadeTogether(context, subject),
                child: const Text('open'))),
        locale: locale,
        textScale: textScale,
        extra: [
          findFiguresProvider.overrideWithValue(chain),
          scriptAuthorProvider.overrideWithValue(author),
          playwrightProvider
              .overrideWithValue(FakePlaywright(title: 'Mimi im Garten')),
          ...lookVocabularyOverrides(shippedVocabulary),
          ...craftDeckOverrides(),
          stageSetFlatsProvider
              .overrideWithValue(StageSetFlats(h.stageSets, _Painter())),
          aiAccountConnectedProvider.overrideWith((ref) async => true),
          storyEditingProvider.overrideWithValue(editing),
          storiesItemLinksProvider.overrideWithValue(ItemLinks(
              open: open,
              preview: (item, {double size = 72}) => SizedBox.square(
                  dimension: size, child: const Placeholder()))),
          ...doors ?? oneTapDoors,
        ]);
    await h.tapKey(tester, 'openTogether');
    await h.settle(tester);
  }

  ResourceRef pictureRef(Drawing d) =>
      ResourceRef(ResourceKind.drawing, d.id.value);

  Future<Drawing> fresh(WidgetTester tester) async =>
      (await tester.runAsync(() => h.library.addDrawing(libraryTestJpeg)))!;

  Future<List<Figure>> cutOut(
          WidgetTester tester, Drawing drawing, List<String> actors,
          {bool withParts = false}) async =>
      (await tester.runAsync(() async {
        final saved = await h.library.saveFigures(drawing.id, [
          for (final (i, name) in actors.indexed)
            FigureDraft(
                spritePng: libraryTestPng,
                maskPng: libraryTestPng,
                box: PixelBox(x: 10, y: 10 + i * 20, width: 220, height: 18),
                defaultRole: DefaultRole.actor,
                name: name),
          h.draft(DefaultRole.fixed, 'Tree', height: 20, x: 250),
        ]);
        if (withParts) await _parts(h, saved.take(actors.length));
        return saved;
      }))!;

  /// A cut picture: [actors] big enough for parts and a tree.
  Future<(Drawing, List<Figure>)> cut(WidgetTester tester, List<String> actors,
      {bool withParts = false, String? title}) async {
    final drawing = await fresh(tester);
    if (title != null) {
      await tester.runAsync(() => h.library.applyAnalysis(
          drawing.id,
          DrawingAnalysis(
              formatVersion: 2,
              model: 'test/model',
              language: 'de',
              drawing: DrawingFindings(title: title),
              figures: const [])));
    }
    return (
      drawing,
      await cutOut(tester, drawing, actors, withParts: withParts)
    );
  }

  Future<StageSet> stageSetOn(
          WidgetTester tester, Drawing drawing, String title) async =>
      (await tester.runAsync(() async {
        final plate =
            await BackgroundPlates(h.library, h.remover).refresh(drawing.id);
        return h.stageSets.save(StageSet(
          id: StageSetId('set-${drawing.id.value}'),
          title: title,
          screens: [
            StageScreen(base: PlateScreenBase(FigureRef(plate!.id.value))),
          ],
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ));
      }))!;

  /// A story with two lines, [recorded] of them with a recording.
  Future<Story> story(WidgetTester tester, String id,
          {String title = 'Mimi in the garden',
          List<Drawing> sources = const [],
          String figure = 'f-none',
          StageSet? stageSet,
          int recorded = 0}) async =>
      (await tester.runAsync(() => h.stories.save(Story(
            id: StoryId(id),
            title: title,
            language: 'en',
            createdAt: DateTime.utc(2026, 12, 1),
            updatedAt: DateTime.utc(2026, 12, 1),
            sources: [for (final s in sources) DrawingRef(s.id.value)],
            content: ScriptedStory(StoryScript(
              cast: [
                CastMember(
                    id: const RoleId('fox'),
                    name: 'Fox',
                    figure: FigureRef(figure)),
              ],
              scenes: [
                Scene(
                  id: 'one',
                  backdrop: stageSet == null
                      ? CanvasBackdrop()
                      : ScreenBackdrop(ScreenRef(
                          '${stageSet.id.value}/${stageSet.screens.first.id.value}')),
                  onStage: const [
                    Placement(role: RoleId('fox'), at: StagePoint(0.5, 0.9))
                  ],
                  timeline: [
                    SayStep(const RoleSpeaker(RoleId('fox')), 'Hello.',
                        recording:
                            recorded > 0 ? const ClipRef('clip-1') : null),
                    SayStep(const Narrator(), 'The end.',
                        recording:
                            recorded > 1 ? const ClipRef('clip-2') : null),
                  ],
                ),
              ],
            )),
          ))))!;

  Finder row(ChainStep step) => find.byKey(ValueKey('chainRow-${step.name}'));

  Finder inRow(ChainStep step, Finder what) =>
      find.descendant(of: row(step), matching: what);

  Finder action(ChainStep step, ChainAction action) =>
      inRow(step, find.byKey(ValueKey('chainAction-${action.name}')));

  /// The row says [state] (and [detail] when given).
  void expectState(ChainStep step, String state, [String? detail]) {
    expect(inRow(step, saying(detail == null ? state : '$state · $detail')),
        findsOneWidget,
        reason: '${step.name}: $state${detail == null ? '' : ' · $detail'}');
  }

  Future<void> show(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await show(tester, finder);
    await tester.tap(finder);
    await h.settle(tester);
  }

  Future<void> back(WidgetTester tester) async {
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await h.settle(tester);
  }

  for (final (i, (size, label)) in librarySizes.indexed) {
    for (final textScale in const [1.0, 2.0]) {
      final locale = (i.isEven) == (textScale == 1.0) ? 'en' : 'de';
      final AppLocalizations l10n =
          locale == 'en' ? AppLocalizationsEn() : AppLocalizationsDe();

      testWidgets(
          'a picture\'s chain: what is done, what is open, and each action '
          '($label, $locale, text scale $textScale)', (tester) async {
        // A fresh picture: only the picture itself is done.
        final drawing = await fresh(tester);
        subject = pictureRef(drawing);
        await pumpHome(tester, size, locale: locale, textScale: textScale);
        expect(find.byKey(const ValueKey('madeTogetherPage')), findsOneWidget);
        expect(find.bySemanticsLabel(l10n.madeTogether), findsOneWidget);
        expect(find.byKey(const ValueKey('hint-madeTogether')), findsOneWidget);
        expect(find.byKey(const ValueKey('madeTogetherName')), findsOneWidget);
        for (final step in ChainStep.values) {
          expect(row(step), findsOneWidget, reason: step.name);
        }
        expect(inRow(ChainStep.picture, saying(l10n.chainPicture)),
            findsOneWidget);
        expectState(ChainStep.picture, l10n.lookStepDone);
        expectState(ChainStep.figures, l10n.lookStepOpen);
        expectState(
            ChainStep.parts, l10n.lookStepWaiting, l10n.chainAfterFigures);
        expectState(ChainStep.stageSet, l10n.lookStepOpen);
        expectState(ChainStep.story, l10n.lookStepOpen);
        expectState(
            ChainStep.voices, l10n.lookStepWaiting, l10n.chainAfterStory);
        // One action per open row, none on a row that waits; each big enough to the finger.
        for (final (step, flow, text) in [
          (ChainStep.figures, ChainAction.cut, l10n.chainCut),
          (
            ChainStep.stageSet,
            ChainAction.makeStageSet,
            l10n.drawingMakeStageSet
          ),
          (ChainStep.story, ChainAction.oneTap, l10n.storyInOneTap),
        ]) {
          await show(tester, action(step, flow));
          expect(inRow(step, find.bySemanticsLabel(text)), findsWidgets);
          expect(tester.getSize(action(step, flow)).shortestSide,
              greaterThanOrEqualTo(48));
        }
        expect(action(ChainStep.parts, ChainAction.findParts), findsNothing);
        expect(action(ChainStep.voices, ChainAction.record), findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets(
          'a picture with everything: the rows show what was made and lead '
          'there ($label, $locale, text scale $textScale)', (tester) async {
        final (drawing, figures) = await cut(tester, ['Mimi', 'Fox'],
            withParts: true, title: 'Garden');
        final set = await stageSetOn(tester, drawing, 'In the garden');
        await story(tester, 's-1',
            sources: [drawing], stageSet: set, recorded: 1);
        subject = pictureRef(drawing);
        await pumpHome(tester, size, locale: locale, textScale: textScale);
        expect(saying('Garden'), findsOneWidget);
        expectState(
            ChainStep.figures, l10n.lookStepDone, l10n.pictureFigureCount(3));
        expectState(
            ChainStep.parts, l10n.lookStepDone, l10n.chainPartsCount(2, 2));
        expectState(ChainStep.stageSet, l10n.lookStepDone);
        expectState(ChainStep.story, l10n.lookStepDone);
        expectState(
            ChainStep.voices, l10n.lookStepPartly, l10n.chainVoicesCount(1, 2));
        // Several figures: the row opens the Figures tab with only this picture's.
        await tap(
            tester,
            inRow(
                ChainStep.figures, find.byKey(const ValueKey('stepRowOpen'))));
        expect(filtered, [(ResourceKind.figure, drawing.id)]);
        expect(opened, isEmpty);
        // The figures as small pictures with their names, every one built.
        for (final figure in figures) {
          expect(
              find.byKey(ValueKey('chainThing-figure-${figure.id.value}'),
                  skipOffstage: false),
              findsOneWidget);
        }
        await show(tester, inRow(ChainStep.figures, saying('Mimi')));
        // A figure's tile opens its page.
        final mimi =
            find.byKey(ValueKey('chainThing-figure-${figures[0].id.value}'));
        expect(tester.getSize(mimi).shortestSide, greaterThanOrEqualTo(48));
        await tap(tester, mimi);
        expect(opened.single,
            ResourceRef(ResourceKind.figure, figures[0].id.value));
        await back(tester);
        // One stage set, one story: the tile and the row itself open it.
        await tap(tester,
            find.byKey(ValueKey('chainThing-stageSet-${set.id.value}')));
        expect(opened.last, ResourceRef(ResourceKind.stageSet, set.id.value));
        await back(tester);
        await tap(tester,
            inRow(ChainStep.story, find.byKey(const ValueKey('stepRowOpen'))));
        expect(opened.last, const ResourceRef(ResourceKind.story, 's-1'));
        await back(tester);
        // Some lines are recorded: the row says how many and offers the rest.
        await tap(tester, action(ChainStep.voices, ChainAction.record));
        expect(editing.edited, [const StoryId('s-1')]);
        // No recording shows as a tile: they are heard in the story.
        expect(inRow(ChainStep.voices, find.byType(Placeholder)), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }

    final locale = i.isEven ? 'de' : 'en';
    final AppLocalizations l10n =
        locale == 'en' ? AppLocalizationsEn() : AppLocalizationsDe();

    testWidgets('a story\'s chain, upwards from the story ($label, $locale)',
        (tester) async {
      final (drawing, figures) = await cut(tester, ['Mimi']);
      final set = await stageSetOn(tester, drawing, 'In the garden');
      await story(tester, 's-1',
          sources: [drawing], figure: figures[0].id.value, stageSet: set);
      subject = const ResourceRef(ResourceKind.story, 's-1');
      await pumpHome(tester, size, locale: locale);
      expect(find.byKey(const ValueKey('madeTogetherName')), findsOneWidget);
      expect(saying('Mimi in the garden'), findsOneWidget);
      expect(inRow(ChainStep.picture, saying(l10n.tabImages)), findsOneWidget);
      expect(inRow(ChainStep.story, saying(l10n.chainStory)), findsOneWidget);
      expect(row(ChainStep.parts), findsNothing);
      expectState(
          ChainStep.figures, l10n.lookStepDone, l10n.pictureFigureCount(1));
      expectState(ChainStep.voices, l10n.lookStepOpen);
      // Its picture leads to the picture's page; the story's own row to the story.
      await tap(tester,
          find.byKey(ValueKey('chainThing-drawing-${drawing.id.value}')));
      expect(opened.single, pictureRef(drawing));
      await back(tester);
      await tap(tester,
          inRow(ChainStep.story, find.byKey(const ValueKey('stepRowOpen'))));
      expect(opened.last, subject);
      await back(tester);
      await tap(tester, action(ChainStep.voices, ChainAction.record));
      expect(editing.edited, [const StoryId('s-1')]);
      expect(tester.takeException(), isNull);
    });
  }

  const phone = Size(390, 844);
  final AppLocalizations en = AppLocalizationsEn();

  testWidgets(
      'several stage sets and stories of a picture: their rows open the '
      'filtered tabs, a tile its own thing; without the door only the tiles do',
      (tester) async {
    final (drawing, _) = await cut(tester, ['Mimi'], withParts: true);
    final first = await stageSetOn(tester, drawing, 'In the garden');
    await tester.runAsync(() => h.stageSets.save(StageSet(
          id: const StageSetId('second'),
          title: 'At night',
          screens: first.screens,
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        )));
    await story(tester, 's-1', sources: [drawing]);
    await story(tester, 's-2', stageSet: first);
    subject = pictureRef(drawing);
    await pumpHome(tester, phone);
    final openRow = find.byKey(const ValueKey('stepRowOpen'));
    await tap(tester, inRow(ChainStep.stageSet, openRow));
    await tap(tester, inRow(ChainStep.story, openRow));
    expect(filtered, [
      (ResourceKind.stageSet, drawing.id),
      (ResourceKind.story, drawing.id),
    ]);
    expect(opened, isEmpty);
    await tap(tester, find.byKey(const ValueKey('chainThing-stageSet-second')));
    expect(opened.single, const ResourceRef(ResourceKind.stageSet, 'second'));

    await tester.pumpWidget(const SizedBox());
    await pumpHome(tester, phone, doors: const []);
    expect(inRow(ChainStep.stageSet, openRow), findsNothing);
    expect(inRow(ChainStep.story, openRow), findsNothing);
    expect(find.byKey(const ValueKey('chainThing-stageSet-second')),
        findsOneWidget);
  });

  testWidgets('"Cut figures" opens the review; back, the row is done',
      (tester) async {
    final drawing = await fresh(tester);
    subject = pictureRef(drawing);
    await pumpHome(tester, phone);
    await tap(tester, action(ChainStep.figures, ChainAction.cut));
    expect(find.byType(FigureReviewScreen), findsOneWidget);
    // What the review saves.
    await cutOut(tester, drawing, ['Mimi']);
    await back(tester);
    expect(find.byType(FigureReviewScreen), findsNothing);
    expectState(ChainStep.figures, en.lookStepDone, en.pictureFigureCount(2));
    // The parts no longer wait: their step is open now.
    expectState(ChainStep.parts, en.lookStepOpen);
    expect(action(ChainStep.parts, ChainAction.findParts), findsOneWidget);
  });

  testWidgets(
      '"Cut figures" waits while a one-tap run works on the picture, and is '
      'back when it is over', (tester) async {
    final drawing = await fresh(tester);
    subject = pictureRef(drawing);
    await pumpHome(tester, phone);
    final runs = ProviderScope.containerOf(
            tester.element(find.byType(MadeTogetherScreen)),
            listen: false)
        .read(oneTapRunsProvider.notifier)
      ..goesOn(1, {drawing.id});
    await h.settle(tester);
    expectState(ChainStep.figures, en.lookStepWaiting, en.chainAfterOneTap);
    expect(action(ChainStep.figures, ChainAction.cut), findsNothing);
    runs.ended(1);
    await h.settle(tester);
    expectState(ChainStep.figures, en.lookStepOpen);
    expect(action(ChainStep.figures, ChainAction.cut), findsOneWidget);
  });

  testWidgets('"Find mouths and parts" opens the find-parts screen; back, done',
      (tester) async {
    final (drawing, figures) = await cut(tester, ['Mimi', 'Fox']);
    subject = pictureRef(drawing);
    await pumpHome(tester, phone);
    await tap(tester, action(ChainStep.parts, ChainAction.findParts));
    expect(find.byType(FindPartsScreen), findsOneWidget);
    await tester.runAsync(() => _parts(h, figures.take(1)));
    await back(tester);
    // For one of two: partly, and the rest is still offered.
    expectState(ChainStep.parts, en.lookStepPartly, en.chainPartsCount(1, 2));
    expect(action(ChainStep.parts, ChainAction.findParts), findsOneWidget);
    await tester.runAsync(() => _parts(h, figures.skip(1).take(1)));
    await h.settle(tester);
    expectState(ChainStep.parts, en.lookStepDone, en.chainPartsCount(2, 2));
    expect(action(ChainStep.parts, ChainAction.findParts), findsNothing);
  });

  testWidgets('"Make a stage set" opens the flow from this picture; back, done',
      (tester) async {
    final (drawing, _) = await cut(tester, ['Mimi'], withParts: true);
    subject = pictureRef(drawing);
    await pumpHome(tester, phone);
    await tap(tester, action(ChainStep.stageSet, ChainAction.makeStageSet));
    expect(find.byType(StageSetFromImageScreen), findsOneWidget);
    // What the flow saves; leaving it comes back to the page.
    final set = await stageSetOn(tester, drawing, 'In the garden');
    await back(tester);
    expect(find.byType(StageSetFromImageScreen), findsNothing);
    expect(find.byKey(const ValueKey('madeTogetherPage')), findsOneWidget);
    expectState(ChainStep.stageSet, en.lookStepDone);
    expect(find.byKey(ValueKey('chainThing-stageSet-${set.id.value}')),
        findsOneWidget);
  });

  testWidgets(
      '"Story in one tap" runs from this picture and comes back with the '
      'stage set and the story done; the story\'s row opens it',
      (tester) async {
    final (drawing, _) = await cut(tester, ['Mimi'], withParts: true);
    subject = pictureRef(drawing);
    await pumpHome(tester, phone);
    await tap(tester, action(ChainStep.story, ChainAction.oneTap));
    expect(find.byType(OneTapScreen), findsOneWidget);
    await tester.scrollUntilVisible(find.byKey(const ValueKey('oneTapGo')), 100,
        scrollable: find
            .descendant(
                of: find.byKey(const ValueKey('oneTapChoosing')),
                matching: find.byType(Scrollable))
            .first);
    await h.tapKey(tester, 'oneTapGo');
    await h.settle(tester);
    // The run's end is this page again, not a second one on top.
    expect(find.byType(OneTapScreen), findsNothing);
    expect(find.byType(MadeTogetherScreen), findsOneWidget);
    expectState(ChainStep.stageSet, en.lookStepDone);
    expectState(ChainStep.story, en.lookStepDone);
    final written = (await tester.runAsync(h.stories.stories))!.single;
    await tap(tester,
        inRow(ChainStep.story, find.byKey(const ValueKey('stepRowOpen'))));
    expect(opened.single, ResourceRef(ResourceKind.story, written.id.value));
  });

  testWidgets('with a stage set, "Story in one tap" starts on it',
      (tester) async {
    final (drawing, _) = await cut(tester, ['Mimi'], withParts: true);
    await stageSetOn(tester, drawing, 'In the garden');
    subject = pictureRef(drawing);
    await pumpHome(tester, phone);
    await tap(tester, action(ChainStep.story, ChainAction.oneTap));
    expect(find.byType(OneTapScreen), findsOneWidget);
    expect(saying(en.oneTapStartsOnStageSet), findsOneWidget);
    expect((await tester.runAsync(h.stageSets.stageSets))!, hasLength(1));
  });

  testWidgets('"Record voices" opens the story\'s editor; recorded, done',
      (tester) async {
    final (drawing, _) = await cut(tester, ['Mimi'], withParts: true);
    await story(tester, 's-1', sources: [drawing]);
    subject = pictureRef(drawing);
    await pumpHome(tester, phone);
    expectState(ChainStep.voices, en.lookStepOpen);
    await tap(tester, action(ChainStep.voices, ChainAction.record));
    expect(editing.edited, [const StoryId('s-1')]);
    // What the editor saves: every line with a recording.
    await story(tester, 's-1', sources: [drawing], recorded: 2);
    await h.settle(tester);
    expectState(ChainStep.voices, en.lookStepDone, en.chainVoicesCount(2, 2));
    expect(action(ChainStep.voices, ChainAction.record), findsNothing);
  });

  testWidgets('the page follows the library: a figure put back elsewhere',
      (tester) async {
    final (drawing, figures) = await cut(tester, ['Mimi', 'Fox']);
    subject = pictureRef(drawing);
    await pumpHome(tester, phone);
    expectState(ChainStep.figures, en.lookStepDone, en.pictureFigureCount(3));
    await tester.runAsync(() => h.library.deleteFigure(figures[1].id));
    await h.settle(tester);
    expectState(ChainStep.figures, en.lookStepDone, en.pictureFigureCount(2));
    expect(
        find.byKey(ValueKey('chainThing-figure-${figures[1].id.value}'),
            skipOffstage: false),
        findsNothing);
    // Every figure put back: the step is open again.
    await tester.runAsync(() async {
      await h.library.deleteFigure(figures[0].id);
      await h.library.deleteFigure(figures[2].id);
    });
    await h.settle(tester);
    expectState(ChainStep.figures, en.lookStepOpen);
    expect(action(ChainStep.figures, ChainAction.cut), findsOneWidget);
  });

  testWidgets(
      'on a trip from the story maker: the page works, without "Story in one '
      'tap"', (tester) async {
    final (drawing, _) = await cut(tester, ['Mimi'], withParts: true);
    subject = pictureRef(drawing);
    // The shell's one-tap doors are null on a trip (and while a run goes on).
    await pumpHome(tester, phone, doors: const []);
    expectState(ChainStep.story, en.lookStepOpen);
    expect(action(ChainStep.story, ChainAction.oneTap), findsNothing);
    expect(
        action(ChainStep.stageSet, ChainAction.makeStageSet), findsOneWidget);
  });

  testWidgets('unwired doors: the rows name what was made and open nothing',
      (tester) async {
    final (drawing, figures) = await cut(tester, ['Mimi'], withParts: true);
    subject = pictureRef(drawing);
    await h.pump(
        tester,
        phone,
        Builder(
            builder: (context) => TextButton(
                key: const ValueKey('openTogether'),
                onPressed: () => openMadeTogether(context, subject),
                child: const Text('open'))),
        locale: 'en');
    await h.tapKey(tester, 'openTogether');
    await h.settle(tester);
    expect(inRow(ChainStep.figures, saying('Mimi')), findsOneWidget);
    expect(inRow(ChainStep.picture, find.byKey(const ValueKey('stepRowOpen'))),
        findsNothing);
    await tester
        .tap(find.byKey(ValueKey('chainThing-figure-${figures[0].id.value}')));
    await h.settle(tester);
    expect(find.byType(MadeTogetherScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'a library that can\'t be read: the page says so instead of waiting, '
      'and reads again on "Try again"', (tester) async {
    final (drawing, _) = await cut(tester, ['Mimi']);
    subject = pictureRef(drawing);
    final sets = _UnreadStageSets(h.stageSets)..fail = true;
    await pumpHome(tester, phone, doors: [
      ...oneTapDoors,
      madeTogetherProvider.overrideWithValue(MadeTogether(
          figures: h.library, stageSets: sets, stories: h.stories)),
    ]);
    expect(saying(en.madeTogetherUnread), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byKey(const ValueKey('madeTogetherPage')), findsNothing);
    // Still unreadable: it says so again.
    await h.tapKey(tester, 'madeTogetherRetry');
    expect(saying(en.madeTogetherUnread), findsOneWidget);
    sets.fail = false;
    await h.tapKey(tester, 'madeTogetherRetry');
    expect(find.byKey(const ValueKey('madeTogetherPage')), findsOneWidget);
    expect(saying(en.madeTogetherUnread), findsNothing);
    // A later read that fails keeps the rows as they were.
    sets.fail = true;
    await cutOut(tester, drawing, ['Fox']);
    await h.settle(tester);
    expect(find.byKey(const ValueKey('madeTogetherPage')), findsOneWidget);
    expect(saying(en.madeTogetherUnread), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a thing that is gone: the page says so', (tester) async {
    subject = const ResourceRef(ResourceKind.drawing, 'gone');
    await pumpHome(tester, phone);
    expect(saying(en.madeTogetherGone), findsOneWidget);
    expect(find.byKey(const ValueKey('madeTogetherPage')), findsNothing);
  });
}

Future<void> _parts(LibraryTabHarness h, Iterable<Figure> figures) async {
  for (final figure in figures) {
    await h.library.applyParts(
        figure.id,
        FigureParts(
            formatVersion: 1,
            model: 'test/model',
            language: 'de',
            parts: const []));
  }
}

/// The stage sets of [_inner], unreadable while [fail] is set.
final class _UnreadStageSets implements StageSetLibrary {
  _UnreadStageSets(this._inner);

  final StageSetLibrary _inner;
  var fail = false;

  @override
  Stream<void> get changes => _inner.changes;

  @override
  Future<List<StageSet>> stageSets() =>
      fail ? Future.error(StateError('unreadable')) : _inner.stageSets();

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
