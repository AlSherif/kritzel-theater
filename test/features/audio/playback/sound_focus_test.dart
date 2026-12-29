// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/audio/playback/playback.dart';

void main() {
  test('the last claim holds the focus and the change is told at once', () {
    final focus = SoundFocus();
    final seen = <SoundUse?>[];
    focus.changes.listen((claim) => seen.add(claim?.use));
    expect(focus.holder, isNull);

    final hint = focus.claim(SoundUse.hint);
    expect(focus.holder, same(hint));
    expect(hint.held, isTrue);

    final dictation = focus.claim(SoundUse.dictation);
    expect(hint.held, isFalse);
    expect(dictation.held, isTrue);
    expect(seen, [SoundUse.hint, SoundUse.dictation]);

    // An old claim's release changes nothing.
    hint.release();
    expect(focus.holder, same(dictation));
    expect(seen, [SoundUse.hint, SoundUse.dictation]);

    dictation.release();
    expect(focus.holder, isNull);
    expect(seen, [SoundUse.hint, SoundUse.dictation, null]);
    // Releasing twice is harmless.
    dictation.release();
    expect(seen.length, 3);
  });

  test('the focus is free only while nobody holds it', () {
    final focus = SoundFocus();
    expect(focus.isFree, isTrue);
    final show = focus.claim(SoundUse.show);
    expect(focus.isFree, isFalse);
    final hint = focus.claim(SoundUse.hint);
    show.release();
    expect(focus.isFree, isFalse, reason: 'the hint took it over');
    hint.release();
    expect(focus.isFree, isTrue);
  });
}
