// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import '../features/ai_access/ai_access.dart' show startAiAccess;
import '../features/audio/audio.dart';
import '../features/drawings/drawings.dart' show registerCutOutModelLicence;
import '../features/themes/themes.dart'
    show
        initialLookChoiceProvider,
        lookChoiceStoreProvider,
        registerThemeLicences;
import 'app.dart';
import 'app_language.dart';
import 'app_overrides.dart';
import 'sample_install.dart';
import 'store_build.dart';

/// Starts the app as [storeBuild], the one start both entry points share (plan build-flavours):
/// `lib/main.dart` (Play and App Store, passing its [storeWiring]) and `lib/main_fdroid.dart`
/// (F-Droid, none). The Riverpod container wraps the app, with the family's app language and
/// look read before the first frame and the ports between the modules wired ([appOverrides]: "where is this
/// used", the theater as the stage `stories`' screens play on, the story editor as the one they
/// open, the store-only adapters for a store build); the own voices' credits go on the licences
/// page, from the same voice packs the app speaks with ([voicePacksProvider]), and the cut-out
/// model's ([registerCutOutModelLicence]) and the look's fonts' ([registerThemeLicences]). After the first frame the sample pack's new samples are
/// installed ([runSampleInstall], plan sample-stories). The rest of the wiring (router) lives in
/// [KritzelTheaterApp].
Future<void> runKritzelTheater(StoreBuild storeBuild,
    {List<Override> storeWiring = const []}) async {
  WidgetsFlutterBinding.ensureInitialized();
  final language = await AppLanguageStore().read();
  final overrides =
      appOverrides(storeBuild: storeBuild, storeWiring: storeWiring);
  // the family's look, read before the first frame like the language (plan theme-components);
  // the store's read never fails: anything missing or unreadable is its default
  final probe = ProviderContainer(overrides: overrides);
  final look = await probe.read(lookChoiceStoreProvider).read();
  probe.dispose();
  final container = ProviderContainer(overrides: [
    initialAppLanguageProvider.overrideWithValue(language),
    initialLookChoiceProvider.overrideWithValue(look),
    ...overrides,
  ]);
  registerVoiceLicences(container.read(voicePacksProvider));
  registerCutOutModelLicence();
  registerThemeLicences();
  runApp(UncontrolledProviderScope(
    container: container,
    child: const KritzelTheaterApp(),
  ));
  // The sample pack's new samples, after the first frame: never blocks the start. The managed AI
  // way's start-up too (plan subscription: store purchases the key service hasn't confirmed yet).
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(runSampleInstall(container));
    unawaited(startAiAccess(container));
  });
}
