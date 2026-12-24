// SPDX-License-Identifier: AGPL-3.0-or-later

import 'tag_set.dart';

/// The one reading of the light and glow words (review "Lighting & looks", F2): what kind of
/// light something is and how it glows. The same words describe a figure (its tags) and a
/// drawing (the light findings its plate keeps), and `drawings`, `stories` and `theater` read
/// them; this is that reading, so ADR-0020's admission rule holds ("identical for at least two
/// kinds of resources").
///
/// [kind] is the first light word ([TagCategory.lightsource]: `sun`, `moon`, …, `other_light`, or a
/// word outside the list, kept as stored); [glow] are the glow words as stored
/// ([TagCategory.glow]: [optionalWord] and a colour hint). What a kind does on the stage (how a
/// sun glows) is the theater's rule, not this value's.
final class LightTags {
  LightTags(this.kind, {List<String> glow = const []})
      : glow = List.unmodifiable(glow);

  /// The glow word for "it glows only when the story says so".
  static const optionalWord = 'optional';

  /// The light words of [tags]; null when [tags] holds no light word.
  static LightTags? of(TagSet? tags) => tags == null
      ? null
      : fromWords(tags.words[TagCategory.lightsource] ?? const [],
          tags.words[TagCategory.glow] ?? const []);

  /// The light words of a finding's [light] and [glow] word lists (a scan finding keeps them
  /// apart); null when [light] is empty.
  static LightTags? fromWords(List<String> light, List<String> glow) =>
      light.isEmpty ? null : LightTags(light.first, glow: glow);

  final String kind;
  final List<String> glow;

  /// Whether it glows only when the story says so.
  bool get optional => glow.contains(optionalWord);

  /// Its colour hint (the first glow word that isn't [optionalWord]); null for none.
  String? get colour => glow.where((w) => w != optionalWord).firstOrNull;

  @override
  bool operator ==(Object other) =>
      other is LightTags &&
      other.kind == kind &&
      other.glow.length == glow.length &&
      _sameWords(other.glow, glow);

  static bool _sameWords(List<String> a, List<String> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(kind, Object.hashAll(glow));

  @override
  String toString() => 'LightTags($kind $glow)';
}
