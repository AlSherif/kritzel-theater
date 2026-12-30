// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'src/browser_page.dart';
import 'src/web_stage_app.dart';
import 'src/web_wiring.dart';

/// The web stage's composition root (plan web-stage-spike, ADR-0040): the theater's stage with
/// the web's own implementations of its ports (the browser page, its voices, the bundle's
/// pictures), and the player page. The only file that imports the browser.
void main() {
  runApp(ProviderScope(
    overrides: webStageOverrides(BrowserPage()),
    child: const WebStageApp(),
  ));
}
