// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/bundled_look_source.dart';
import '../domain/look_catalog.dart';

LookCatalog? _bundled;

/// The theater's bundled look definitions (plan scene-looks, Decision 3), read once per app run
/// and kept: the stage settings' preview and the writer's vocabulary read them directly, the
/// theater screen through [lookCatalogProvider]. Keeps the catalog, not the Future: a Future
/// kept across zones (one widget test's) would never complete in another.
Future<LookCatalog> bundledLookCatalog() async =>
    _bundled ??= await loadLookCatalog([BundledLookSource()]);

/// The theater's look definitions for a show (the bundled files; a test overrides it). The
/// stage reads it before a show starts.
final lookCatalogProvider =
    FutureProvider<LookCatalog>((ref) => bundledLookCatalog());
