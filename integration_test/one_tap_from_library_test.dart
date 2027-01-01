// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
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
    show CreateStoryScreen, OneTapScreen;
import 'package:kritzel_theater/features/stories/stage_sets/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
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

/// "Story in one tap" from what the library already holds, on a device (plan
/// one-tap-from-anywhere) with the real OpenCV, the cut-out model the build carries and a fake
/// AI (no key, no request leaves the device), on a made-up test photo. The family scans the
/// picture as usual (the AI looks at it, the figures are cut and saved), then: (a) the
/// picture's page → "Story in one tap": the screen shows the picture and who plays, one figure
/// is left out by a tap, the run looks at nothing and cuts nothing again (its rows are ticked
/// "already there"), and the story casts every other figure, not the one left out; (b) the
/// stage set that run made → its page → "Story in one tap": only the story is written, on
/// that stage set; (c) "Create a story" → "From a stage set" picks it in the library's Stage
/// sets tab and opens the same screen. Screenshots `one-tap-from-picture-en`,
/// `one-tap-from-stage-set-en` and `create-story-chooser-four-en`.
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

  /// Taps the widget with [key]: an action under a page's "more" is reached through it, a
  /// widget further down a screen's list is scrolled to, and a note over the screen's bottom
  /// edge is taken away first.
  Future<void> tapKey(WidgetTester tester, String key,
      {bool settled = true}) async {
    await openMoreFor(tester, key);
    final finder = find.byKey(ValueKey(key));
    if (!shows(finder)) {
      for (final screen in [
        find.byType(OneTapScreen),
        find.byType(CreateStoryScreen)
      ]) {
        final list =
            find.descendant(of: screen, matching: find.byType(Scrollable));
        if (shows(list)) {
          await tester.scrollUntilVisible(finder, 200, scrollable: list.first);
          break;
        }
      }
    }
    await waitFor(tester, finder);
    await tapWhenFree(tester, finder, what: key);
    if (settled) {
      await settle(tester);
    } else {
      await tester.pump();
    }
  }

  /// Back to the home, whatever is open.
  Future<void> goHome(WidgetTester tester) async {
    tester
        .state<NavigatorState>(find.byType(Navigator).first)
        .popUntil((route) => route.isFirst);
    await settle(tester);
  }

  testWidgets(
      'a scanned picture: "Story in one tap" from its page skips the look and '
      'the cut and leaves one figure out; then from the stage set it made, '
      'from its page and through "Create a story"', (tester) async {
    const locale = Locale('en');
    final l10n = lookupAppLocalizations(locale);
    tester.platformDispatcher.localesTestValue = [locale];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    // The parent's consent, as given before.
    SharedPreferences.setMockInitialValues(ownAiAccountPrefs());
    final root = await Directory.systemTemp.createTemp('one_tap_from_test');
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
    await tester.pumpAndSettle();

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
    expect(gateway.scans, 1);
    final picture = (await library.drawings()).single;
    expect(picture.analysedAt, isNotNull);
    final players = [
      for (final figure in await library.figures(drawing: picture.id))
        if (figure.defaultRole != DefaultRole.fixed) figure
    ];
    expect(players.length, greaterThanOrEqualTo(2),
        reason: 'the dog and at least one of its things');

    // (a) The end of the scan offers the story too; the walk goes through the picture's page.
    await bringIntoReach(
        tester, find.byKey(const ValueKey('whatNextStoryInOneTap')));
    expect(find.byKey(const ValueKey('whatNextStoryInOneTap')), findsOneWidget);
    await tapKey(tester, 'whatNextPicture-${picture.id.value}');
    await waitFor(tester, find.byKey(const ValueKey('picturePage')));
    await tapKey(tester, 'drawingStoryInOneTap');
    await waitFor(tester, find.byType(OneTapScreen));
    await waitFor(
        tester, find.byKey(ValueKey('oneTapPicture-${picture.id.value}')));
    // New photos are not asked for.
    expect(find.byKey(const ValueKey('oneTapPickPhotos')), findsNothing);
    // One figure stays out: the last of those that would play.
    final out = players.last;
    await tapKey(tester, 'oneTapPlayer-${out.id.value}');
    expect(
        tester
            .widget<Text>(
                find.byKey(ValueKey('oneTapPlayerName-${out.id.value}')))
            .style
            ?.decoration,
        TextDecoration.lineThrough);
    await binding.takeScreenshot('one-tap-from-picture-en');

    // The writer is held: the steps show what was there already.
    final scans = gateway.scans;
    gateway.holdWrites = Completer<void>();
    await tapKey(tester, 'oneTapGo', settled: false);
    final clock = Stopwatch()..start();
    while (gateway.writes == 0) {
      expect(clock.elapsed, lessThan(const Duration(seconds: 240)));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
    }
    for (final step in ['looking', 'cutting']) {
      expect(
          find.descendant(
              of: find.byKey(ValueKey('oneTapRow-$step-0')),
              matching: find.textContaining(l10n.lookStepAlreadyThere)),
          findsOneWidget,
          reason: step);
    }
    // The picture's page, as a row opens it: while the run works on the picture, cutting more
    // and deleting wait, and a note says why.
    final onRun = tester.element(find.byType(OneTapScreen));
    unawaited(ProviderScope.containerOf(onRun, listen: false)
        .read(storiesItemLinksProvider)
        .open!(onRun, ResourceRef(ResourceKind.drawing, picture.id.value)));
    await waitFor(tester, find.byKey(const ValueKey('pictureInOneTap')));
    await tester.pumpAndSettle();
    expect(shown(l10n.pictureInOneTap), findsOneWidget);
    await openMoreFor(tester, 'drawingDelete');
    expect(
        tester
            .widget<PopupMenuItem<int>>(
                find.byKey(const ValueKey('drawingDelete')))
            .enabled,
        isFalse);
    await tester.tapAt(const Offset(4, 4)); // closes the menu
    await tester.pumpAndSettle();
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pump(const Duration(milliseconds: 500));
    gateway.holdWrites!.complete();
    gateway.holdWrites = null;
    // The run ends on "Made together"; the story's row opens the review.
    await reviewFromChain(tester);
    await settle(tester);
    expect(gateway.scans, scans, reason: 'the picture was not looked at again');
    expect((await library.figures(drawing: picture.id)).length,
        (await library.figures()).length,
        reason: 'nothing was cut again');
    final first = (await stories.story((await stories.stories()).single.id))!;
    expect(first.brief!.everyonePlays, isTrue);
    expect(first.brief!.leftOut, [FigureRef(out.id.value)]);
    final cast = [
      for (final member in (first.content as ScriptedStory).script.cast)
        member.figure?.id
    ];
    expect(
        cast,
        containsAll([
          for (final figure in players)
            if (figure.id != out.id) figure.id.value
        ]));
    expect(cast, isNot(contains(out.id.value)));
    // Everyone asked for plays: the review names nobody as missing.
    expect(
        find.byWidgetPredicate((w) => switch (w.key) {
              ValueKey<String>(:final value) =>
                value.startsWith('reviewEveryoneMissing-'),
              _ => false,
            }),
        findsNothing);

    // (b) The stage set that run made: its page starts the next story on it.
    final set = (await stageSets.stageSets()).single;
    await goHome(tester);
    await tapKey(tester, 'library');
    await tapKey(tester, 'libraryTab-stageSets');
    await tapKey(tester, 'stageSet-${set.id.value}');
    await tapKey(tester, 'stageSetStoryInOneTap');
    await waitFor(tester, find.byType(OneTapScreen));
    await waitFor(tester, find.byKey(const ValueKey('oneTapStageSet')));
    expect(shown(l10n.oneTapStartsOnStageSet), findsOneWidget);
    await binding.takeScreenshot('one-tap-from-stage-set-en');
    final parts = gateway.parts;
    await tapKey(tester, 'oneTapGo', settled: false);
    // A run on a stage set ends on "Made together" of the story it wrote.
    await reviewFromChain(tester);
    await settle(tester);
    expect(gateway.scans, scans);
    expect(gateway.parts, parts);
    expect(await stageSets.stageSets(), hasLength(1));
    final written = await stories.stories();
    expect(written, hasLength(2));
    for (final summary in written) {
      expect((await stories.story(summary.id))!.brief!.stageSets, [set.id]);
    }

    // (c) "Create a story" → "From a stage set": picked in the library's own tab.
    await goHome(tester);
    await tapKey(tester, 'homeCreateStory');
    await waitFor(tester, find.byType(CreateStoryScreen));
    await binding.takeScreenshot('create-story-chooser-four-en');
    await tapKey(tester, 'createFromStageSet');
    await waitFor(tester, find.byKey(const ValueKey('oneTapPickStageSet')));
    await tapKey(tester, 'stageSet-${set.id.value}');
    await tapKey(tester, 'stageSetsStoryInOneTap');
    await waitFor(tester, find.byType(OneTapScreen));
    await waitFor(tester, find.byKey(const ValueKey('oneTapStageSet')));
    expect(find.byKey(const ValueKey('oneTapPickStageSet')), findsNothing);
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
