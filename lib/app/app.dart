// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/l10n/app_localizations.dart';
import '../core/widgets/parent_gate.dart';
import '../features/drawings/drawings.dart';
import '../features/stories/stories.dart' show makeStageSetDrafts;
import '../features/story_script/story_script.dart';
import '../features/theater/theater.dart';
import 'app_language.dart';
import 'demo/demo_images.dart';
import 'demo/sample_show.dart';
import 'library_home_screen.dart';
import 'settings_screen.dart';

/// App shell and composition root: the only place that may wire all feature modules together
/// (home, settings hub, Riverpod overrides). See docs/architecture/architecture.md, section 5.
///
/// A start screen that plays the sample show, scans drawings, opens the library (tabs for
/// stories, figures, stage sets, images and sounds) and the settings hub (language, stage, voices, AI,
/// licences; behind the parent gate). The app's language follows [appLanguageProvider]. Planned:
/// a router (when deep links or many routes need it) and an about screen (M5).
class KritzelTheaterApp extends ConsumerWidget {
  const KritzelTheaterApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      locale: ref.watch(appLanguageProvider).locale,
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
    final style = FilledButton.styleFrom(
      minimumSize: const Size(280, 72),
      padding: const EdgeInsets.symmetric(horizontal: 28),
      textStyle: textTheme.titleLarge,
    );
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 80,
        backgroundColor: Colors.transparent,
        actions: [
          // Settings are for grown-ups: behind the parent gate.
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: IconButton.filledTonal(
              key: const ValueKey('settings'),
              onPressed: () => _openSettings(context),
              tooltip: l10n.settings,
              iconSize: 36,
              constraints: const BoxConstraints(minWidth: 64, minHeight: 64),
              icon: const Icon(Icons.settings),
            ),
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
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
                style: style,
              ),
              const SizedBox(height: 16),
              FilledButton.tonalIcon(
                key: const ValueKey('scanDrawing'),
                onPressed: () => _open(context,
                    const ScanScreen(onMakeStageSet: makeStageSetDrafts)),
                icon: const Icon(Icons.document_scanner, size: 36),
                label: Text(l10n.scanDrawing),
                style: style,
              ),
              const SizedBox(height: 16),
              FilledButton.tonalIcon(
                key: const ValueKey('library'),
                onPressed: () => _open(context, const LibraryHomeScreen()),
                icon: const Icon(Icons.collections, size: 36),
                label: Text(l10n.library),
                style: style,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

void _open(BuildContext context, Widget screen) {
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
}

/// Opens the settings hub once a grown-up passed the parent gate.
Future<void> _openSettings(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  if (await confirmByParent(context, action: l10n.parentGateSettings) &&
      context.mounted) {
    _open(context, const SettingsScreen());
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
