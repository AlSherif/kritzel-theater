// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';

/// Composition root entry point. The Riverpod scope wraps the app;
/// the rest of the wiring (router, overrides) lives in [KritzelTheaterApp].
void main() => runApp(const ProviderScope(child: KritzelTheaterApp()));
