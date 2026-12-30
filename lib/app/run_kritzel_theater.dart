// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import '../features/ai_access/ai_access.dart' show startAiAccess;
import '../features/audio/audio.dart';
import '../features/drawings/drawings.dart'
    show
        newSinceProvider,
        registerCutOutModelLicence,
        registerImageCheckModelLicence;
import '../features/themes/themes.dart' show registerThemeLicences;
import 'app.dart';
import 'app_language.dart';
import 'app_overrides.dart';
import 'look_start.dart';
import 'sample_install.dart';
import 'store_build.dart';

/// Starts the app as [storeBuild], the one start both entry points share (plan build-flavours):
/// `lib/main.dart` (Play and App Store, passing its [storeWiring]) and `lib/main_fdroid.dart`
/// (F-Droid, none). The Riverpod container wraps the app, with the family's app language and
/// look (with the first-start question for a new install, `look_start.dart`) read before the first frame and the ports between the modules wired ([appOverrides]: "where is this
/// used", the theater as the stage `stories`' screens play on, the story editor as the one they
/// open, the store-only adapters for a store build); the own voices' credits go on the licences
/// page, from the same voice packs the app speaks with ([voicePacksProvider]), and the cut-out
/// model's ([registerCutOutModelLicence]), the image check model's
/// ([registerImageCheckModelLicence]) and the look's fonts' ([registerThemeLicences]). After the first frame the sample pack's new samples are
/// installed ([runSampleInstall], plan sample-stories). The rest of the wiring (router) lives in
/// [KritzelTheaterApp].
Future<void> runKritzelTheater(StoreBuild storeBuild,
    {List<Override> storeWiring = const []}) async {
  WidgetsFlutterBinding.ensureInitialized();
  final language = await AppLanguageStore().read();
  final overrides =
      appOverrides(storeBuild: storeBuild, storeWiring: storeWiring);
  // the family's look and what the app remembers about choosing it, read before the first
  // frame like the language (plans theme-components and look-setting)
  final container = ProviderContainer(overrides: [
    initialAppLanguageProvider.overrideWithValue(language),
    ...await lookStartOverrides(overrides),
    ...overrides,
  ]);
  // a new install is asked "Who is the app for?" before its start screen; an update is not
  await settleLookFirstStart(container);
  registerVoiceLicences(container.read(voicePacksProvider));
  registerCutOutModelLicence();
  registerImageCheckModelLicence();
  registerThemeLicences();
  runApp(UncontrolledProviderScope(
    container: container,
    child: const KritzelTheaterApp(),
  ));
  // The sample pack's new samples, after the first frame: never blocks the start. The managed AI
  // way's start-up too (plan subscription: store purchases the key service hasn't confirmed yet).
  WidgetsBinding.instance.addPostFrameCallback((_) {
    // The "New" marks count from here (plan item-pages-and-links, Decision 8); the samples
    // installed now are not new.
    container
      ..read(newSinceProvider)
      ..read(newSoundsSinceProvider);
    unawaited(runSampleInstall(container).whenComplete(() {
      container.read(newSinceProvider.notifier).restart();
      container.read(newSoundsSinceProvider.notifier).restart();
    }));
    unawaited(startAiAccess(container));
  });
}
