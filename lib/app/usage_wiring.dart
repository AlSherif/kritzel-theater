// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/misc.dart' show Override;

import '../features/audio/audio.dart' show recordingUsageProvider;
import '../features/drawings/drawings.dart' show resourceUsageProvider;
import '../features/stories/stories.dart'
    show storiesResourceUsageProvider, storiesUsageOverrides;

/// Wires "where is this used" (plan story-store, Decision 4; ADR-0020): `stories` answers for
/// its stories and stage sets ([storiesResourceUsageProvider]); its own stage sets part, the
/// `drawings` module and `audio`'s recordings (plan record-in-place) ask the same instance through
/// their usage providers. Applied by
/// `lib/main.dart`'s scope and by the integration tests that need the real answer.
List<Override> usageOverrides() => [
      ...storiesUsageOverrides(),
      resourceUsageProvider
          .overrideWith((ref) => ref.watch(storiesResourceUsageProvider)),
      recordingUsageProvider
          .overrideWith((ref) => ref.watch(storiesResourceUsageProvider)),
    ];
