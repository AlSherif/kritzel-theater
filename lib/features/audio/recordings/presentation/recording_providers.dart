// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/resources/resources.dart';

import '../../playback/playback.dart';
import '../data/audio_database.dart';
import '../data/drift_recording_library.dart';
import '../data/record_recorder.dart';
import '../domain/recorder.dart';
import '../domain/recording_catalog.dart';
import '../domain/recording_tidier.dart';

/// `audio.sqlite` on this device, opened once; closed with the scope.
final audioDatabaseProvider = Provider<AudioDatabase>((ref) {
  final db = AudioDatabase.onDevice();
  ref.onDispose(db.close);
  return db;
});

/// The family's recordings on this device (`audio.sqlite` and `<app documents>/audio/`). Tests
/// override it (a library on an in-memory database and a temporary folder).
final recordingLibraryProvider = Provider<RecordingLibrary>((ref) {
  final library =
      DriftRecordingLibrary.onDevice(ref.watch(audioDatabaseProvider));
  ref.onDispose(library.close);
  return library;
});

/// What other modules read of the recordings (the theater's recorded lines, the editor): the
/// library behind the narrow [RecordingCatalog].
final recordingCatalogProvider =
    Provider<RecordingCatalog>((ref) => ref.watch(recordingLibraryProvider));

/// Makes the microphone recorder of this device, one per record sheet (the sheet disposes it).
/// Tests override it with a fake.
final recorderProvider =
    Provider<Recorder Function()>((ref) => RecordRecorder.new);

/// Makes the player the record sheet and the Sounds tab listen with, one per screen (they stop
/// it when they close; a [DevicePlayback] is disposed). Tests override it with a fake.
final recordingPlaybackProvider =
    Provider<AudioPlayback Function()>((ref) => DevicePlayback.new);

/// Who uses a recording (ADR-0020): unwired, nothing is used; the composition root wires the
/// stories' answer (`lib/app/usage_wiring.dart`).
final recordingUsageProvider =
    Provider<ResourceUsage>((ref) => const _UnwiredUsage());

/// Unwired, "where is this used" can't be answered: the Sounds tab names no users and the
/// tidier keeps every recording (an empty answer would let it delete used ones).
final class _UnwiredUsage implements ResourceUsage {
  const _UnwiredUsage();

  @override
  Stream<void> get changes => const Stream.empty();

  @override
  Future<List<ResourceUse>> usesOf(ResourceRef resource) =>
      Future.error(StateError('recordingUsageProvider not wired'));

  @override
  Future<Map<ResourceRef, List<ResourceUse>>> allUses(ResourceKind kind) =>
      Future.error(StateError('recordingUsageProvider not wired'));
}

/// Deletes the recordings an editor made that nothing uses (the story editor, after saving or
/// leaving).
final recordingTidierProvider = Provider<RecordingTidier>((ref) =>
    RecordingTidier(ref.watch(recordingLibraryProvider),
        ref.watch(recordingUsageProvider)));
