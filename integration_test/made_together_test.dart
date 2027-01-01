// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/presentation/library_providers.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/library/data/drift_story_library.dart';
import 'package:kritzel_theater/features/stories/one_tap/one_tap.dart'
    show OneTapScreen;
import 'package:kritzel_theater/features/stories/stage_sets/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_set_editor_screen.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_sets_providers.dart'
    show stageSetLibraryProvider;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/busy.dart';
import 'fixtures/test_photos.dart';
import 'support/item_pages.dart';
import 'support/made_together.dart';
import 'support/one_tap_gateway.dart';
import 'support/own_ai_account.dart';
import 'support/quiet_hints.dart';
import 'support/start_app.dart';
import 'support/look_finders.dart';
import 'support/tapping.dart';

/// "Made together" and "Carry on" on a device (plan made-together), with the real OpenCV, the
/// cut-out model the build carries and a fake AI (no key, no request leaves the device), on a
/// made-up test photo. A new install has nothing to carry on with. The family scans a picture
/// as usual; its page leads to "Made together", which shows the picture and its figures as
/// done and the stage set and the story as still to do; the row of its figures opens the
/// Figures tab with only this picture's. "Make a stage set" runs the usual
/// flow from this picture and comes back to the page, the stage set now a row that is done.
/// "Story in one tap" then writes on that stage set and ends on the page again, where the
/// story's row opens the review. Back home, "Carry on" leads to that draft. Screenshots
/// `made-together-open-en`, `figures-from-picture-en`, `made-together-done-en` and `home-carry-on-en`.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  quietHints();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  bool shows(Finder finder) => finder.evaluate().isNotEmpty;

  /// Waits for the background work (OpenCV, the model, database, files) to finish.
  Future<void> settle(WidgetTester tester) async {
    final clock = Stopwatch()..start();
    var calm = 0;
    while (clock.elapsed < const Duration(seconds: 60)) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
      calm = shows(busyMarks()) ? 0 : calm + 1;
      if (calm >= 3) break;
    }
    await tester.pumpAndSettle();
  }

  Future<void> waitFor(WidgetTester tester, Finder finder,
      {Duration limit = const Duration(seconds: 120)}) async {
    final clock = Stopwatch()..start();
    while (!shows(finder)) {
      expect(clock.elapsed, lessThan(limit), reason: '$finder');
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
    }
  }

  /// Taps [finder] once it is there, scrolled into reach and free of a note over it.
  Future<void> tapOn(WidgetTester tester, Finder finder,
      {bool settled = true}) async {
    await waitFor(tester, finder);
    await tapWhenFree(tester, finder);
    if (settled) {
      await settle(tester);
    } else {
      await tester.pump();
    }
  }

  Future<void> tapKey(WidgetTester tester, String key,
      {bool settled = true}) async {
    await openMoreFor(tester, key);
    await tapOn(tester, find.byKey(ValueKey(key)), settled: settled);
  }

  /// Taps figure [id] in the chooser at a spot no smaller figure's target covers.
  Future<void> tapFigure(WidgetTester tester, FigureId id) async {
    Rect rectOf(Element e) {
      final box = e.renderObject! as RenderBox;
      return box.localToGlobal(Offset.zero) & box.size;
    }

    final target = rectOf(
        find.byKey(ValueKey('chooserFigure-${id.value}')).evaluate().single);
    final area = target.width * target.height;
    final others = [
      for (final e in find
          .byWidgetPredicate((w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('chooserFigure-') &&
              w.key != ValueKey('chooserFigure-${id.value}'))
          .evaluate())
        if (rectOf(e) case final r when r.width * r.height <= area) r
    ];
    Offset? spot;
    for (var i = 1; spot == null && i < 10; i++) {
      for (var j = 1; spot == null && j < 10; j++) {
        final p = Offset(target.left + target.width * j / 10,
            target.top + target.height * i / 10);
        if (!others.any((r) => r.contains(p))) spot = p;
      }
    }
    expect(spot, isNotNull, reason: 'a free spot on figure ${id.value}');
    await tester.tapAt(spot!);
    await settle(tester);
  }

  testWidgets(
      'a scanned picture: "Made together" shows what is done and what is '
      'open; a stage set and a story are made from there; "Carry on" leads '
      'to the draft', (tester) async {
    const locale = Locale('en');
    final l10n = lookupAppLocalizations(locale);
    tester.platformDispatcher.localesTestValue = [locale];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    // The parent's consent, as given before.
    SharedPreferences.setMockInitialValues(ownAiAccountPrefs());
    final root = await Directory.systemTemp.createTemp('made_together_test');
    addTearDown(() => root.delete(recursive: true));
    final library = DriftDrawingLibrary(
        DrawingsDatabase(NativeDatabase.memory()),
        DrawingFiles(() async => root));
    addTearDown(library.close);
    final db = StoriesDatabase(NativeDatabase.memory());
    final stageSets =
        DriftStageSetLibrary(db, () async => Directory('${root.path}/stories'));
    addTearDown(stageSets.close);
    final stories = DriftStoryLibrary(db, closeDatabase: false);
    addTearDown(stories.close);
    final gateway = OneTapGateway();
    await binding.convertFlutterSurfaceToImage();
    await pumpKritzelApp(tester, key: UniqueKey(), overrides: [
      drawingLibraryProvider.overrideWithValue(library),
      stageSetLibraryProvider.overrideWithValue(stageSets),
      storyLibraryProvider.overrideWithValue(stories),
      aiGatewayProvider.overrideWithValue(gateway),
      photoSourceProvider
          .overrideWithValue(_Source([testPhotos['dog-on-a-rug-sideways']!])),
      // An AI account is connected (the key itself is never read here).
      aiAccountConnectedProvider.overrideWith((ref) async => true),
    ]);
    await settle(tester);
    final carryOn = find.byKey(const ValueKey('homeCarryOn'));
    // Nothing made yet: nothing to carry on with.
    expect(carryOn, findsNothing);

    // The usual scan: the photo, its paper, the AI's look, the review, saved.
    await tapKey(tester, 'scanDrawing');
    await tapKey(tester, 'scanPickPhotos');
    await tapKey(tester, 'scanSave');
    await tapKey(tester, 'scanReviewFigures', settled: false);
    final review = find.byKey(const ValueKey('reviewSave'));
    await waitFor(tester, review, limit: const Duration(seconds: 240));
    await settle(tester);
    while (shows(review)) {
      await tapKey(tester, 'reviewSave');
    }
    if (shows(find.byKey(const ValueKey('aiResultsDone')))) {
      await tapKey(tester, 'aiResultsDone');
    }
    await waitFor(tester, find.byKey(const ValueKey('scanWhatNext')));
    final picture = (await library.drawings()).single;
    final figures = await library.figures(drawing: picture.id);
    // The figure that plays: the first that isn't part of the scenery.
    final player =
        figures.firstWhere((f) => f.defaultRole != DefaultRole.fixed);

    // The picture's page leads to "Made together".
    await tapKey(tester, 'whatNextPicture-${picture.id.value}');
    await waitFor(tester, find.byKey(const ValueKey('picturePage')));
    await tapKey(tester, 'madeTogetherLink');
    await waitFor(tester, find.byType(MadeTogetherScreen));
    await settle(tester);
    expect(
        tester
            .widget<MadeTogetherScreen>(find.byType(MadeTogetherScreen))
            .subject,
        ResourceRef(ResourceKind.drawing, picture.id.value));
    // Done: the picture and its figures. Open: the stage set and the story, each with the
    // one action that makes it.
    for (final step in ['picture', 'figures', 'stageSet', 'story']) {
      expect(chainRow(step), findsOneWidget, reason: step);
    }
    expect(chainAction('cut'), findsNothing);
    expect(chainAction('makeStageSet'), findsOneWidget);
    expect(chainAction('oneTap'), findsOneWidget);
    expect(chainRowOpen('stageSet'), findsNothing);
    expect(chainRowOpen('story'), findsNothing);
    expect(
        find.descendant(
            of: chainRow('stageSet'),
            matching: find.bySemanticsLabel(l10n.drawingMakeStageSet)),
        findsWidgets);
    await bringIntoReach(tester, chainRow('figures'));
    await binding.takeScreenshot('made-together-open-en');

    // The row of several figures: the Figures tab with only this picture's; back, the page.
    expect(figures.length, greaterThanOrEqualTo(2),
        reason: 'the dog and at least one of its things');
    await tapOn(tester, chainRowOpen('figures'));
    await waitFor(tester, find.byType(FiguresTab));
    await settle(tester);
    expect(find.byKey(ValueKey('filterMark-picture-${picture.id.value}')),
        findsOneWidget);
    expect(
        figures
            .where((f) => shows(find.byKey(ValueKey('figure-${f.id.value}')))),
        isNotEmpty);
    await binding.takeScreenshot('figures-from-picture-en');
    await leavePage(tester);
    await settle(tester);
    expect(find.byType(MadeTogetherScreen), findsOneWidget);

    // "Make a stage set": the usual flow from this picture, back on the page.
    await tapOn(tester, chainAction('makeStageSet'));
    await waitFor(tester, find.byType(StageSetFromImageScreen));
    await waitFor(tester, find.byKey(const ValueKey('figureChooser')));
    // The player is taken out of the picture: it stands on the stage set as a figure.
    await tapFigure(tester, player.id);
    await waitFor(tester, find.byKey(const ValueKey('fromImagePreview')));
    await tapKey(tester, 'fromImageNext', settled: false);
    await waitFor(tester, find.byType(StageSetEditorScreen),
        limit: const Duration(seconds: 240));
    await settle(tester);
    await tapKey(tester, 'stageSetSave', settled: false);
    await waitFor(tester, chainRowOpen('stageSet'),
        limit: const Duration(seconds: 240));
    await settle(tester);
    expect(find.byType(StageSetEditorScreen), findsNothing);
    expect(find.byKey(const ValueKey('stageSetPage')), findsNothing,
        reason: 'back on "Made together", not on the stage set\'s page');
    final set = (await stageSets.stageSets()).single;
    expect({for (final placed in set.screens.single.figures) placed.figure.id},
        contains(player.id.value));
    expect(chainAction('makeStageSet'), findsNothing);
    expect(chainAction('oneTap'), findsOneWidget);

    // "Story in one tap" starts on that stage set; the run's end is this page again.
    final scans = gateway.scans;
    await tapOn(tester, chainAction('oneTap'));
    await waitFor(tester, find.byType(OneTapScreen));
    await waitFor(tester, find.byKey(const ValueKey('oneTapStageSet')));
    final go = find.byKey(const ValueKey('oneTapGo'));
    await tester.scrollUntilVisible(go, 200,
        scrollable: find
            .descendant(
                of: find.byType(OneTapScreen),
                matching: find.byType(Scrollable))
            .first);
    await tapOn(tester, go, settled: false);
    await waitForChainStory(tester);
    await settle(tester);
    expect(find.byType(OneTapScreen), findsNothing);
    expect(find.byType(MadeTogetherScreen), findsOneWidget,
        reason: 'the page the run was started from, not a second one');
    expect(gateway.scans, scans, reason: 'the picture was not looked at again');
    expect(await stageSets.stageSets(), hasLength(1));
    final story = (await stories.stories()).single;
    expect(story.isDraft, isTrue);
    expect((await stories.story(story.id))!.brief!.stageSets, [set.id]);
    expect(chainAction('oneTap'), findsNothing);
    await bringIntoReach(tester, chainRow('stageSet'));
    await binding.takeScreenshot('made-together-done-en');

    // The story's row opens the review; back, the page is as it was.
    await reviewFromChain(tester);
    await settle(tester);
    await leavePage(tester);
    await settle(tester);
    expect(find.byType(MadeTogetherScreen), findsOneWidget);

    // Back home: "Carry on" leads to the draft's review.
    tester
        .state<NavigatorState>(find.byType(Navigator).first)
        .popUntil((route) => route.isFirst);
    await settle(tester);
    await waitFor(tester, carryOn);
    expect(saying(l10n.carryOn), findsOneWidget);
    await binding.takeScreenshot('home-carry-on-en');
    await tapOn(tester, carryOn);
    await waitFor(tester, find.byKey(const ValueKey('storyReview')));
    await settle(tester);
    expect(find.textContaining(story.title), findsWidgets);

    // The draft deleted: the picture's chain is whole but for the story, so "Carry on"
    // leads to the picture's "Made together".
    tester
        .state<NavigatorState>(find.byType(Navigator).first)
        .popUntil((route) => route.isFirst);
    await settle(tester);
    await stories.delete(story.id);
    await settle(tester);
    await tapOn(tester, carryOn);
    await waitFor(tester, find.byType(MadeTogetherScreen));
    await settle(tester);
    expect(
        tester
            .widget<MadeTogetherScreen>(find.byType(MadeTogetherScreen))
            .subject,
        ResourceRef(ResourceKind.drawing, picture.id.value));
    expect(chainRowOpen('stageSet'), findsOneWidget);
    expect(chainAction('oneTap'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _Photo implements PickedPhoto {
  _Photo(this.bytes);

  final List<int> bytes;

  @override
  Future<Uint8List> readBytes() async => Uint8List.fromList(bytes);

  @override
  Future<void> discard() async {}
}

/// Hands out its photos, once.
class _Source implements PhotoSource {
  _Source(this.next);

  List<List<int>> next;

  @override
  Future<PickedPhoto?> takePhoto() async =>
      next.isEmpty ? null : _Photo(next.removeAt(0));

  @override
  Future<List<PickedPhoto>> pickPhotos(
      {int limit = maxPhotosPerSession}) async {
    final picked = [for (final p in next.take(limit)) _Photo(p)];
    next = [];
    return picked;
  }
}
