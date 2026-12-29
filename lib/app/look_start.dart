// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import '../features/drawings/drawings.dart' show figureCatalogProvider;
import '../features/stories/stories.dart' show storyLibraryProvider;
import '../features/themes/themes.dart';

/// The family's look as stored, read before the first frame (plan theme-components) together
/// with what the app remembers about choosing it (plan look-setting): the overrides that give
/// both to the app's container. [wiring] is the app's own wiring (a test's stores included).
/// The stores' reads never fail: anything missing or unreadable is its default.
Future<List<Override>> lookStartOverrides(List<Override> wiring) async {
  final probe = ProviderContainer(overrides: wiring);
  try {
    final look = await probe.read(lookChoiceStoreProvider).read();
    final memory = await probe.read(lookMemoryStoreProvider).readMemory();
    return [
      initialLookChoiceProvider.overrideWithValue(look),
      initialLookMemoryProvider.overrideWithValue(memory),
    ];
  } finally {
    probe.dispose();
  }
}

/// Decides, before the first frame, whether the first-start question "Who is the app for?" is
/// put in front of this install (plan look-setting, Decision 5), for an install where it was
/// neither asked nor answered:
/// - a library with a drawing or a story is an update from a version without the question:
///   the question is marked as behind it and never shown;
/// - an empty library is a first start: the question is marked as asked, so it stays due
///   until it is answered, also after the sample pack filled the library and after an app
///   start that was left before an answer;
/// - a library that can't be read: nothing is asked and nothing is marked, the next start
///   decides.
///
/// The first frame waits for this, so the reading is bounded ([lookStartPatience]): a library
/// that takes longer counts as one that can't be read.
///
/// The library is read through the ports the shell already uses (`FigureCatalog`, the story
/// list). A failed save of the mark keeps the decision for this app run.
/// How long the first frame waits for the library before it starts without a decision.
const lookStartPatience = Duration(seconds: 5);

Future<void> settleLookFirstStart(ProviderContainer container,
    {Duration patience = lookStartPatience}) async {
  final memory = container.read(lookMemoryProvider);
  if (memory == null || memory.firstStartDone || memory.firstStartAsked) return;
  final bool used;
  try {
    used = await Future(() async =>
        (await container.read(figureCatalogProvider).drawings()).isNotEmpty ||
        (await container.read(storyLibraryProvider).stories())
            .isNotEmpty).timeout(patience);
  } on Object {
    return;
  }
  final notes = container.read(lookMemoryProvider.notifier);
  try {
    await (used ? notes.finishFirstStart() : notes.askFirstStart());
  } on Object {
    // kept for this run; the next start decides again
  }
}
