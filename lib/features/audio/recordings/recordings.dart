// SPDX-License-Identifier: AGPL-3.0-or-later

/// Part `recordings` of `audio` (plan record-in-place, ADR-0019): the family's recordings in
/// `audio.sqlite` and `<app documents>/audio/` (AAC in `.m4a`, mono; name, tags, trim points),
/// read through [RecordingCatalog]; the record sheet ([showRecordSheet]: record, listen, record
/// again, trim, delete) over the [Recorder] port; the library's Sounds tab ([SoundsTab]). Uses the
/// part `playback` to listen. See docs/modules/audio.md, "Recordings (part)".
library;

export 'domain/recorder.dart' show Recorder, RecorderFailure, RecorderProblem;
export 'domain/recording.dart'
    show Recording, RecordingId, RecordingKind, RecordingLimits;
export 'domain/recording_catalog.dart' show RecordingCatalog;
export 'domain/recording_tidier.dart' show RecordingTidier;
export 'presentation/record_sheet.dart'
    show
        RecordSheet,
        RecordSheetResult,
        RecordingKept,
        RecordingRemoved,
        recordingNameFor,
        showRecordSheet;
export 'presentation/recording_providers.dart'
    show
        recorderProvider,
        recordingCatalogProvider,
        recordingPlaybackProvider,
        recordingTidierProvider,
        recordingUsageProvider;
export 'presentation/sounds_tab.dart' show SoundsTab, soundsFindProvider;
