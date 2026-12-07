// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/material.dart';

/// App shell and composition root: the only place that may wire all feature modules together
/// (router, home, settings hub, Riverpod overrides). See docs/architecture/architecture.md, section 5.
///
/// Empty for now: screens, routes and localized strings arrive with M0/M1 (see TASKS.md).
class KritzelTheaterApp extends StatelessWidget {
  const KritzelTheaterApp({super.key});

  @override
  Widget build(BuildContext context) => const MaterialApp(home: Scaffold());
}
