// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:material_ui/material_ui.dart';

import 'src/browser_page.dart';
import 'src/web_stage_app.dart';
import 'src/web_wiring.dart';

/// The web stage's composition root (plan web-stage-spike, ADR-0040): the theater's stage with
/// the web's own implementations of its ports (the browser page, its voices, the bundle's
/// pictures), and the player page. The only file that imports the browser.
void main() {
  // The address's fragment is the player's own (`#story-<id>`, `#bench-<id>`, Decision 8):
  // Flutter's router must neither read it as a route nor rewrite it.
  setUrlStrategy(null);
  runApp(ProviderScope(
    overrides: webStageOverrides(BrowserPage()),
    child: const WebStageApp(),
  ));
}
