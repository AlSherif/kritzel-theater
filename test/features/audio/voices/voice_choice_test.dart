// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/audio/voices/domain/spoken_line.dart';
import 'package:kritzel_theater/features/audio/voices/domain/voice_choice.dart';

VoiceOption voice(String id, String locale, VoiceQuality quality,
        {String? name,
        bool network = false,
        bool installed = true,
        bool character = false,
        bool personal = false}) =>
    VoiceOption(
      id: id,
      name: name ?? id,
      locale: locale,
      quality: quality,
      requiresNetwork: network,
      installed: installed,
      character: character,
      personal: personal,
    );

void main() {
  group('chooseVoice', () {
    test('takes the best quality for the exact locale', () {
      final options = [
        voice('Anna', 'de-DE', VoiceQuality.normal),
        voice('Petra', 'de-DE', VoiceQuality.premium),
        voice('Markus', 'de-DE', VoiceQuality.enhanced),
        voice('Samantha', 'en-US', VoiceQuality.premium),
      ];
      expect(chooseVoice(options, 'de-DE')?.id, 'Petra');
    });

    test('orders premium > enhanced > normal > compact', () {
      final options = [
        voice('a', 'de-DE', VoiceQuality.compact),
        voice('b', 'de-DE', VoiceQuality.normal),
      ];
      expect(chooseVoice(options, 'de-DE')?.id, 'b');
      expect(
          chooseVoice([...options, voice('c', 'de-DE', VoiceQuality.enhanced)],
                  'de-DE')
              ?.id,
          'c');
    });

    test('prefers the exact locale over a better voice of another region', () {
      final options = [
        voice('Karen', 'en-AU', VoiceQuality.premium),
        voice('Samantha', 'en-US', VoiceQuality.normal),
      ];
      expect(chooseVoice(options, 'en-US')?.id, 'Samantha');
    });

    test('falls back to the same language in another region', () {
      final options = [
        voice('Karen', 'en-AU', VoiceQuality.normal),
        voice('Daniel', 'en-GB', VoiceQuality.enhanced),
        voice('Anna', 'de-DE', VoiceQuality.premium),
      ];
      expect(chooseVoice(options, 'en-US')?.id, 'Daniel');
    });

    test('matches locales case-insensitively and with underscores', () {
      expect(
          chooseVoice([voice('x', 'de_de', VoiceQuality.normal)], 'de-DE')?.id,
          'x');
    });

    test('breaks ties by name, stable', () {
      final options = [
        voice('id2', 'de-DE', VoiceQuality.enhanced, name: 'Yannick'),
        voice('id1', 'de-DE', VoiceQuality.enhanced, name: 'Anna'),
      ];
      expect(chooseVoice(options, 'de-DE')?.id, 'id1');
      expect(chooseVoice(options.reversed.toList(), 'de-DE')?.id, 'id1');
    });

    test('takes the preferred voice if it is still installed and local', () {
      final options = [
        voice('Petra', 'de-DE', VoiceQuality.premium),
        voice('Anna', 'de-DE', VoiceQuality.normal),
        voice('Eddy', 'de-DE', VoiceQuality.normal, character: true),
      ];
      expect(chooseVoice(options, 'de-DE', preferredId: 'Anna')?.id, 'Anna');
      expect(chooseVoice(options, 'de-DE', preferredId: 'Eddy')?.id, 'Eddy');
      // Uninstalled or unknown: automatic.
      expect(chooseVoice(options, 'de-DE', preferredId: 'Gone')?.id, 'Petra');
    });

    test('ignores a preferred voice of another language', () {
      final options = [
        voice('Petra', 'de-DE', VoiceQuality.premium),
        voice('Samantha', 'en-US', VoiceQuality.normal),
      ];
      expect(
          chooseVoice(options, 'de-DE', preferredId: 'Samantha')?.id, 'Petra');
    });

    test('never takes a network voice, not even a preferred one', () {
      final options = [
        voice('de-de-x-deb-network', 'de-DE', VoiceQuality.premium,
            network: true),
        voice('de-de-x-deb-local', 'de-DE', VoiceQuality.enhanced),
      ];
      expect(chooseVoice(options, 'de-DE')?.id, 'de-de-x-deb-local');
      expect(
          chooseVoice(options, 'de-DE', preferredId: 'de-de-x-deb-network')?.id,
          'de-de-x-deb-local');
      expect(chooseVoice(options.take(1).toList(), 'de-DE'), isNull);
    });

    test('never takes a voice that is not installed', () {
      expect(
          chooseVoice([
            voice('x', 'de-DE', VoiceQuality.premium, installed: false),
          ], 'de-DE'),
          isNull);
    });

    test('never chooses a character voice automatically', () {
      final options = [
        voice('Albert', 'en-US', VoiceQuality.normal, character: true),
        voice('Samantha', 'en-US', VoiceQuality.normal),
      ];
      expect(chooseVoice(options, 'en-US')?.id, 'Samantha');
      expect(chooseVoice(options.take(1).toList(), 'en-US'), isNull);
    });

    test('never chooses a Personal Voice automatically, only when preferred',
        () {
      final options = [
        voice('me', 'en-US', VoiceQuality.premium, personal: true),
        voice('Samantha', 'en-US', VoiceQuality.normal),
      ];
      expect(chooseVoice(options, 'en-US')?.id, 'Samantha');
      expect(chooseVoice(options.take(1).toList(), 'en-US'), isNull);
      expect(chooseVoice(options, 'en-US', preferredId: 'me')?.id, 'me');
    });

    test('gives null without a voice for the language', () {
      expect(chooseVoice(const [], 'de-DE'), isNull);
      expect(
          chooseVoice(
              [voice('Samantha', 'en-US', VoiceQuality.premium)], 'de-DE'),
          isNull);
    });
  });

  test('localVoicesFor lists the local voices of the language, best first', () {
    final options = [
      voice('n', 'de-DE', VoiceQuality.premium, network: true),
      voice('at', 'de-AT', VoiceQuality.premium),
      voice('b', 'de-DE', VoiceQuality.normal),
      voice('a', 'de-DE', VoiceQuality.enhanced),
      voice('en', 'en-US', VoiceQuality.premium),
    ];
    expect([for (final v in localVoicesFor(options, 'de-DE')) v.id],
        ['a', 'b', 'at']);
  });

  test('localVoicesFor lists Personal Voices first in their language', () {
    final options = [
      voice('a', 'en-US', VoiceQuality.premium),
      voice('me', 'en-GB', VoiceQuality.normal, personal: true),
      voice('b', 'en-US', VoiceQuality.enhanced),
    ];
    expect([for (final v in localVoicesFor(options, 'en-US')) v.id],
        ['me', 'a', 'b']);
  });

  test('asPersonal keeps the voice and marks it', () {
    final marked = voice('a', 'en-US', VoiceQuality.enhanced).asPersonal();
    expect((marked.id, marked.locale, marked.quality, marked.personal),
        ('a', 'en-US', VoiceQuality.enhanced, true));
  });

  test('chooseLineVoice gives the narrator its own voice while it is there',
      () {
    final options = [
      voice('me', 'en-US', VoiceQuality.normal, personal: true),
      voice('v', 'en-US', VoiceQuality.normal),
      voice('best', 'en-US', VoiceQuality.premium),
    ];
    VoiceOption? line(bool narrator, String? own, [List<VoiceOption>? from]) =>
        chooseLineVoice(from ?? options, 'en-US',
            narrator: narrator, voiceId: 'v', narratorVoiceId: own);
    expect(line(true, 'me')?.id, 'me');
    expect(line(false, 'me')?.id, 'v');
    expect(line(true, null)?.id, 'v');
    // The narrator's own voice is gone: every part's voice, not automatic.
    expect(line(true, 'me', options.skip(1).toList())?.id, 'v');
  });

  test('preferredVoiceFor gives the narrator its own voice when one is set',
      () {
    expect(
        preferredVoiceFor(narrator: true, voiceId: 'v', narratorVoiceId: 'me'),
        'me');
    expect(preferredVoiceFor(narrator: true, voiceId: 'v'), 'v');
    expect(
        preferredVoiceFor(narrator: false, voiceId: 'v', narratorVoiceId: 'me'),
        'v');
    expect(preferredVoiceFor(narrator: false, narratorVoiceId: 'me'), isNull);
  });

  group('applyTempo', () {
    test('multiplies the role speed with the tempo', () {
      expect(applyTempo(1.0, Tempo.slower), 0.8);
      expect(applyTempo(1.0, Tempo.normal), 1.0);
      expect(applyTempo(1.5, Tempo.faster), closeTo(1.8, 1e-9));
    });

    test('stays within the script voice bounds', () {
      expect(
          applyTempo(VoiceLimits.maxSpeed, Tempo.faster), VoiceLimits.maxSpeed);
      expect(
          applyTempo(VoiceLimits.minSpeed, Tempo.slower), VoiceLimits.minSpeed);
    });
  });

  test('languageOf takes the primary subtag', () {
    expect(languageOf('de-DE'), 'de');
    expect(languageOf('EN_us'), 'en');
    expect(languageOf('fr'), 'fr');
  });

  group('the app\'s own voice (ADR-0021)', () {
    const thorsten = VoiceOption.app(
        packId: 'de-thorsten-medium', name: 'Thorsten', locale: 'de-DE');
    const petra = VoiceOption(
        id: 'de.petra',
        name: 'Petra',
        locale: 'de-DE',
        quality: VoiceQuality.premium);
    const mine = VoiceOption(
        id: 'de.mine',
        name: 'Me',
        locale: 'de-DE',
        quality: VoiceQuality.premium,
        personal: true);

    test('is listed first and chosen automatically', () {
      expect(localVoicesFor(const [petra, mine, thorsten], 'de-DE'),
          const [thorsten, mine, petra]);
      expect(chooseVoice(const [petra, thorsten], 'de-DE'), thorsten);
      expect(thorsten.id, 'app:de-thorsten-medium');
      expect(thorsten.packId, 'de-thorsten-medium');
      expect(petra.packId, isNull);
    });

    test('a system voice the family chose still wins', () {
      expect(
          chooseVoice(const [petra, thorsten], 'de-DE',
              preferredId: 'de.petra'),
          petra);
      expect(
          chooseLineVoice(const [mine, thorsten], 'de-DE',
              narrator: true, narratorVoiceId: 'de.mine'),
          mine);
      expect(
          chooseLineVoice(const [mine, thorsten], 'de-DE',
              narrator: false, narratorVoiceId: 'de.mine'),
          thorsten);
    });

    test('only for its own language', () {
      expect(chooseVoice(const [thorsten], 'en-US'), isNull);
    });
  });
}
