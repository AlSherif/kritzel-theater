// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/audio/recordings/domain/recording.dart';
import 'package:kritzel_theater/features/audio/recordings/domain/sound_fields.dart';
import 'package:kritzel_theater/features/resources/resources.dart';

void main() {
  Recording recording(String id, String name,
          {String? description,
          String? transcript,
          List<String> tags = const [],
          RecordingKind kind = RecordingKind.line,
          int seconds = 3,
          int day = 1,
          ResourceOrigin origin = ResourceOrigin.madeHere}) =>
      Recording(
        id: RecordingId(id),
        name: name,
        description: description,
        transcript: transcript,
        tags: tags,
        kind: kind,
        duration: Duration(seconds: seconds),
        origin: origin,
        createdAt: DateTime.utc(2026, 12, day),
      );
  ResourceUse story(String id, [String? title]) =>
      ResourceUse(ResourceRef(ResourceKind.story, id), title);

  final hello = SoundListing(
    recording('hello', 'Hallo Oma',
        description: 'Mia says hello',
        transcript: 'Hallo, liebe Oma!',
        tags: ['Family'],
        day: 3),
    uses: [story('b', 'Bedtime'), story('a', 'Adventure')],
  );
  final roar = SoundListing(
    recording('roar', 'Roar', kind: RecordingKind.sound, seconds: 12, day: 2),
    uses: [story('a', 'Adventure')],
  );
  final song = SoundListing(recording('song', 'A long song',
      seconds: 40, day: 1, origin: ResourceOrigin.imported));
  final rows = [hello, roar, song];
  final fields =
      soundFields(storyTitles: const {'a': 'Adventure', 'b': 'Bedtime'});

  List<String> found(ResourceQuery query) => [
        for (final group in applyQuery(rows, fields, query))
          for (final row in group.items) row.recording.id.value,
      ];
  List<String> chosen(String group, String option) =>
      found(const ResourceQuery().toggled(group, option));

  test('the search reads the name, the description, the words and the tags',
      () {
    List<String> search(String text, String target) =>
        found(ResourceQuery(text: text, targets: {target}));
    expect(search('oma', SoundFind.name), ['hello']);
    expect(search('mia', SoundFind.name), isEmpty);
    expect(search('mia', SoundFind.description), ['hello']);
    expect(search('liebe', SoundFind.words), ['hello']);
    expect(search('family', SoundFind.tags), ['hello']);
  });

  test('every filter narrows to its recordings', () {
    expect(chosen(SoundFind.kind, RecordingKind.sound.name), ['roar']);
    expect(chosen(SoundFind.kind, RecordingKind.line.name), ['hello', 'song']);
    expect(chosen(SoundFind.tags, tagKey('Family')), ['hello']);
    expect(chosen(SoundFind.used, SoundFind.no), ['song']);
    expect(chosen(SoundFind.length, SoundFind.short), ['hello']);
    expect(chosen(SoundFind.length, SoundFind.medium), ['roar']);
    expect(chosen(SoundFind.length, SoundFind.long), ['song']);
    expect(chosen(SoundFind.origin, SoundFind.other), ['song']);
    expect(chosen(SoundFind.origin, SoundFind.own), ['hello', 'roar']);
  });

  test('sorted by date (newest first), name, length and use', () {
    expect(found(const ResourceQuery()), ['hello', 'roar', 'song']);
    expect(found(const ResourceQuery(sort: SoundFind.name)),
        ['song', 'hello', 'roar']);
    expect(found(const ResourceQuery(sort: SoundFind.longest)),
        ['song', 'roar', 'hello']);
    expect(found(const ResourceQuery(sort: SoundFind.mostUsed)),
        ['hello', 'roar', 'song']);
  });

  test('grouped by story and by kind', () {
    List<String> grouped(String group) => [
          for (final g in applyQuery(rows, fields, ResourceQuery(group: group)))
            '${g.key}: ${[
              for (final row in g.items) row.recording.id.value
            ].join(' ')}',
        ];
    expect(grouped(SoundFind.byStory),
        ['a: hello roar', 'b: hello', 'null: song']);
    expect(grouped(SoundFind.byKind), ['line: hello song', 'sound: roar']);
  });
}
