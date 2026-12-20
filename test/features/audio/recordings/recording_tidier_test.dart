// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/audio/audio.dart';
import 'package:kritzel_theater/features/resources/resources.dart';

import '../../../support/fake_usage.dart';
import 'recording_fakes.dart';

/// Can't answer for recording "unknown".
final class _Usage implements ResourceUsage {
  _Usage(this._uses);

  final FakeUsage _uses;

  @override
  Stream<void> get changes => _uses.changes;

  @override
  Future<List<ResourceUse>> usesOf(ResourceRef resource) =>
      resource.id == 'unknown'
          ? Future.error(StateError('no answer'))
          : _uses.usesOf(resource);

  @override
  Future<Map<ResourceRef, List<ResourceUse>>> allUses(ResourceKind kind) =>
      _uses.allUses(kind);
}

void main() {
  test('deletes only what nothing uses; unknown users keep a recording',
      () async {
    final library = FakeRecordingLibrary()
      ..seed('used')
      ..seed('unused')
      ..seed('unknown')
      ..seed('untouched');
    final usage = _Usage(FakeUsage({
      const ResourceRef(ResourceKind.recording, 'used'): [
        const ResourceUse(ResourceRef(ResourceKind.story, 's1'), 'Story'),
      ],
    }));
    await RecordingTidier(library, usage).deleteUnused(const [
      RecordingId('used'),
      RecordingId('unused'),
      RecordingId('unused'),
      RecordingId('unknown'),
      RecordingId('gone'),
    ]);
    expect(library.recordingsById.keys.map((id) => id.value).toSet(),
        {'used', 'unknown', 'untouched'});
  });
}
