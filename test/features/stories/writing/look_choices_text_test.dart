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
      expect(text, contains(name), reason: '$name');
    }
    // The first axes keep their hints.
    expect(text, contains('stormy (A storm'));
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
    final text = describeLookChoices(doubled);
    for (final e in all(doubled)) {
      final name = e.effectKind == 'glow' ? e.id.id.split('.').last : e.id.id;
      expect(text, contains(name), reason: name);
    }
    final ids = describeLookChoices(doubled, cap: 0);
    // Past the cap only ids are added: the text is the ids' text plus hints up to the cap.
    expect(text.length, lessThanOrEqualTo(ids.length + lookChoicesCap));
    expect(
        text.length,
        lessThanOrEqualTo(
            lookChoicesCap > ids.length ? lookChoicesCap : ids.length));
    // The weathers come first and keep their hints; the variants come last and lose theirs.
    expect(text, contains('sunny (Bright'));
    expect(text, isNot(contains('lightning.forkedTwo (')));
  });

  test('no vocabulary, no text', () {
    expect(describeLookChoices(LookChoices.none), isEmpty);
  });
}
