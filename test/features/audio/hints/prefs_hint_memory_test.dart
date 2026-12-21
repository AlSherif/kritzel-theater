// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/audio/hints/data/prefs_hint_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('on by default; heard ids are kept, unknown ones included', () async {
    SharedPreferences.setMockInitialValues({
      PrefsHintMemory.heardKey: ['a.newer.app.screen'],
    });
    final memory = PrefsHintMemory();
    expect(await memory.hintsOn(), isTrue);
    expect(await memory.heard('home'), isFalse);

    await memory.markHeard('home');
    await memory.markHeard('home');
    expect(await memory.heard('home'), isTrue);
    final store = await SharedPreferences.getInstance();
    expect(store.getStringList(PrefsHintMemory.heardKey),
        ['a.newer.app.screen', 'home']);

    await memory.setHintsOn(false);
    expect(await memory.hintsOn(), isFalse);
    await memory.setHintsOn(true);
    expect(store.containsKey(PrefsHintMemory.onKey), isFalse);

    await memory.forgetAll();
    expect(await memory.heard('home'), isFalse);
  });

  test('an unavailable store: off and heard, nothing plays by itself',
      () async {
    final memory = PrefsHintMemory(() => Future.error(StateError('no store')));
    expect(await memory.hintsOn(), isFalse);
    expect(await memory.heard('home'), isTrue);
    expect(memory.markHeard('home'), throwsStateError);
  });
}
