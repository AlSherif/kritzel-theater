// SPDX-License-Identifier: AGPL-3.0-or-later

/// The model entry of the part `stage` of `theater`: the recorded lines' port [TheaterClips] of
/// `stage.dart`, without the stage's components and screens, for the domain code of the part
/// `performance` (plan module-model-entries). `scripts/check_boundaries.py` checks that it exports
/// only `domain/` files.
library;

export 'domain/theater_clips.dart' show TheaterClips;
