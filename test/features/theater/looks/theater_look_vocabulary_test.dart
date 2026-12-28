// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/looks/looks.dart';

import '../stage/scene_looks_test.dart' show catalog;

/// The theater's looks as the writer's [LookVocabulary] (plan scene-looks, Decision 8): every
/// definition, with its labels in German and English and its writer hint.
void main() {
  test(
      'the vocabulary lists every definition once, with labels and a writer hint',
      () async {
    final vocabulary = TheaterLookVocabulary(() async => catalog);
    // Ids are unique within an axis (the season and the mood both have `none`).
    final listed = <String>{};
    var count = 0;
    for (final axis in LookAxis.values) {
      for (final entry in await vocabulary.entries(axis)) {
        expect(entry.axis, axis);
        count++;
        expect(listed.add('${axis.name}:${entry.id}'), isTrue,
            reason: '${entry.id} twice');
        expect(entry.labels['de'], isNotEmpty, reason: '${entry.id}');
        expect(entry.labels['en'], isNotEmpty, reason: '${entry.id}');
        expect(entry.writerHint, isNotEmpty, reason: '${entry.id}');
      }
    }
    // The effect definitions reach the writer through `effects()` (plan effects-round-2); a
    // definition marked `offered: false` would stay out (none since plan writer-lights).
    final looks = [
      for (final d in catalog.all)
        if (d.axis != DefinitionAxis.effect && d.offered) d
    ];
    expect(listed,
        containsAll(['time:goldenHour', 'time:dusk', 'time:pitchBlack']));
    expect(count, looks.length);
    expect({for (final key in listed) key.split(':').last},
        {for (final d in looks) d.id});
  });

  test('axes hold their definitions; variants name their stage effect',
      () async {
    final vocabulary = TheaterLookVocabulary(() async => catalog);
    Future<Set<String>> ids(LookAxis axis) async =>
        {for (final e in await vocabulary.entries(axis)) '${e.id}'};
    expect(await ids(LookAxis.weather),
        containsAll(['stormy', 'sunny', 'neutral']));
    expect(await ids(LookAxis.time),
        containsAll(['day', 'sunset', 'night', 'moonlitNight']));
    expect(await ids(LookAxis.season), containsAll(['autumn', 'winter']));
    expect(await ids(LookAxis.mood), contains('boring'));
    final variants = await vocabulary.entries(LookAxis.variant);
    final diagonal =
        variants.singleWhere((e) => e.id == const LookId('lightning.diagonal'));
    expect(diagonal.effectKind, 'thunder');
    final rainbow =
        variants.singleWhere((e) => e.id == const LookId('rainbow.bright'));
    expect(rainbow.effectKind, 'rainbow');
    expect(await vocabulary.entries(LookAxis.wash), isNotEmpty);
    expect(await vocabulary.entries(LookAxis.particles), isNotEmpty);
  });

  test('the vocabulary on the look catalog provider reads the shipped files',
      () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final entries = await TheaterLookVocabulary(
        () => container.read(lookCatalogProvider.future)).entries(
      LookAxis.weather,
    );
    expect(entries.map((e) => '${e.id}'), contains('stormy'));
  });
}
