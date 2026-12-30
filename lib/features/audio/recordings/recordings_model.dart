// SPDX-License-Identifier: AGPL-3.0-or-later

/// The model entry of the part `recordings` of `audio`: a recording's id and the catalog port of
/// `recordings.dart`, without the record sheet, the Sounds tab, the store and the providers, for
/// the module's model entry `audio_model.dart` (plan module-model-entries).
/// `scripts/check_boundaries.py` checks that it exports only `domain/` files.
library;

export 'domain/recording.dart' show RecordingId;
export 'domain/recording_catalog.dart' show RecordingCatalog;
