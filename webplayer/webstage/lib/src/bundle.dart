// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:typed_data';

import 'package:kritzel_theater/features/stories/stories_model.dart';

import 'stage_pack.dart';
import 'story_index.dart';

/// Reads a bundle file by its path relative to the page.
typedef BundleFetch = Future<Uint8List> Function(String path);

/// The bundle beside the player page (`bundle/`): its index, the stories and their packs,
/// fetched once each (plan web-stage-spike, Decision 9).
final class FetchedBundle {
  FetchedBundle(this._fetch, {this.root = 'bundle/'});

  final BundleFetch _fetch;

  /// The bundle's folder relative to the page, with a trailing slash.
  final String root;

  final _packs = <String, Future<StagePack>>{};

  Future<Map<String, Object?>> _json(String path) async =>
      jsonDecode(utf8.decode(await _fetch('$root$path')))
          as Map<String, Object?>;

  /// The bundle's story index.
  Future<StoryIndex> index() async =>
      StoryIndex.fromJson(await _json('index.json'));

  /// The story [entry] names, as stored (its screens resolved by the builder).
  Future<Story> story(IndexedStory entry) async =>
      decodeStory(await _json(entry.file));

  /// The pictures of [entry]'s stage.
  Future<FetchedBundleImages> images(IndexedStory entry) async =>
      FetchedBundleImages([
        for (final path in entry.packs)
          await (_packs[path] ??= _json(path)
              .then(StagePack.fromJson)
              .catchError((Object e, StackTrace st) {
            // A failed fetch is tried again at the next Play, not kept.
            _packs.remove(path);
            return Future<StagePack>.error(e, st);
          })),
      ]);
}

/// The stage's pictures port in the browser (plan web-stage-spike, Decision 6): the answers the
/// app's own `TheaterImages` gave on the host, read from the story's fetched packs.
final class FetchedBundleImages extends PackImages {
  FetchedBundleImages(super.packs);
}

/// [story]'s script as the stage plays it: validated by `stories`' rules ([validateScript]),
/// as the app plays only a [ValidScript]; the issues' kinds otherwise.
({ValidScript? script, List<String> issues}) playableScript(Story story) {
  final content = story.content;
  if (content is! ScriptedStory) {
    return (script: null, issues: const ['not a scripted story']);
  }
  return switch (validateScript(content.script)) {
    ValidScript() && final valid => (script: valid, issues: const <String>[]),
    InvalidScript(:final issues) => (
        script: null,
        issues: [for (final i in issues) i.kind.name],
      ),
  };
}
