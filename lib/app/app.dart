// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../core/l10n/app_localizations.dart';

/// App shell and composition root: the only place that may wire all feature modules together
/// (router, home, settings hub, Riverpod overrides). See docs/architecture/architecture.md, section 5.
///
/// For now a start screen only; routes and feature screens arrive with M1 (see TASKS.md).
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
          ],
        ),
      ),
    );
  }
}
