// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../features/drawings/drawings.dart'
    show SampleDrawings, sampleDrawingsProvider;
import '../features/resources/resources.dart' show SampleFiles;
import '../features/stories/stories.dart'
    show SampleStories, StoryId, sampleStoriesProvider, storyLibraryProvider;

/// The asset folder of the app's sample pack (plan sample-stories): `manifest.json`, the
/// drawings' part in `drawings/`, the stories' part in `stories/`.
const samplePackRoot = 'assets/samples';

/// The sample pack's `manifest.json` (plan sample-stories, Decision 3): its [pack] version, the
/// fixed ids per owner in install order, the story the home's "Play sample show" plays per
/// language ([home]) and every file with its size and SHA-256 (checked by the pack's test).
final class SampleManifest {
  SampleManifest({
    required this.pack,
    required List<String> drawings,
    required List<String> stageSets,
    required List<String> stories,
    required Map<String, String> home,
  })  : drawings = List.unmodifiable(drawings),
        stageSets = List.unmodifiable(stageSets),
        stories = List.unmodifiable(stories),
        home = Map.unmodifiable(home);

  /// The version of the manifest's JSON this code reads.
  static const format = 1;

  /// Reads [json] (as `jsonDecode` returns it). Throws a [FormatException] for another format.
  factory SampleManifest.fromJson(Object? json) {
    if (json is! Map<String, Object?> || json['format'] != format) {
      throw const FormatException('Not a sample manifest of format 1');
    }
    List<String> ids(String key) => switch (json[key]) {
          final List<Object?> list when list.every((i) => i is String) =>
            list.cast<String>(),
          _ => throw FormatException('$key: not a list of ids'),
        };
    final pack = json['pack'];
    final home = json['home'];
    if (pack is! int || home is! Map<String, Object?>) {
      throw const FormatException('pack or home: of the wrong type');
    }
    return SampleManifest(
      pack: pack,
      drawings: ids('drawings'),
      stageSets: ids('stageSets'),
      stories: ids('stories'),
      home: {
        for (final MapEntry(:key, :value) in home.entries)
          if (value is String) key: value,
      },
    );
  }

  final int pack;
  final List<String> drawings;
  final List<String> stageSets;
  final List<String> stories;

  /// The story id per language code (`de`, `en`).
  final Map<String, String> home;

  /// Every sample id of the pack.
  Set<String> get ids => {...drawings, ...stageSets, ...stories};

  /// The story the home plays in [language]; the English one for another language.
  StoryId? homeStory(String language) => switch (home[language] ?? home['en']) {
        final id? => StoryId(id),
        _ => null
      };
}

/// What the app remembers of the sample installs (plan sample-stories, Decision 2): the ids
/// installed so far, over every pack version, and the newest pack version seen. A sample the
/// family deleted stays in [installed], so it is never installed again.
abstract interface class SampleMemory {
  Future<Set<String>> installed();
  Future<int?> pack();

  /// Adds [ids] to the installed ones and records [pack].
  Future<void> remember(int pack, Set<String> ids);
}

/// [SampleMemory] in `shared_preferences`.
final class PreferencesSampleMemory implements SampleMemory {
  const PreferencesSampleMemory();

  static const _installedKey = 'samples.installed';
  static const _packKey = 'samples.pack';

  @override
  Future<Set<String>> installed() async => {
        ...?(await SharedPreferences.getInstance())
            .getStringList(_installedKey),
      };

  @override
  Future<int?> pack() async =>
      (await SharedPreferences.getInstance()).getInt(_packKey);

  @override
  Future<void> remember(int pack, Set<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    final all = {...?prefs.getStringList(_installedKey), ...ids}.toList()
      ..sort();
    await prefs.setStringList(_installedKey, all);
    final before = prefs.getInt(_packKey);
    if (before == null || before < pack) await prefs.setInt(_packKey, pack);
  }
}

/// Installs the samples of [manifest] that were never installed ([SampleMemory.installed]),
/// and with a newer pack replaces the installed sample stories this version can't read any
/// more ([SampleStories.replaceOutdated]):
/// `drawings`' part first (the stage sets and stories show its figures), then `stories`' part,
/// each owner from its own folder of [files]. `stories`' part waits while a sample drawing of
/// this run failed (its stage sets and stories would show without its figures): all of it is
/// tried again at the next start. Remembers every id that is in the libraries now (installed,
/// or already there); one that failed is tried again at the next start. Then the flat images
/// of this run's stage sets are painted ([SampleStories.paintFlats], plan
/// sample-pack-artefacts, Decision 5): in the background, so the stories never wait for them,
/// unless [waitForFlats] (tests); a failure there is left for the first use. Returns the ids
/// installed by this run.
Future<Set<String>> installSamples(
  SampleManifest manifest, {
  required SampleFiles files,
  required SampleDrawings drawings,
  required SampleStories stories,
  required SampleMemory memory,
  bool waitForFlats = false,
}) async {
  final installed = await memory.installed();
  final open = manifest.ids.difference(installed);
  // A newer pack: the samples installed before in an older storage format, which this version
  // doesn't read, are replaced by the pack's (never one the family deleted). While one is
  // left, the newer pack is not remembered, so the next start tries again.
  final before = await memory.pack() ?? 0;
  var pack = manifest.pack;
  if (before < manifest.pack) {
    final left =
        await stories.replaceOutdated((path) => files('stories/$path'), [
      for (final id in manifest.stories)
        if (installed.contains(id)) id
    ]);
    if (left.isNotEmpty) pack = before;
  }
  if (open.isEmpty) {
    if (before < pack) await memory.remember(pack, const {});
    return const {};
  }
  List<String> pending(List<String> ids) => [
        for (final id in ids)
          if (open.contains(id)) id
      ];
  final openDrawings = pending(manifest.drawings);
  final done = <String>{
    ...await drawings.install((path) => files('drawings/$path'), openDrawings),
  };
  if (done.containsAll(openDrawings)) {
    done.addAll(await stories.install((path) => files('stories/$path'),
        stageSets: pending(manifest.stageSets),
        stories: pending(manifest.stories)));
  }
  await memory.remember(pack, done);
  final stageSets = [
    for (final id in manifest.stageSets)
      if (done.contains(id)) id
  ];
  if (stageSets.isNotEmpty) {
    final painting = stories.paintFlats(stageSets).catchError((Object _) {});
    if (waitForFlats) {
      await painting;
    } else {
      unawaited(painting);
    }
  }
  return done;
}

/// The sample pack's manifest in [bundle]; null if the app has none or it can't be read.
Future<SampleManifest?> loadSampleManifest(AssetBundle bundle) async {
  try {
    return SampleManifest.fromJson(jsonDecode(await bundle
        .loadString('$samplePackRoot/manifest.json', cache: false)));
  } on Object {
    return null;
  }
}

/// The start's sample install (plan sample-stories, Decision 2): run by `main` after the first
/// frame, never blocking the start; never throws (a failure is tried again at the next start).
Future<void> runSampleInstall(ProviderContainer container,
    {AssetBundle? bundle,
    SampleMemory memory = const PreferencesSampleMemory()}) async {
  final assets = bundle ?? rootBundle;
  try {
    final manifest = await loadSampleManifest(assets);
    if (manifest == null) return;
    await installSamples(
      manifest,
      files: (path) async =>
          (await assets.load('$samplePackRoot/$path')).buffer.asUint8List(),
      drawings: container.read(sampleDrawingsProvider),
      stories: container.read(sampleStoriesProvider),
      memory: memory,
    );
  } on Object {
    // Tried again at the next start (no details logged).
  }
}

/// The sample story the home plays in [language] (Decision 7): the manifest's, if the family's
/// library holds it (installed, not deleted) with every figure its cast plays (a deleted sample
/// drawing takes its figures along); null otherwise (the home plays the built-in sample show).
Future<StoryId?> homeSampleStory(WidgetRef ref, String language,
    {AssetBundle? bundle}) async {
  try {
    final id =
        (await loadSampleManifest(bundle ?? rootBundle))?.homeStory(language);
    if (id == null) return null;
    // A story the family deleted needs no cast check (nor the stage set and figure stores
    // behind it).
    if (await ref.read(storyLibraryProvider).story(id) == null) return null;
    return await ref.read(sampleStoriesProvider).castOnDevice(id) ? id : null;
  } on Object {
    return null;
  }
}
