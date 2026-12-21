// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/widgets.dart' show Key, Widget;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/app.dart';
import 'package:kritzel_theater/app/app_overrides.dart';
import 'package:kritzel_theater/features/stories/stories.dart' show StoryStage;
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

/// Pumps [kritzelApp]; the caller waits for what it needs (no settle here: some screens speak
/// or animate on their own).
Future<void> pumpKritzelApp(WidgetTester tester,
        {List<Override> overrides = const [], StoryStage? stage, Key? key}) =>
    tester.pumpWidget(kritzelApp(overrides: overrides, stage: stage, key: key));

/// A container wired like [kritzelApp], for a test that reads providers outside the widget tree;
/// start the app on it with [pumpKritzelAppIn]. The caller disposes it.
ProviderContainer kritzelAppContainer({List<Override> overrides = const []}) =>
    ProviderContainer(overrides: [..._wiring(null), ...overrides]);

/// Pumps the app on [container] (made by [kritzelAppContainer]).
Future<void> pumpKritzelAppIn(
        WidgetTester tester, ProviderContainer container) =>
    tester.pumpWidget(UncontrolledProviderScope(
        container: container, child: const KritzelTheaterApp()));

List<Override> _wiring(StoryStage? stage) =>
    appOverrides(stage: stage ?? const TheaterStoryStage());
