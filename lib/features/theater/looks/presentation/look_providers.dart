// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/bundled_look_source.dart';
import '../domain/look_catalog.dart';

/// The theater's look definitions (plan scene-looks, Decision 3): the bundled files, read once
/// per app run. The stage reads it before a show starts; the writer through
/// `TheaterLookVocabulary`.
final lookCatalogProvider = FutureProvider<LookCatalog>(
    (ref) => loadLookCatalog([BundledLookSource()]));
