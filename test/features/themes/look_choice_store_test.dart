// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/themes/definitions/data/preferences_look_choice_store.dart';
import 'package:kritzel_theater/features/themes/definitions/definitions_model.dart'
    show builtInColouredPencil, builtInZeichenblock;
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
      'nothing stored: kids, graphite at random, motion as the device, sounds off',
      () async {
    final choice = await PreferencesLookChoiceStore().read();
    expect(choice, LookChoice.defaults);
    expect(choice.preset, PresetId.kids);
    expect(choice.graphite, GraphiteUse.random);
    expect(choice.lessMotion, isFalse);
    expect(choice.sounds, isFalse);
  });

  test(
      'sounds are off unless switched on: the former key\'s "on" is not read, '
      'and the next write removes it', () async {
    // written with every look change while the default was on (owner, 2026-12-29)
    SharedPreferences.setMockInitialValues(
        {'themes.preset': 'teens', 'themes.sounds': true});
    final store = PreferencesLookChoiceStore();
    final choice = await store.read();
    expect(choice.preset, PresetId.teens);
    expect(choice.sounds, isFalse);
    await store.write(choice.copyWith(sounds: true));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('themes.sounds'), isFalse);
    expect(prefs.getBool('themes.soundsOn'), isTrue);
    expect((await PreferencesLookChoiceStore().read()).sounds, isTrue);
  });

  test('a choice is written and read back', () async {
    final store = PreferencesLookChoiceStore();
    const choice = LookChoice(
        preset: PresetId.grown,
        graphite: GraphiteUse.byContent,
        lessMotion: true,
        sounds: true);
    await store.write(choice);
    expect(await PreferencesLookChoiceStore().read(), choice);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('themes.preset'), 'grown');
    expect(prefs.getString('themes.graphite'), 'byContent');
    expect(prefs.getBool('themes.lessMotion'), isTrue);
    expect(prefs.getBool('themes.soundsOn'), isTrue);
  });

  test('an unknown preset id is kept, and kids is the one to show', () async {
    SharedPreferences.setMockInitialValues({'themes.preset': 'pirates'});
    final store = PreferencesLookChoiceStore();
    final choice = await store.read();
    expect(choice.preset, PresetId('pirates'));
    final catalog = LookCatalog.of(
        presets: const [builtInKidsPreset],
        themes: const [],
        media: const [],
        readingFonts: const {'Schoolbell'},
        penFonts: const {'tech'});
    expect(catalog.presetOrDefault(choice.preset).id, PresetId.kids);
    // writing another setting keeps the unknown id
    await store.write(choice.copyWith(sounds: true));
    expect((await SharedPreferences.getInstance()).getString('themes.preset'),
        'pirates');
  });

  test('unreadable values read as their defaults', () async {
    SharedPreferences.setMockInitialValues({
      'themes.preset': '',
      'themes.graphite': 'charcoal',
      'themes.lessMotion': 'yes',
      'themes.soundsOn': 3,
    });
    expect(await PreferencesLookChoiceStore().read(), LookChoice.defaults);
  });

  test('an unavailable store reads as the defaults, a write throws', () async {
    final store =
        PreferencesLookChoiceStore(() async => throw StateError('no store'));
    expect(await store.read(), LookChoice.defaults);
    expect(store.write(LookChoice.defaults), throwsStateError);
  });

  test('the notifier starts from the initial choice, changes at once and saves',
      () async {
    final container = ProviderContainer(overrides: [
      initialLookChoiceProvider
          .overrideWithValue(const LookChoice(preset: PresetId.teens)),
    ]);
    addTearDown(container.dispose);
    expect(container.read(lookChoiceProvider).preset, PresetId.teens);
    await container
        .read(lookChoiceProvider.notifier)
        .choose(const LookChoice(preset: PresetId.little, lessMotion: true));
    expect(container.read(lookChoiceProvider).preset, PresetId.little);
    expect((await PreferencesLookChoiceStore().read()).lessMotion, isTrue);
  });

  test('the current preset is the chosen one, or kids for an unknown id',
      () async {
    final container = ProviderContainer(overrides: [
      initialLookChoiceProvider
          .overrideWithValue(const LookChoice(preset: PresetId('pirates'))),
      lookSourceProvider.overrideWithValue(_Source()),
    ]);
    addTearDown(container.dispose);
    expect(container.read(currentPresetProvider).id, PresetId.kids,
        reason: 'the built-in kids preset while the definitions load');
    await container.read(lookCatalogProvider.future);
    expect(container.read(currentPresetProvider).id, PresetId.kids);
    await container
        .read(lookChoiceProvider.notifier)
        .choose(const LookChoice(preset: PresetId.teens));
    expect(container.read(currentPresetProvider).id, PresetId.teens);
  });

  test('saves run one after another, and a failed save goes back', () async {
    final store = _SlowStore();
    final container = ProviderContainer(
        overrides: [lookChoiceStoreProvider.overrideWithValue(store)]);
    addTearDown(container.dispose);
    final notifier = container.read(lookChoiceProvider.notifier);
    const a = LookChoice(preset: PresetId.teens, sounds: true);
    const b = LookChoice(preset: PresetId.grown, lessMotion: true);
    final first = notifier.choose(a);
    final second = notifier.choose(b);
    await Future.wait([first, second]);
    expect(store.written, [a, b], reason: 'b is saved after a, whole');
    expect(container.read(lookChoiceProvider), b);
    store.fail = true;
    await expectLater(notifier.choose(LookChoice.defaults), throwsStateError);
    expect(container.read(lookChoiceProvider), b,
        reason: 'back to the saved choice');
  });
}

class _SlowStore implements LookChoiceStore {
  final written = <LookChoice>[];
  bool fail = false;

  @override
  Future<LookChoice> read() async => LookChoice.defaults;

  @override
  Future<void> write(LookChoice choice) async {
    await Future<void>.delayed(
        Duration(milliseconds: choice.preset == PresetId.teens ? 20 : 1));
    if (fail) throw StateError('no store');
    written.add(choice);
  }
}

class _Source implements LookSource {
  @override
  Future<LookCatalog> load() async => LookCatalog.of(
        presets: [
          builtInKidsPreset,
          LookPreset(
            id: PresetId.teens,
            names: const {'en': 'Teens'},
            theme: builtInKidsPreset.theme,
            medium: builtInKidsPreset.medium,
            readingFont: 'Schoolbell',
            penFont: 'tech',
            iconForm: 'streetArt',
            logo: 'owlNeon',
            ground: 0xFF0D0D11,
            ink: 0xFFF2F2F7,
            palette: const [0xFF39FFB0],
            penWidth: 3.2,
            iconPace: 110,
            dark: true,
          ),
        ],
        themes: const [builtInZeichenblock],
        media: const [builtInColouredPencil],
        readingFonts: const {'Schoolbell'},
        penFonts: const {'tech'},
      );
}
