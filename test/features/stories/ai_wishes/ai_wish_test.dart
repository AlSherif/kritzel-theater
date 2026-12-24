// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/ai_wishes/ai_wishes_model.dart';

void main() {
  group('wishOf', () {
    test('keeps an id-shaped word that no text holds', () {
      expect(wishOf(AiWishKind.weather, 'aurora', blocked: {'rain'}),
          const AiWish(AiWishKind.weather, 'aurora'));
      expect(wishOf(AiWishKind.variant, 'thunder.rolling', blocked: const {}),
          const AiWish(AiWishKind.variant, 'thunder.rolling'));
    });

    test('blocks a word of the texts, case-insensitively', () {
      final blocked = wordsOf(['Die Katze und der Hund.']);
      expect(wishOf(AiWishKind.transition, 'und', blocked: blocked),
          const AiWish(AiWishKind.transition, null));
      expect(wishOf(AiWishKind.weather, 'katze', blocked: blocked),
          const AiWish(AiWishKind.weather, null));
      expect(wishOf(AiWishKind.weather, 'kAtze', blocked: blocked),
          const AiWish(AiWishKind.weather, null));
    });

    test('blocks a dotted word one of whose parts is a text word', () {
      expect(
          wishOf(AiWishKind.variant, 'glow.mimi', blocked: wordsOf(['Mimi'])),
          const AiWish(AiWishKind.variant, null));
    });

    test('blocks a camel-case compound one of whose words is a text word', () {
      final blocked = wordsOf(['Lena schläft']);
      expect(wishOf(AiWishKind.weather, 'lenaNight', blocked: blocked),
          const AiWish(AiWishKind.weather, null));
      expect(wishOf(AiWishKind.variant, 'glow.softLena', blocked: blocked),
          const AiWish(AiWishKind.variant, null));
      expect(wishOf(AiWishKind.weather, 'auroraNight', blocked: blocked),
          const AiWish(AiWishKind.weather, 'auroraNight'));
    });

    test('keeps only the kind of a word not shaped like an id', () {
      for (final word in [
        'Kiste',
        'Zimmer',
        'two words',
        'ä',
        '',
        '1st',
        'a' * 33,
        'a.b.c',
      ]) {
        expect(wishOf(AiWishKind.transition, word, blocked: const {}),
            const AiWish(AiWishKind.transition, null),
            reason: word);
      }
      expect(wishOf(AiWishKind.effect, null, blocked: const {}),
          const AiWish(AiWishKind.effect, null));
    });
  });

  test('wordsOf splits on everything but letters and digits', () {
    expect(wordsOf(['Das Kätzchen, im Zimmer!', 'Zwei-3 "und"']),
        {'das', 'kätzchen', 'im', 'zimmer', 'zwei', '3', 'und'});
    expect(wordsOf(const []), isEmpty);
  });

  test('AiWishes sorts by count, then kind, then word, named first', () {
    final wishes = AiWishes(const [
      AiWishCount(AiWishKind.weather, null, 2),
      AiWishCount(AiWishKind.action, 'jump', 1),
      AiWishCount(AiWishKind.weather, 'aurora', 2),
      AiWishCount(AiWishKind.weather, 'fog', 5),
      AiWishCount(AiWishKind.effect, null, 2),
    ]);
    expect(wishes.rows, const [
      AiWishCount(AiWishKind.weather, 'fog', 5),
      AiWishCount(AiWishKind.effect, null, 2),
      AiWishCount(AiWishKind.weather, 'aurora', 2),
      AiWishCount(AiWishKind.weather, null, 2),
      AiWishCount(AiWishKind.action, 'jump', 1),
    ]);
  });

  test('kinds are open', () {
    // effectTail since plan effects-round-2 (T10).
    expect(AiWishKind.known, hasLength(14));
    expect(AiWishKind.effectTail.isKnown, isTrue);
    expect(AiWishKind.weather.isKnown, isTrue);
    expect(const AiWishKind('sound').isKnown, isFalse);
  });

  test('AiWishLog.none records nothing', () async {
    await AiWishLog.none.record(const [AiWish(AiWishKind.weather, 'x')]);
    expect((await AiWishLog.none.read()).isEmpty, isTrue);
  });
}
