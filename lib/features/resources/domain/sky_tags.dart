// SPDX-License-Identifier: AGPL-3.0-or-later

import 'tag_set.dart';

/// What kind of sky thing a drawn figure is (plan drawn-clouds): open for later kinds (a drawn
/// star field) without a format. A drawn rainbow is no sky kind: the scan names it with the
/// light word `rainbow` ([TagCategory.lightsource]).
enum SkyKind {
  /// A drawn cloud: the stage darkens it with rain and storm and lets the wind move it.
  cloud,
}

/// The one reading of "this is a cloud" (plan drawn-clouds, Decision 1): the open
/// [TagCategory.kind] words the AI scan already answers (`[nature, cloud]`) and the family may
/// edit. `drawings` (the clouds a plate still shows), `stories` (a stage set screen's cloud
/// figures) and `theater` (a figure played by the script) read it, so ADR-0020's admission rule
/// holds, as for `LightTags`.
///
/// A kind word names a cloud when its last word ends in `cloud` or `clouds` (`cloud`, `Clouds`,
/// `rain cloud`, `storm-cloud`, `thundercloud`), or, for a family that typed it in German, in
/// `wolke` or `wolken`; `cloudberry` and `sheep` name none.
abstract final class SkyTags {
  static final _cloud = RegExp(r'(cloud|clouds|wolke|wolken)$');
  static final _separators = RegExp(r'[\s_\-]+');

  /// The sky kind of [tags] (its kind words); null for none, or no tags.
  static SkyKind? of(TagSet? tags) => tags == null
      ? null
      : fromKindWords(tags.words[TagCategory.kind] ?? const []);

  /// The sky kind the kind words [words] name (the first that names one); null for none.
  static SkyKind? fromKindWords(Iterable<String> words) {
    for (final word in words) {
      final parts = word.trim().toLowerCase().split(_separators)
        ..removeWhere((p) => p.isEmpty);
      if (parts.isNotEmpty && _cloud.hasMatch(parts.last)) return SkyKind.cloud;
    }
    return null;
  }
}
