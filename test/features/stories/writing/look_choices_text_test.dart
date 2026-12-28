// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/domain/look_choices_text.dart';

import 'look_vocabulary_fixture.dart';

/// The looks in the writer's request (plan writer-looks, Decision 1; review G4): every id, the
/// writer hints while the text stays within the cap, the later hints left out past it.
void main() {
  late LookChoices shipped;
  setUpAll(() async => shipped = await shippedChoices());

  Iterable<LookEntry> all(LookChoices c) =>
      [for (final axis in LookAxis.values) ...c.entries(axis)];

  test('the shipped looks: every id, within the cap', () {
    final text = describeLookChoices(shipped);
    expect(text.length, lessThanOrEqualTo(lookChoicesCap));
    for (final e in all(shipped)) {
      final name = e.effectKind == 'glow' ? e.id.id.split('.').last : e.id.id;
      expect(text, contains(name), reason: name);
    }
    // The first axes keep their hints: the weathers and every time of day, in the day's order
    // (plan writer-lights), pitch black with its "only when".
    expect(text, contains('stormy (A storm'));
    final times =
        text.split('\n').firstWhere((l) => l.startsWith('Time of day'));
    expect([
      for (final item in times.substring('Time of day: '.length).split('.); '))
        if (item.contains(' (')) item.split(' (').first
    ], [
      'day',
      'dawn',
      'sunrise',
      'morning',
      'noon',
      'afternoon',
      'goldenHour',
      'sunset',
      'blueHour',
      'dusk',
      'night',
      'moonlitNight',
      'darkRoom',
      'pitchBlack',
    ]);
    expect(
        times,
        contains(
            'day (Plain daylight; a morning, afternoon or goldenHour often tells more.)'));
    expect(times, contains('noon (Sun overhead, short shadows.)'));
    expect(times,
        contains('pitchBlack (Total darkness, only when the story needs it'));
    expect(text, contains('Glow and light colours: '));
    expect(text, contains('Variants of thunder: lightning.diagonal'));
  });

  test('a doubled set keeps every id; only later hints are left out', () {
    final doubled = LookChoices({
      for (final axis in LookAxis.values)
        axis: [
          ...shipped.entries(axis),
          for (final e in shipped.entries(axis))
            LookEntry(LookId('${e.id.id}Two'), axis, e.labels, e.writerHint,
                effectKind: e.effectKind),
        ],
    });
    // A cap above the doubled ids' text (the shipped cap is below it: then only ids remain).
    const cap = 3000;
    final text = describeLookChoices(doubled, cap: cap);
    for (final e in all(doubled)) {
      final name = e.effectKind == 'glow' ? e.id.id.split('.').last : e.id.id;
      expect(text, contains(name), reason: name);
    }
    final ids = describeLookChoices(doubled, cap: 0);
    // Past the cap only ids are added: the text is the ids' text plus hints up to the cap.
    expect(ids.length, lessThan(cap));
    expect(text.length, lessThanOrEqualTo(cap));
    // With the shipped cap the ids remain, all of them, and no hint: the doubled ids alone
    // are past it since plan writer-lights (the cap never drops an id).
    final capped = describeLookChoices(doubled);
    expect(ids.length, greaterThan(lookChoicesCap));
    expect(capped, ids);
    for (final e in all(doubled)) {
      final name = e.effectKind == 'glow' ? e.id.id.split('.').last : e.id.id;
      expect(capped, contains(name), reason: name);
    }
    // The weathers come first and keep their hints; the variants come last and lose theirs.
    expect(text, contains('sunny (Bright'));
    expect(text, isNot(contains('lightning.forkedTwo (')));
  });

  test('no vocabulary, no text', () {
    expect(describeLookChoices(LookChoices.none), isEmpty);
  });
}
