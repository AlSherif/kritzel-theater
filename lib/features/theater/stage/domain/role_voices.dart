// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/stories_model.dart'
    show CastMember, RoleId, Voice;

/// The voice each role speaks with in a show (owner, 2026-12-18: roles sound different with every
/// synthesized voice; recordings never change).
///
/// A role whose script voice is the standard (pitch and speed 1.0) gets a distinct default from a
/// fixed table, in cast order, so the same cast always sounds the same; a role with its own
/// script voice keeps it. The table holds six voices (the M4 cast cap); a seventh standard role
/// starts the table again. The narrator is not a cast member and keeps the standard voice.
/// Size-based defaults (deeper for large figures) wait for the placement scale (plan 4).
Map<RoleId, Voice> roleVoices(List<CastMember> cast) {
  var next = 0;
  return {
    for (final member in cast)
      member.id: _isStandard(member.voice)
          ? defaultRoleVoices[next++ % defaultRoleVoices.length]
          : member.voice,
  };
}

/// The defaults for roles with the standard voice, in cast order: clearly different pitches
/// (high and low alternating), with slightly varied speeds within 0.9–1.1.
const defaultRoleVoices = [
  Voice(pitch: 1.0, speed: 1.0),
  Voice(pitch: 1.2, speed: 1.05),
  Voice(pitch: 0.85, speed: 0.95),
  Voice(pitch: 1.3, speed: 1.1),
  Voice(pitch: 0.78, speed: 0.9),
  Voice(pitch: 1.1, speed: 1.0),
];

bool _isStandard(Voice voice) => voice.pitch == 1.0 && voice.speed == 1.0;
