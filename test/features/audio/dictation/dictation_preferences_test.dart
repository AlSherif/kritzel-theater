// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/audio/dictation/data/dictation_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('the device service is not allowed by default', () async {
    expect(await DictationPreferences().allowDeviceService(), isFalse);
  });

  test('stores the parent\'s choice under the audio key and clears it',
      () async {
    final preferences = DictationPreferences();
    await preferences.setAllowDeviceService(true);
    expect(await DictationPreferences().allowDeviceService(), isTrue);
    final store = await SharedPreferences.getInstance();
    expect(store.getBool('audio.dictation.allowDeviceService'), isTrue);

    await preferences.setAllowDeviceService(false);
    expect(await DictationPreferences().allowDeviceService(), isFalse);
    expect(store.containsKey('audio.dictation.allowDeviceService'), isFalse);
  });

  test('an unavailable store reads as not allowed', () async {
    final preferences =
        DictationPreferences(() async => throw StateError('no store'));
    expect(await preferences.allowDeviceService(), isFalse);
  });
}
