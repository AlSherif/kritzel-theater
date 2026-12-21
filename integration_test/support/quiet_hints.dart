// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/audio/hints/hints.dart';

/// Keeps the spoken screen hints quiet in an integration test (plan screen-hints, Decision 8):
/// every scope the test starts gets a memory that has heard every hint, so no hint speaks by
/// itself or holds the sound focus while the test taps through the app. Call it at the start of
/// the test file's `main`; `screen_hints_test.dart` overrides the memory itself.
void quietHints() => defaultHintMemory = InMemoryHintMemory.allHeard;
