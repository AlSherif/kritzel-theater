// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/app_language.dart';
import 'app/editor_wiring.dart';
import 'app/stage_wiring.dart';
import 'app/usage_wiring.dart';
import 'features/audio/audio.dart';
import 'features/drawings/drawings.dart' show registerCutOutModelLicence;

/// Composition root entry point. The Riverpod container wraps the app, with the family's app
/// language read before the first frame, "where is this used" wired between the modules
/// ([usageOverrides]) and the theater wired as the stage `stories`' screens play on
/// ([stageOverrides]) and the story editor as the one `stories`' screens open
/// ([editorOverrides]); the own voices' credits go on the licences page, from the same voice
/// packs the app speaks with ([voicePacksProvider]), and the cut-out model's
/// ([registerCutOutModelLicence]). The rest of the wiring
/// (router) lives in [KritzelTheaterApp].
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final language = await AppLanguageStore().read();
  final container = ProviderContainer(overrides: [
    initialAppLanguageProvider.overrideWithValue(language),
    ...usageOverrides(),
    ...stageOverrides(),
    ...editorOverrides(),
  ]);
  registerVoiceLicences(container.read(voicePacksProvider));
  registerCutOutModelLicence();
  runApp(UncontrolledProviderScope(
    container: container,
    child: const KritzelTheaterApp(),
  ));
}
