// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

/// Reads one file of the app's sample pack (plan sample-stories, Decision 2): the bytes at
/// [path], relative to the folder the composition root hands to an owner (each owner reads only
/// its own folder of the pack, in its own formats). Throws when the file is missing.
///
/// Shared by every kind of resource that ships samples (drawings, figures and plates; stage
/// sets, screens and stories), each installed by its owner from the pack (ADR-0004).
typedef SampleFiles = Future<Uint8List> Function(String path);
