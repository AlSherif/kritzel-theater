// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/services.dart' show DeviceOrientation, SystemChrome;
import 'package:flutter/widgets.dart' show Key, Widget;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/app.dart';
import 'package:kritzel_theater/app/app_overrides.dart';
import 'package:kritzel_theater/app/store_build.dart';
import 'package:kritzel_theater/app/store_wiring.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart'
    show figureCatalogProvider;
import 'package:kritzel_theater/features/stories/stories.dart'
    show StoryStage, storyLibraryProvider;
import 'package:kritzel_theater/features/theater/theater.dart'
    show TheaterStoryStage;

/// The one way an integration test starts the app (architecture review E5, plan
/// review-fixes-one-tap-story): always wired as `lib/main.dart` wires it, with `appOverrides()`
/// first (a held [stage] for a test that controls the voice) and the test's own [overrides]
/// after it. `test/architecture/integration_app_guard_test.dart` fails for a test that builds
/// `KritzelTheaterApp` any other way.
Widget kritzelApp(
        {List<Override> overrides = const [], StoryStage? stage, Key? key}) =>
    ProviderScope(
      key: key,
      overrides: [..._wiring(stage), ...overrides],
      child: const KritzelTheaterApp(),
    );

/// Pumps [kritzelApp], upright ([upright]); the caller waits for what it needs (no settle here:
/// some screens speak or animate on their own).
Future<void> pumpKritzelApp(WidgetTester tester,
    {List<Override> overrides = const [], StoryStage? stage, Key? key}) async {
  await upright(tester);
  await tester
      .pumpWidget(kritzelApp(overrides: overrides, stage: stage, key: key));
}

/// A container wired like [kritzelApp], for a test that reads providers outside the widget tree;
/// start the app on it with [pumpKritzelAppIn]. The caller disposes it.
ProviderContainer kritzelAppContainer({List<Override> overrides = const []}) =>
    ProviderContainer(overrides: [..._wiring(null), ...overrides]);

/// Pumps the app on [container] (made by [kritzelAppContainer]), upright ([upright]).
Future<void> pumpKritzelAppIn(
    WidgetTester tester, ProviderContainer container) async {
  await upright(tester);
  await tester.pumpWidget(UncontrolledProviderScope(
      container: container, child: const KritzelTheaterApp()));
}

/// Waits until the device's own databases have opened under the running app, for a test that ends
/// right after the start and doesn't bring libraries of its own. The test's end closes them; a
/// database closed while it still opens (a slow CI iPad, nightly run 52934459937) answers its
/// readers with an error, and one that waits outside the test's zone (a widget built in a frame
/// of the engine) can't catch it there: it fails the test after its end.
Future<void> librariesOpened(WidgetTester tester) async {
  final container = ProviderScope.containerOf(
      tester.element(find.byType(KritzelTheaterApp)),
      listen: false);
  await Future.wait([
    container.read(figureCatalogProvider).drawings(),
    container.read(storyLibraryProvider).stories(),
  ]).timeout(const Duration(seconds: 60));
}

/// Turns an iOS device that a theater left in landscape upright again, so every test starts as
/// the app was launched. The theater allows only landscape while it plays and all orientations
/// after it closes; Android then returns to its natural orientation, but an iOS simulator (no
/// motion) stays in landscape, where the start screen's lower buttons and the one-tap progress'
/// Stop are below the fold (nightly failures of `speaker_cues_test` and `one_tap_story_test`).
Future<void> upright(WidgetTester tester) async {
  if (defaultTargetPlatform != TargetPlatform.iOS) return;
  bool landscape() =>
      tester.view.physicalSize.width > tester.view.physicalSize.height;
  if (!landscape()) return;
  await SystemChrome.setPreferredOrientations(
      const [DeviceOrientation.portraitUp]);
  final clock = Stopwatch()..start();
  while (landscape() && clock.elapsed < const Duration(seconds: 5)) {
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await tester.pump();
  }
  // Back to the app's own setting: all orientations (it sets none).
  await SystemChrome.setPreferredOrientations(const []);
}

/// `lib/main.dart`'s wiring: the device tests run the store build (Android flavour `play`, plan
/// build-flavours; iOS has one build) with its store-only adapters.
List<Override> _wiring(StoryStage? stage) => appOverrides(
      storeBuild: StoreBuild.ofStoreEntry(defaultTargetPlatform),
      storeWiring: storeOverrides(),
      stage: stage ?? const TheaterStoryStage(),
    );
