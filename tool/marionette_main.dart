// SPDX-License-Identifier: AGPL-3.0-or-later

// Debug-only entry point for agent-driven usability reviews with Marionette MCP
// (docs/evaluations/usability-review.md). It lives outside lib/ so the
// Marionette binding never reaches release or F-Droid builds:
//
//   flutter run -t tool/marionette_main.dart -d <simulator>
//
// It wires the app exactly like lib/main.dart and only swaps in the
// Marionette binding first.

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/app/app.dart';
import 'package:marionette_flutter/marionette_flutter.dart';
import 'package:marionette_material/marionette_material.dart';

void main() {
  if (!kDebugMode) {
    throw StateError('tool/marionette_main.dart is for debug runs only.');
  }
  MarionetteBinding.ensureInitialized(
    const MarionetteConfiguration().withMaterialUi(),
  );
  runApp(const ProviderScope(child: KritzelTheaterApp()));
}
