// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../domain/look_catalog.dart';
import '../domain/look_source.dart';
import 'look_codec.dart';

/// The folder of the bundled definition files (`pubspec.yaml` assets).
const lookAssetDir = 'assets/theater/looks';

/// The look definitions shipped with the app (plan scene-looks, Decision 3): the files of
/// [lookFileNames] in [lookAssetDir], read from the asset [bundle] (default: the app's).
final class BundledLookSource implements LookSource {
  BundledLookSource([AssetBundle? bundle]) : _bundle = bundle;

  final AssetBundle? _bundle;

  @override
  Future<List<LookFile>> files() async {
    final bundle = _bundle ?? rootBundle;
    final notes = <String>[];
    final files = <LookFile>[];
    for (final name in lookFileNames) {
      final String text;
      try {
        text = await bundle.loadString('$lookAssetDir/$name');
      } on Object catch (e) {
        notes.add('$name: not found ($e)');
        continue;
      }
      if (decodeLookFile(name, text, notes: notes) case final file?) {
        files.add(file);
      }
    }
    if (notes.isNotEmpty && files.isNotEmpty) {
      final first = files.first;
      files[0] = LookFile(
          name: first.name,
          version: first.version,
          definitions: first.definitions,
          notes: [...notes, ...first.notes]);
    }
    return files;
  }
}

/// The catalog of [sources] in order (the bundled one first; Decision 3). A source that fails
/// adds nothing. Its notes are printed in debug builds only (no logging of family data: the
/// definitions are the app's own).
Future<LookCatalog> loadLookCatalog(List<LookSource> sources) async {
  final read = <List<LookFile>>[];
  for (final source in sources) {
    try {
      read.add(await source.files());
    } on Object catch (e) {
      debugPrint('looks: a source failed ($e)');
      read.add(const []);
    }
  }
  final catalog = LookCatalog.merge(read);
  if (kDebugMode) {
    for (final note in catalog.notes) {
      debugPrint('looks: $note');
    }
  }
  return catalog;
}

/// The catalog of the definition files' [texts] (name → contents), read at once: for tests and
/// the developer labs, which have the files at hand.
LookCatalog lookCatalogOf(Map<String, String> texts) {
  final notes = <String>[];
  final files = [
    for (final MapEntry(:key, :value) in texts.entries)
      if (decodeLookFile(key, value, notes: notes) case final file?) file,
  ];
  return LookCatalog.merge([
    files,
    if (notes.isNotEmpty)
      [
        LookFile(
            name: 'notes',
            version: lookVersion,
            definitions: const [],
            notes: notes)
      ],
  ]);
}
