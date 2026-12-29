// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/themes/definitions/data/preferences_look_choice_store.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/look_app.dart';

/// What the app remembers about choosing the look (plan look-setting): the first-start flags
/// and the offers made, in the choice's store.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('nothing stored: neither asked nor answered, nothing offered', () async {
    final memory = await PreferencesLookChoiceStore().readMemory();
    expect(memory, LookMemory.fresh);
    expect(memory.firstStartDue, isFalse);
  });

  test('the question is due once asked, until it is answered', () {
    expect(const LookMemory(firstStartAsked: true).firstStartDue, isTrue);
    expect(
        const LookMemory(firstStartAsked: true, firstStartDone: true)
            .firstStartDue,
        isFalse);
    expect(const LookMemory(firstStartDone: true).firstStartDue, isFalse);
  });

  test('the memory is written and read back, beside the choice', () async {
    final store = PreferencesLookChoiceStore();
    const memory = LookMemory(
        firstStartDone: true,
        firstStartAsked: true,
        firstStartLook: 'grown',
        offeredLookFor: {'teen', 'adult'},
        offeredAudienceFor: {'little'});
    await store.write(const LookChoice(preset: PresetId.teens));
    await store.writeMemory(memory);
    expect(await PreferencesLookChoiceStore().readMemory(), memory);
    expect((await PreferencesLookChoiceStore().read()).preset, PresetId.teens);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('themes.firstStartDone'), isTrue);
    expect(prefs.getBool('themes.firstStartAsked'), isTrue);
    expect(prefs.getStringList('themes.offeredFor'), ['adult', 'teen']);
    expect(prefs.getStringList('themes.offeredAudienceFor'), ['little']);
    expect(prefs.getString('themes.firstStartLook'), 'grown');
    // settled: no entry
    await store.writeMemory(memory.withFirstStartLook(null));
    expect(prefs.containsKey('themes.firstStartLook'), isFalse);
    expect((await PreferencesLookChoiceStore().readMemory()).firstStartLook,
        isNull);
  });

  test(
      'the look picked at the first start stays noted until it is settled; '
      '"Later" notes none', () async {
    final c = ProviderContainer(overrides: [
      initialLookMemoryProvider
          .overrideWithValue(const LookMemory(firstStartAsked: true)),
    ]);
    addTearDown(c.dispose);
    final notes = c.read(lookMemoryProvider.notifier);
    await notes.finishFirstStart(picked: PresetId.teens);
    expect(c.read(lookMemoryProvider)!.firstStartDone, isTrue);
    expect(c.read(lookMemoryProvider)!.firstStartLook, 'teens');
    // another note keeps it
    await notes.rememberLookOffer('adult');
    expect(c.read(lookMemoryProvider)!.firstStartLook, 'teens');
    expect((await PreferencesLookChoiceStore().readMemory()).firstStartLook,
        'teens');
    await notes.settleFirstStartLook();
    expect(c.read(lookMemoryProvider)!.firstStartLook, isNull);
    expect((await PreferencesLookChoiceStore().readMemory()).firstStartLook,
        isNull);

    final later = ProviderContainer(overrides: [
      initialLookMemoryProvider
          .overrideWithValue(const LookMemory(firstStartAsked: true)),
    ]);
    addTearDown(later.dispose);
    await later.read(lookMemoryProvider.notifier).finishFirstStart();
    expect(later.read(lookMemoryProvider)!.firstStartLook, isNull);
  });

  test('unreadable values and an unavailable store read as a fresh memory',
      () async {
    SharedPreferences.setMockInitialValues({
      'themes.firstStartDone': 'yes',
      'themes.firstStartAsked': 1,
      'themes.firstStartLook': 4,
      'themes.offeredFor': 'teen',
      'themes.offeredAudienceFor': 7,
    });
    expect(await PreferencesLookChoiceStore().readMemory(), LookMemory.fresh);
    final broken =
        PreferencesLookChoiceStore(() async => throw StateError('no store'));
    expect(await broken.readMemory(), LookMemory.fresh);
    await expectLater(
        broken.writeMemory(LookMemory.fresh), throwsA(isA<StateError>()));
  });

  group('the notifier', () {
    ProviderContainer container(MemoryLookStore store, LookMemory? initial) {
      final c = ProviderContainer(overrides: [
        initialLookMemoryProvider.overrideWithValue(initial),
        lookMemoryStoreProvider.overrideWithValue(store),
      ]);
      addTearDown(c.dispose);
      return c;
    }

    test('without a memory nothing is asked, noted or written', () async {
      final store = MemoryLookStore();
      final c = ProviderContainer(overrides: [
        lookMemoryStoreProvider.overrideWithValue(store),
      ]);
      addTearDown(c.dispose);
      expect(c.read(lookMemoryProvider), isNull);
      final notes = c.read(lookMemoryProvider.notifier);
      await notes.askFirstStart();
      await notes.finishFirstStart();
      await notes.rememberLookOffer('teen');
      await notes.rememberAudienceOffer('teens');
      expect(c.read(lookMemoryProvider), isNull);
      expect(store.memories, isEmpty);
    });

    test('asking, answering and the offers show at once and are saved',
        () async {
      final store = MemoryLookStore();
      final c = container(store, LookMemory.fresh);
      final notes = c.read(lookMemoryProvider.notifier);
      final asked = notes.askFirstStart();
      expect(c.read(lookMemoryProvider)!.firstStartDue, isTrue);
      await asked;
      await notes.finishFirstStart();
      await notes.rememberLookOffer('teen');
      await notes.rememberLookOffer('teen');
      await notes.rememberAudienceOffer('grown');
      expect(
          c.read(lookMemoryProvider),
          const LookMemory(
              firstStartAsked: true,
              firstStartDone: true,
              offeredLookFor: {'teen'},
              offeredAudienceFor: {'grown'}));
      expect(store.memory, c.read(lookMemoryProvider));
      // the second, unchanged note of 'teen' wrote nothing
      expect(store.memories, hasLength(4));
    });

    test('a failed save keeps the change for this run and passes the error on',
        () async {
      final c = ProviderContainer(overrides: [
        initialLookMemoryProvider.overrideWithValue(LookMemory.fresh),
        lookMemoryStoreProvider.overrideWithValue(
            PreferencesLookChoiceStore(() async => throw StateError('gone'))),
      ]);
      addTearDown(c.dispose);
      await expectLater(c.read(lookMemoryProvider.notifier).finishFirstStart(),
          throwsA(isA<StateError>()));
      expect(c.read(lookMemoryProvider)!.firstStartDone, isTrue);
    });
  });
}
