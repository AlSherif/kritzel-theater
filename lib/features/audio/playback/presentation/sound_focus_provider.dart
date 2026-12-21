// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/sound_focus.dart';

/// The app's one [SoundFocus]: hints, dictation, the record sheet and the theater's shows claim
/// it (plan screen-hints, Decision 3).
final soundFocusProvider = Provider<SoundFocus>((ref) => SoundFocus());
