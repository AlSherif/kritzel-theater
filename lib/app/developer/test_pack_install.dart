// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../features/drawings/drawings.dart'
    show
        FigureCatalog,
        FigureId,
        SampleDrawings,
        figureCatalogProvider,
        sampleDrawingsProvider;
import '../../features/resources/resources.dart' show SampleFiles, SystemMark;
import '../../features/stories/stories.dart'
    show
        SampleStories,
        ScriptedStory,
        StageSetLibrary,
        StoryId,
        StoryLibrary,
        sampleStoriesProvider,
        stageSetLibraryProvider,
        storyLibraryProvider;
import '../sample_install.dart';

/// The developer's marker; must not appear in a store binary (scripts/check_release_bundle.py).
const developerMarker = 'kritzel-developer-tools';

/// The mark of a test story (plan ai-wishes-and-test-stories): an open mark (ADR-0026) the app
/// keeps and ignores; "Load test stories" replaces the stories that carry it.
const testMark = SystemMark('test');

/// The folder name of a pushed test pack (`scripts/push_test_pack.py`).
const testPackFolder = 'test_pack';

/// The folder name of a pushed demo pack (`scripts/push_test_pack.py --demo`; plan
/// replace-real-drawings, Decision 18): a sample pack built elsewhere, e.g. the owner's first
/// pack with the real drawings, which lives only on the owner's machine and test devices.
const demoPackFolder = 'demo_pack';

/// What "Load test stories" did.
sealed class TestPackResult {
  const TestPackResult();
}

/// No folder held a `manifest.json`; [folders] are where it looked.
final class TestPackMissing extends TestPackResult {
  const TestPackMissing(this.folders);

  final List<String> folders;
}

/// The pack's [stories] are in the library; [removed] test stories were deleted first;
/// [cannotPlay] of the loaded stories miss a figure of their cast on this device.
final class TestPackLoaded extends TestPackResult {
  const TestPackLoaded(
      {required this.stories, required this.removed, required this.cannotPlay});

  final int stories;
  final int removed;
  final int cannotPlay;
}

/// "Load demo pack" put the pack's [drawings] and [stories] in the libraries (those already
/// there stay as they are); [cannotPlay] of its stories miss a figure of their cast.
final class DemoPackLoaded extends TestPackResult {
  const DemoPackLoaded(
      {required this.drawings,
      required this.stories,
      required this.cannotPlay});

  final int drawings;
  final int stories;
  final int cannotPlay;
}

/// The pack was refused before anything changed, or loading failed ([reason], technical).
final class TestPackFailed extends TestPackResult {
  const TestPackFailed(this.reason);

  final String reason;
}

/// The folders "Load test stories" reads, in order: on Android the app's external files folder
/// (`getExternalStorageDirectory()/test_pack`, reached by `adb` and a shell copy in every
/// build mode; created here so a push right after finds it), then
/// `getApplicationDocumentsDirectory()/test_pack` (iOS; Android's `run-as` fallback).
Future<List<Directory>> testPackFolders() => packFolders(testPackFolder);

/// The folders "Load demo pack" reads: [packFolders] of [demoPackFolder].
Future<List<Directory>> demoPackFolders() => packFolders(demoPackFolder);

/// The folders a pushed pack named [name] is read from, in order (see [testPackFolders]).
Future<List<Directory>> packFolders(String name) async {
  final folders = <Directory>[];
  if (Platform.isAndroid) {
    try {
      final external = await getExternalStorageDirectory();
      if (external != null) {
        await external.create(recursive: true);
        folders.add(Directory('${external.path}/$name'));
      }
    } on Object {
      // No external storage: only the documents folder.
    }
  }
  try {
    folders.add(
        Directory('${(await getApplicationDocumentsDirectory()).path}/$name'));
  } on Object {
    // No documents folder (a test host): nothing more to read.
  }
  return folders;
}

/// "Load test stories" with the app's own ports from [container] and its own sample pack from
/// [bundle] (the root bundle when null): see [installTestPack].
Future<TestPackResult> loadTestPack(ProviderContainer container,
    {required List<Directory> folders, AssetBundle? bundle}) async {
  final assets = bundle ?? rootBundle;
  return installTestPack(
    folders: folders,
    ownManifest: await loadSampleManifest(assets),
    ownFiles: (path) async =>
        (await assets.load('$samplePackRoot/$path')).buffer.asUint8List(),
    drawings: container.read(sampleDrawingsProvider),
    stories: container.read(sampleStoriesProvider),
    library: container.read(storyLibraryProvider),
    stageSets: container.read(stageSetLibraryProvider),
    catalog: container.read(figureCatalogProvider),
  );
}

/// Loads the test pack of the first of [folders] with a `manifest.json`:
/// 1. reads the manifest (none → [TestPackMissing]);
/// 2. checks every listed file's size and SHA-256 and that its path stays inside the folder,
///    and that the pack holds no drawing and only `test-` ids, before anything changes (else
///    [TestPackFailed]);
/// 3. deletes every stored story with the [testMark] and every stored stage set with a `test-` id;
/// 4. installs the app's own sample pack ([ownManifest] with [ownFiles]) again, with a memory
///    that remembers nothing, so deleted sample drawings and stage sets come back;
/// 5. installs the test pack's stage sets and stories the same way;
/// 6. counts the loaded stories whose cast figures are not all in [catalog] ([TestPackLoaded.cannotPlay]).
Future<TestPackResult> installTestPack({
  required List<Directory> folders,
  required SampleManifest? ownManifest,
  required SampleFiles ownFiles,
  required SampleDrawings drawings,
  required SampleStories stories,
  required StoryLibrary library,
  required StageSetLibrary stageSets,
  required FigureCatalog catalog,
}) async {
  Directory? folder;
  for (final f in folders) {
    if (await File('${f.path}/manifest.json').exists()) {
      folder = f;
      break;
    }
  }
  if (folder == null) {
    return TestPackMissing([for (final f in folders) f.path]);
  }

  final SampleManifest manifest;
  final Map<String, Uint8List> verified;
  try {
    final json =
        jsonDecode(await File('${folder.path}/manifest.json').readAsString());
    manifest = SampleManifest.fromJson(json);
    if (manifest.drawings.isNotEmpty) {
      return const TestPackFailed('the pack holds drawings');
    }
    final notTest = manifest.ids.where((id) => !id.startsWith('test-'));
    if (notTest.isNotEmpty) {
      return TestPackFailed('not a test id: ${notTest.first}');
    }
    verified = await _verifiedFiles(folder, json);
  } on _Refused catch (refused) {
    return TestPackFailed(refused.reason);
  } on Object catch (error) {
    return TestPackFailed('unreadable pack (${error.runtimeType})');
  }

  try {
    var removed = 0;
    for (final summary in await library.stories()) {
      if (summary.marks.contains(testMark)) {
        await library.delete(summary.id);
        removed++;
      }
    }
    // The test stage sets too: a sample install never overwrites a stored one, so a changed
    // stage set of a new pack would otherwise stay the old one.
    for (final set in await stageSets.stageSets()) {
      if (set.id.value.startsWith('test-')) await stageSets.delete(set.id);
    }
    const memory = _ForgetfulMemory();
    if (ownManifest != null) {
      await installSamples(ownManifest,
          files: ownFiles,
          drawings: drawings,
          stories: stories,
          memory: memory);
    }
    final done = await installSamples(manifest,
        files: (path) async =>
            verified[path] ??
            (throw FileSystemException('not in the pack', path)),
        drawings: drawings,
        stories: stories,
        memory: memory);
    final loaded = [
      for (final id in manifest.stories)
        if (done.contains(id)) id
    ];
    var cannotPlay = 0;
    for (final id in loaded) {
      if (!await _canPlay(library, catalog, StoryId(id))) cannotPlay++;
    }
    return TestPackLoaded(
        stories: loaded.length, removed: removed, cannotPlay: cannotPlay);
  } on Object catch (error) {
    return TestPackFailed('loading failed (${error.runtimeType})');
  }
}

/// "Load demo pack" with the app's own ports from [container]: see [installDemoPack].
Future<TestPackResult> loadDemoPack(ProviderContainer container,
        {required List<Directory> folders}) =>
    installDemoPack(
      folders: folders,
      drawings: container.read(sampleDrawingsProvider),
      stories: container.read(sampleStoriesProvider),
      library: container.read(storyLibraryProvider),
      catalog: container.read(figureCatalogProvider),
    );

/// Installs the demo pack of the first of [folders] with a `manifest.json` (Decision 18 of plan
/// replace-real-drawings): a sample pack in the format of the shipped one, read from the folder
/// instead of the app's assets.
/// 1. reads the manifest (none → [TestPackMissing]);
/// 2. checks every listed file's size and SHA-256 and that its path stays inside the folder,
///    and refuses a test pack (`test-` ids belong to "Load test stories"), before anything
///    changes (else [TestPackFailed]);
/// 3. installs it with [installSamples] and a memory that remembers nothing, so what is missing
///    comes in and what is there stays; the shipped pack's memory is left alone;
/// 4. counts its stories whose cast figures are not all in [catalog].
Future<TestPackResult> installDemoPack({
  required List<Directory> folders,
  required SampleDrawings drawings,
  required SampleStories stories,
  required StoryLibrary library,
  required FigureCatalog catalog,
}) async {
  Directory? folder;
  for (final f in folders) {
    if (await File('${f.path}/manifest.json').exists()) {
      folder = f;
      break;
    }
  }
  if (folder == null) {
    return TestPackMissing([for (final f in folders) f.path]);
  }
  final SampleManifest manifest;
  final Map<String, Uint8List> verified;
  try {
    final json =
        jsonDecode(await File('${folder.path}/manifest.json').readAsString());
    manifest = SampleManifest.fromJson(json);
    final test = manifest.ids.where((id) => id.startsWith('test-'));
    if (test.isNotEmpty) {
      return TestPackFailed('a test pack (${test.first})');
    }
    verified = await _verifiedFiles(folder, json);
  } on _Refused catch (refused) {
    return TestPackFailed(refused.reason);
  } on Object catch (error) {
    return TestPackFailed('unreadable pack (${error.runtimeType})');
  }
  try {
    await installSamples(manifest,
        files: (path) async =>
            verified[path] ??
            (throw FileSystemException('not in the pack', path)),
        drawings: drawings,
        stories: stories,
        memory: const _ForgetfulMemory());
    final there = <String>[];
    for (final id in manifest.stories) {
      if (await library.story(StoryId(id)) != null) there.add(id);
    }
    var cannotPlay = 0;
    for (final id in there) {
      if (!await _canPlay(library, catalog, StoryId(id))) cannotPlay++;
    }
    return DemoPackLoaded(
        drawings: manifest.drawings.length,
        stories: there.length,
        cannotPlay: cannotPlay);
  } on Object catch (error) {
    return TestPackFailed('loading failed (${error.runtimeType})');
  }
}

/// Every file the manifest lists, read and checked (size, SHA-256, a path inside [folder]).
Future<Map<String, Uint8List>> _verifiedFiles(
    Directory folder, Object? json) async {
  final files = (json as Map<String, Object?>)['files'];
  if (files is! List<Object?>) throw const _Refused('no file list');
  final root = folder.absolute.uri.normalizePath().path;
  final out = <String, Uint8List>{};
  for (final entry in files) {
    if (entry
        case {
          'path': final String path,
          'bytes': final int size,
          'sha256': final String sha,
        }) {
      final parts = path.split('/');
      if (path.startsWith('/') ||
          path.contains(r'\') ||
          parts.any((p) => p.isEmpty || p == '.' || p == '..')) {
        throw _Refused('a path outside the pack: $path');
      }
      final file = File('${folder.path}/$path');
      if (!file.absolute.uri.normalizePath().path.startsWith(root)) {
        throw _Refused('a path outside the pack: $path');
      }
      final bytes = await file.readAsBytes();
      if (bytes.length != size || sha256.convert(bytes).toString() != sha) {
        throw _Refused('$path does not match the manifest');
      }
      out[path] = bytes;
    } else {
      throw const _Refused('a file entry without path, bytes or sha256');
    }
  }
  return out;
}

/// Whether every figure the cast of the story [id] plays is on this device (the check of
/// [homeSampleStory]).
Future<bool> _canPlay(
    StoryLibrary library, FigureCatalog catalog, StoryId id) async {
  try {
    final story = await library.story(id);
    if (story?.content case ScriptedStory(:final script)) {
      for (final member in script.cast) {
        if (await catalog.figure(FigureId(member.figure.id)) == null) {
          return false;
        }
      }
      return true;
    }
    return false;
  } on Object {
    return false;
  }
}

final class _Refused implements Exception {
  const _Refused(this.reason);

  final String reason;
}

/// A sample memory that remembers nothing: every id of a pack counts as never installed, so
/// what is missing comes back and what is there is left as it is.
final class _ForgetfulMemory implements SampleMemory {
  const _ForgetfulMemory();

  @override
  Future<Set<String>> installed() async => const {};

  @override
  Future<int?> pack() async => null;

  @override
  Future<void> remember(int pack, Set<String> ids) async {}
}
