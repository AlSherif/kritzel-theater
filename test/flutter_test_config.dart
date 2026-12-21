// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:kritzel_theater/features/audio/hints/hints.dart';

/// Runs before every test file under `test/` (Flutter's test configuration hook).
///
/// Spoken screen hints (plan screen-hints, Decision 8): every scope starts with a memory that has
/// heard every hint, so no widget test speaks a hint by itself; the hint tests override
/// `hintMemoryProvider` with a fresh memory and `hintVoiceProvider` with a fake voice.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  defaultHintMemory = InMemoryHintMemory.allHeard;
  await testMain();
}
