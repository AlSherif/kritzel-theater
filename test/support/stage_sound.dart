// SPDX-License-Identifier: AGPL-3.0-or-later

/// The stage's sound port (`StageSound`, ADR-0040) wired as the app wires it, for a test that
/// builds a `TheaterScreen` in its own `ProviderScope` or `ProviderContainer`: `audio`'s voice of
/// a show, its sound focus and its device player. A test's own overrides of `deviceVoiceProvider`
/// or `soundFocusProvider` still apply, since the wiring reads them. Integration tests that start
/// the app through `integration_test/support/start_app.dart` get it from `appOverrides()`.
library;

export 'package:kritzel_theater/app/stage_wiring.dart' show stageSoundOverrides;
