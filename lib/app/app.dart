// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../core/l10n/app_localizations.dart';
import '../features/story_script/story_script.dart';
import '../features/theater/theater.dart';
import 'demo/demo_images.dart';
import 'demo/sample_show.dart';

/// App shell and composition root: the only place that may wire all feature modules together
/// (router, home, settings hub, Riverpod overrides). See docs/architecture/architecture.md, section 5.
///
/// For now a start screen that plays the sample show; the router and the story library arrive
/// later (see TASKS.md).
class KritzelTheaterApp extends StatelessWidget {
  const KritzelTheaterApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const _StartScreen(),
    );
  }
}

class _StartScreen extends StatelessWidget {
  const _StartScreen();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.appTitle, style: textTheme.displaySmall),
            const SizedBox(height: 8),
            Text(l10n.homeTagline, style: textTheme.titleMedium),
            const SizedBox(height: 40),
            FilledButton.icon(
              key: const ValueKey('playSampleShow'),
              onPressed: () => _playSampleShow(context),
              icon: const Icon(Icons.theaters, size: 36),
              label: Text(l10n.playSampleShow),
              style: FilledButton.styleFrom(
                minimumSize: const Size(280, 72),
                padding: const EdgeInsets.symmetric(horizontal: 28),
                textStyle: textTheme.titleLarge,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Validates the sample show in the app's language and opens the theater with it.
void _playSampleShow(BuildContext context) {
  final languageCode = Localizations.localeOf(context).languageCode;
  switch (validateScript(sampleShow(languageCode))) {
    case ValidScript script:
      Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => TheaterScreen(
          script: script,
          language: sampleShowVoiceLanguage(languageCode),
          images: const DemoImages(),
        ),
      ));
    case InvalidScript(:final issues):
      // The sample is fixed and covered by tests; this only guards against a broken edit.
      throw StateError('The sample show is invalid: $issues');
  }
}
