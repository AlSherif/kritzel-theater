// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/look_start.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/stories/library/domain/story_library.dart'
    show StorySummary;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/themes/themes.dart';

import '../support/look_app.dart';

class _Catalog implements FigureCatalog {
  _Catalog(this.count, {this.broken = false, this.never = false});

  final int count;
  final bool broken;

  /// The library never answers (a database that hangs).
  final bool never;
  var reads = 0;

  @override
  Future<List<Drawing>> drawings() async {
    reads++;
    if (broken) throw StateError('no library');
    if (never) return Completer<List<Drawing>>().future;
    return [
      for (var i = 0; i < count; i++)
        Drawing(
            id: DrawingId('d$i'),
            createdAt: DateTime(2026),
            widthPx: 10,
            heightPx: 10),
    ];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Stories implements StoryLibrary {
  _Stories(this.count);

  final int count;

  @override
  Future<List<StorySummary>> stories() async => [
        for (var i = 0; i < count; i++)
          StorySummary(
              id: StoryId('s$i'),
              title: 'A story',
              language: 'en',
              createdAt: DateTime(2026),
              updatedAt: DateTime(2026)),
      ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// What the shell reads and decides about the look before the first frame (plan look-setting,
/// Decision 5): the stored choice and memory, and whether the first-start question is put in
/// front of this install.
void main() {
  Future<
          ({
            ProviderContainer container,
            MemoryLookStore store,
            _Catalog drawings
          })>
      start(
          {LookMemory memory = LookMemory.fresh,
          int drawings = 0,
          int stories = 0,
          bool broken = false}) async {
    final store = MemoryLookStore(
        choice: const LookChoice(preset: PresetId.teens), memory: memory);
    final catalog = _Catalog(drawings, broken: broken);
    final wiring = <Override>[
      lookChoiceStoreProvider.overrideWithValue(store),
      lookMemoryStoreProvider.overrideWithValue(store),
      figureCatalogProvider.overrideWithValue(catalog),
      storyLibraryProvider.overrideWithValue(_Stories(stories)),
    ];
    final container = ProviderContainer(
        overrides: [...await lookStartOverrides(wiring), ...wiring]);
    addTearDown(container.dispose);
    await settleLookFirstStart(container);
    return (container: container, store: store, drawings: catalog);
  }

  test('the stored look and memory are there before the first frame', () async {
    final s = await start(
        memory:
            const LookMemory(firstStartDone: true, offeredLookFor: {'teen'}));
    expect(s.container.read(lookChoiceProvider).preset, PresetId.teens);
    expect(s.container.read(lookMemoryProvider),
        const LookMemory(firstStartDone: true, offeredLookFor: {'teen'}));
  });

  test('a new install with an empty library is asked, and stays asked',
      () async {
    final s = await start();
    expect(s.container.read(lookMemoryProvider)!.firstStartDue, isTrue);
    expect(s.store.memory,
        const LookMemory(firstStartAsked: true, firstStartDone: false));
    // the next start, with the samples in the library by then: still asked
    final next = await start(memory: s.store.memory, drawings: 8, stories: 6);
    expect(next.container.read(lookMemoryProvider)!.firstStartDue, isTrue);
    expect(next.drawings.reads, 0);
  });

  test('an install that already has drawings is never asked (an update)',
      () async {
    final s = await start(drawings: 1);
    expect(s.container.read(lookMemoryProvider)!.firstStartDue, isFalse);
    expect(s.store.memory, const LookMemory(firstStartDone: true));
    // the look stays what it was
    expect(s.container.read(lookChoiceProvider).preset, PresetId.teens);
  });

  test('an install that already has stories is never asked', () async {
    final s = await start(stories: 2);
    expect(s.store.memory, const LookMemory(firstStartDone: true));
  });

  test('an answered question is not asked again, and the library is not read',
      () async {
    final s = await start(
        memory: const LookMemory(firstStartAsked: true, firstStartDone: true));
    expect(s.container.read(lookMemoryProvider)!.firstStartDue, isFalse);
    expect(s.drawings.reads, 0);
    expect(s.store.memories, isEmpty);
  });

  test('a library that can\'t be read: nothing is asked, nothing is marked',
      () async {
    final s = await start(broken: true);
    expect(s.container.read(lookMemoryProvider), LookMemory.fresh);
    expect(s.container.read(lookMemoryProvider)!.firstStartDue, isFalse);
    expect(s.store.memories, isEmpty);
  });

  test(
      'a library that does not answer: the first frame waits no longer than '
      'its patience, nothing is asked, nothing is marked', () async {
    final store = MemoryLookStore();
    final container = ProviderContainer(overrides: [
      initialLookMemoryProvider.overrideWithValue(LookMemory.fresh),
      lookMemoryStoreProvider.overrideWithValue(store),
      figureCatalogProvider.overrideWithValue(_Catalog(0, never: true)),
      storyLibraryProvider.overrideWithValue(_Stories(0)),
    ]);
    addTearDown(container.dispose);
    await settleLookFirstStart(container,
        patience: const Duration(milliseconds: 50));
    expect(container.read(lookMemoryProvider), LookMemory.fresh);
    expect(store.memories, isEmpty);
  });

  test('where nobody read the memory nothing is asked', () async {
    final catalog = _Catalog(0);
    final container = ProviderContainer(overrides: [
      figureCatalogProvider.overrideWithValue(catalog),
      storyLibraryProvider.overrideWithValue(_Stories(0)),
    ]);
    addTearDown(container.dispose);
    await settleLookFirstStart(container);
    expect(container.read(lookMemoryProvider), isNull);
    expect(catalog.reads, 0);
  });
}
