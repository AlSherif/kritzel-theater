// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/app_language.dart';
import 'app/app_overrides.dart';
import 'app/sample_install.dart';
import 'features/audio/audio.dart';
import 'features/drawings/drawings.dart' show registerCutOutModelLicence;

/// Composition root entry point. The Riverpod container wraps the app, with the family's app
/// language read before the first frame and the ports between the modules wired
/// ([appOverrides]: "where is this used", the theater as the stage `stories`' screens play on,
/// the story editor as the one they open); the own voices' credits go on the licences page, from the same voice
/// packs the app speaks with ([voicePacksProvider]), and the cut-out model's
/// ([registerCutOutModelLicence]). After the first frame the sample pack's new samples are
/// installed ([runSampleInstall], plan sample-stories). The rest of the wiring
/// (router) lives in [KritzelTheaterApp].
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final language = await AppLanguageStore().read();
  final container = ProviderContainer(overrides: [
    initialAppLanguageProvider.overrideWithValue(language),
    ...appOverrides(),
  ]);
  registerVoiceLicences(container.read(voicePacksProvider));
  registerCutOutModelLicence();
  runApp(UncontrolledProviderScope(
    container: container,
    child: const KritzelTheaterApp(),
  ));
  // The sample pack's new samples, after the first frame: never blocks the start.
  WidgetsBinding.instance
      .addPostFrameCallback((_) => unawaited(runSampleInstall(container)));
}
