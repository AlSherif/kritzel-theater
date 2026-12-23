// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/bundled_look_source.dart';
import '../domain/look_catalog.dart';

LookCatalog? _bundled;

/// The theater's bundled look definitions (plan scene-looks, Decision 3), read once per app run
/// and kept: [lookCatalogProvider]'s loader. Keeps the catalog, not the Future: a Future kept
/// across zones (one widget test's) would never complete in another.
Future<LookCatalog> _bundledLookCatalog() async =>
    _bundled ??= await loadLookCatalog([BundledLookSource()]);

/// The theater's look definitions (the bundled files; a test overrides it): the one way to them
/// (review "Lighting & looks", F5). The stage reads it before a show starts, the stage
/// settings' preview through its caller, and the writer's vocabulary through
/// `TheaterLookVocabulary.of`, which the app shell wires.
final lookCatalogProvider =
    FutureProvider<LookCatalog>((ref) => _bundledLookCatalog());
