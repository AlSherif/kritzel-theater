// SPDX-License-Identifier: AGPL-3.0-or-later

// The home's "Play the sample show" with the sample pack (plan sample-stories, Decision 7): it
// plays the manifest's sample story in the app's language once the library holds it, and the
// built-in show when the family deleted it.

import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/app.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/stories/library/data/drift_story_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_sets_providers.dart'
    show stageSetLibraryProvider;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

import '../fixtures/samples/test_pack.dart';
import '../support/real_io.dart';
import '../support/stage_sound.dart';

/// The app's assets, with the test pack's manifest as the sample pack's.
final class _Bundle extends CachingAssetBundle {
  _Bundle(this.manifest);

  final Uint8List manifest;

  @override
  Future<ByteData> load(String key) async =>
      key == 'assets/samples/manifest.json'
          ? ByteData.sublistView(manifest)
          : rootBundle.load(key);
}

/// Records the stories it was asked to play.
final class _Stage implements StoryStage {
  final played = <StoryId>[];

  @override
  Future<void> playStory(BuildContext context, StoryId story) async =>
      played.add(story);

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The figures the library holds (`figure` is asked; home's "Carry on" listens for changes
/// and finds no picture).
final class _Catalog implements FigureCatalog {
  _Catalog(this.ids);

  final Set<String> ids;

  @override
  Stream<void> get changes => const Stream.empty();

  @override
  Future<List<Drawing>> drawings() async => const [];

  @override
  Future<Figure?> figure(FigureId id) async =>
      ids.contains(id.value) ? _figure(id) : null;

  Figure _figure(FigureId id) => Figure(
      id: id,
      drawing: const DrawingId(testDrawing),
      box: PixelBox(x: 0, y: 0, width: 10, height: 10),
      defaultRole: DefaultRole.actor,
      createdAt: DateTime.utc(2026, 12, 20));

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  late StoriesDatabase db;
  late DriftStoryLibrary library;
  late DriftStageSetLibrary stageSets;
  late _Stage stage;
  late _Catalog catalog;

  setUp(() {
    db = StoriesDatabase(NativeDatabase.memory());
    library = DriftStoryLibrary(db, closeDatabase: false);
    // The sample stories' port (the home's cast check) is built on the stage set library too.
    stageSets = DriftStageSetLibrary(
        db, () async => Directory.systemTemp.createTemp('sample_home_test'),
        closeDatabase: false);
    stage = _Stage();
    catalog = _Catalog({testFox});
  });
  tearDown(() async {
    await library.close();
    await stageSets.close();
    await db.close();
  });

  Future<void> pumpHome(WidgetTester tester, Size size,
      {Locale? locale}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    if (locale != null) {
      tester.platformDispatcher.localesTestValue = [locale];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    }
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    final manifest = testPack(secondStory: true)['manifest.json']!;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        ...stageSoundOverrides(),
        storyLibraryProvider.overrideWithValue(library),
        stageSetLibraryProvider.overrideWithValue(stageSets),
        storyStageProvider.overrideWithValue(stage),
        figureCatalogProvider.overrideWithValue(catalog),
      ],
      child: DefaultAssetBundle(
          bundle: _Bundle(manifest), child: const KritzelTheaterApp()),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> saveSample(WidgetTester tester, String id, String language) =>
      tester.runAsync(() => library.save(testSampleStory(id, language)));

  for (final (size, label) in const [
    (Size(390, 844), 'phone portrait'),
    (Size(844, 390), 'phone landscape'),
    (Size(820, 1180), 'tablet portrait'),
    (Size(1366, 1024), 'tablet landscape'),
  ]) {
    testWidgets(
        'plays the installed sample story in the app language on a $label',
        (tester) async {
      await saveSample(tester, testStory, 'de');
      await saveSample(tester, testSecondStory, 'en');
      await pumpHome(tester, size, locale: const Locale('de'));
      // At the bottom of the home (plan one-tap-story): scrolled to on a phone.
      await tester.ensureVisible(find.byKey(const ValueKey('playSampleShow')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('playSampleShow')));
      await pumpUntilRealIo(tester, () => stage.played.isNotEmpty,
          what: 'the sample story');
      expect(stage.played, [const StoryId(testStory)]);
      expect(find.byType(TheaterScreen), findsNothing);
    });
  }

  testWidgets('plays the English sample story for an English device',
      (tester) async {
    await saveSample(tester, testStory, 'de');
    await saveSample(tester, testSecondStory, 'en');
    await pumpHome(tester, const Size(390, 844), locale: const Locale('en'));
    // At the bottom of the home (plan one-tap-story): scrolled to on a phone.
    await tester.ensureVisible(find.byKey(const ValueKey('playSampleShow')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('playSampleShow')));
    await pumpUntilRealIo(tester, () => stage.played.isNotEmpty,
        what: 'the sample story');
    expect(stage.played, [const StoryId(testSecondStory)]);
  });

  testWidgets('plays the built-in show when the sample story was deleted',
      (tester) async {
    await pumpHome(tester, const Size(1366, 1024), locale: const Locale('de'));
    // At the bottom of the home (plan one-tap-story): scrolled to on a phone.
    await tester.ensureVisible(find.byKey(const ValueKey('playSampleShow')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('playSampleShow')));
    await pumpUntilRealIo(
        tester, () => find.byType(TheaterScreen).evaluate().isNotEmpty,
        what: 'the theater');
    expect(stage.played, isEmpty);
    await tester.pump(const Duration(milliseconds: 500));
    // The device voice isn't available in widget tests; close at once.
    await tester.tap(find.byKey(const ValueKey('close')));
    await tester.pumpAndSettle();
    // Let the voice's setup timeout (no engine in widget tests) run out.
    await tester.pump(const Duration(seconds: 11));
  });

  testWidgets('plays the built-in show when a sample figure was deleted',
      (tester) async {
    await saveSample(tester, testStory, 'de');
    catalog.ids.clear();
    await pumpHome(tester, const Size(390, 844), locale: const Locale('de'));
    // At the bottom of the home (plan one-tap-story): scrolled to on a phone.
    await tester.ensureVisible(find.byKey(const ValueKey('playSampleShow')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('playSampleShow')));
    await pumpUntilRealIo(
        tester, () => find.byType(TheaterScreen).evaluate().isNotEmpty,
        what: 'the theater');
    expect(stage.played, isEmpty);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const ValueKey('close')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 11));
  });

  test('the manifest of the test pack names a story per language', () {
    final json =
        jsonDecode(utf8.decode(testPack(secondStory: true)['manifest.json']!))
            as Map;
    expect(json['home'], {'de': testStory, 'en': testSecondStory});
  });
}
