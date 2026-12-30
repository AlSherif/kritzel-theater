// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_web_stage/src/voice_choice.dart';

BrowserVoiceInfo voice(String name, String lang,
        {String? uri, bool local = true, bool isDefault = false}) =>
    BrowserVoiceInfo(
        name: name,
        uri: uri ?? 'uri:$name',
        lang: lang,
        local: local,
        isDefault: isDefault);

void main() {
  test('Premium before Enhanced before the default before any other', () {
    final voices = [
      voice('Petra', 'de-DE'),
      voice('Anna', 'de-DE', isDefault: true),
      voice('Anna', 'de-DE', uri: 'com.apple.voice.enhanced.de-DE.Anna'),
      voice('Markus (Premium)', 'de-DE'),
      voice('Samantha', 'en-US'),
    ];
    expect([
      for (final v in voicesFor(voices, 'de-DE')) v.uri
    ], [
      'uri:Markus (Premium)',
      'com.apple.voice.enhanced.de-DE.Anna',
      'uri:Anna',
      'uri:Petra',
    ]);
    expect(chooseVoice(voices, 'de-DE')!.name, 'Markus (Premium)');
    expect(chooseVoice(voices, 'en')!.name, 'Samantha');
  });

  test('never a network voice, even a better one', () {
    final voices = [
      voice('Google Deutsch', 'de-DE', local: false, isDefault: true),
      voice('Google Deutsch (Premium)', 'de-DE', local: false),
      voice('Anna', 'de-DE'),
    ];
    expect([for (final v in voicesFor(voices, 'de')) v.name], ['Anna']);
    expect(chooseVoice(voices, 'de-DE')!.name, 'Anna');
    // A picked network voice is not taken either.
    expect(chooseVoice(voices, 'de-DE', picked: 'uri:Google Deutsch')!.name,
        'Anna');
    expect(
        chooseVoice(
            [voice('Google US English', 'en-US', local: false)], 'en-US'),
        isNull);
  });

  test('the picked voice of the language wins; the exact region before another',
      () {
    final voices = [
      voice('Daniel', 'en-GB'),
      voice('Samantha', 'en-US'),
      voice('Karen', 'en_AU'),
    ];
    expect(chooseVoice(voices, 'en-US')!.name, 'Samantha');
    expect(chooseVoice(voices, 'en-US', picked: 'uri:Karen')!.name, 'Karen');
    // A picked voice of another language is ignored.
    expect(chooseVoice(voices, 'en-US', picked: 'uri:Anna')!.name, 'Samantha');
  });

  test('a novelty voice only when nothing else speaks the language', () {
    final voices = [voice('Bells', 'en-US'), voice('Fred', 'en-US')];
    expect(chooseVoice(voices, 'en-US')!.name, 'Fred');
    expect(chooseVoice([voice('Bells', 'en-US')], 'en-US')!.name, 'Bells');
    expect(chooseVoice(voices, 'de-DE'), isNull);
  });
}
