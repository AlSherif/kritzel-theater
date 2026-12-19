// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/app_language.dart';
import 'app/usage_wiring.dart';
import 'features/theater/theater.dart';

/// Composition root entry point. The Riverpod scope wraps the app, with the family's app
/// language read before the first frame and "where is this used" wired between the modules
/// ([usageOverrides]); the own voices' credits go on the licences page. The rest of the wiring
/// (router) lives in [KritzelTheaterApp].
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerVoiceLicences();
  final language = await AppLanguageStore().read();
  runApp(ProviderScope(
    overrides: [
      initialAppLanguageProvider.overrideWithValue(language),
      ...usageOverrides(),
    ],
    child: const KritzelTheaterApp(),
  ));
}
