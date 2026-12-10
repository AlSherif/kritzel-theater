// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math';

/// Id of a stored drawing. `stories` maps it to a `DrawingRef` with the same string.
extension type const DrawingId(String value) {}

/// Id of a stored figure. `stories` maps it to a `FigureRef` with the same string.
extension type const FigureId(String value) {}

/// Id of a saved backdrop (ADR-0013).
extension type const BackdropId(String value) {}

/// Id of an item in a saved backdrop: random, kept across edits, new in a copy (ADR-0013), so a
/// later script step can address one item (live layers, M6).
extension type const BackdropItemId(String value) {}

/// A new 128-bit random id as 32 lowercase hex characters, from [random] (default
/// `Random.secure()`). No uuid dependency: the ids only need to be unique on this device and
/// safe as file names.
String newRandomId([Random? random]) {
  final source = random ?? Random.secure();
  final buffer = StringBuffer();
  for (var i = 0; i < 16; i++) {
    buffer.write(source.nextInt(256).toRadixString(16).padLeft(2, '0'));
  }
  return buffer.toString();
}
