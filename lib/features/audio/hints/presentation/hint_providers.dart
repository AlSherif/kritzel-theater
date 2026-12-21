// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../playback/playback.dart';
import '../data/prefs_hint_memory.dart';
import '../domain/hint_memory.dart';
import '../domain/screen_hints_use_case.dart';
import 'hint_voice.dart';

/// Makes the memory a scope starts with when nothing overrides [hintMemoryProvider]: this
/// device's store. The tests' configuration (`test/flutter_test_config.dart`) sets one that has
/// heard every hint, so no widget test speaks unasked (plan screen-hints, Decision 8).
@visibleForTesting
HintMemory Function() defaultHintMemory = PrefsHintMemory.new;

/// Whether hints play by themselves and which were heard on this device.
final hintMemoryProvider = Provider<HintMemory>((ref) => defaultHintMemory());

/// The app's screen hints: one hint at a time, in the narrator's voice, under the sound focus.
final screenHintsProvider = Provider<ScreenHints>((ref) => ScreenHints(
      memory: ref.watch(hintMemoryProvider),
      focus: ref.watch(soundFocusProvider),
      voice: ref.watch(hintVoiceProvider),
    ));
