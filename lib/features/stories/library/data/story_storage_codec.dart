// SPDX-License-Identifier: AGPL-3.0-or-later

/// The versioned storage format of a [Story] (ADR-0006, ADR-0022, ADR-0026): the JSON of saved
/// stories and of the story inside a `.story` bundle. Schemas: `schema/story.v4.schema.json`
/// (written now), `schema/story.v3.schema.json`, `v2` and `v1` (read through the migrations
/// v1 → v2 → v3 → v4).
///
/// Rules: every known key is written and required on read (nullable ones as `null`), no model
/// defaults are filled in. From version 4 on (ADR-0026) an unknown key is kept in its object's
/// `extras` and written back unchanged, a step of an unknown type is kept as an [OpaqueStep],
/// system marks are open words, and an unknown mood or style plays as the default and is
/// written back as read; documents of versions 1 to 3 are read as strictly as before (an unknown
/// key or value is rejected). A document of a newer version is read as far as this version
/// understands it ([Story.newerFormatVersion]): a known step that doesn't read becomes an
/// [OpaqueStep], anything else that doesn't read rejects it as [StoryFormatProblem.newerVersion].
/// Decoding checks shape and types only; script rules belong to `validateScript`, at save and
/// at play.
library;

import '../domain/story.dart';
import 'story_format_json.dart';
import 'story_format_migrations.dart';
import 'story_format_reader.dart';
import 'story_format_writer.dart';

export 'story_format_json.dart'
    show
        StoryFormatException,
        StoryFormatProblem,
        storyFormatId,
        storyFormatVersion;

/// Encodes [story] in the current storage format as a JSON value tree (for `jsonEncode`).
///
/// Throws [ArgumentError] naming the path for a value JSON or the format can't hold: a non-finite
/// number or a color outside 32-bit ARGB.
///
/// A story of a newer version ([Story.newerFormatVersion]) is written with that version, never
/// downgraded (ADR-0026).
Map<String, Object?> encodeStory(Story story) => withExtras({
      'format': storyFormatId,
      'version': story.newerFormatVersion ?? storyFormatVersion,
      'story': StoryFormatWriter().story(story, r'$.story'),
    }, story.documentExtras);

/// Decodes a storage document as returned by `jsonDecode`, migrating older versions.
///
/// Throws [StoryFormatException] at the first problem found.
Story decodeStory(Object? json) {
  if (json is! Map<String, Object?>) {
    throw const StoryFormatException(
        StoryFormatProblem.notAStory, r'$', 'expected a JSON object');
  }
  if (json['format'] != storyFormatId) {
    throw const StoryFormatException(StoryFormatProblem.notAStory, r'$.format',
        'not a $storyFormatId document');
  }
  final version = asInt(json['version']);
  if (version == null) {
    throw const StoryFormatException(
        StoryFormatProblem.invalid, r'$.version', 'expected an integer');
  }
  if (version < 1) {
    throw const StoryFormatException(
        StoryFormatProblem.invalid, r'$.version', 'expected a version >= 1');
  }
  if (version > storyFormatVersion) {
    // Read as far as this version understands it (ADR-0026, rule 2).
    try {
      return StoryFormatReader(strict: false, newerVersion: version)
          .document(json);
    } on StoryFormatException catch (e) {
      throw StoryFormatException(StoryFormatProblem.newerVersion, e.path,
          'written by a newer app version: ${e.message}');
    }
  }
  return StoryFormatReader(
          strict: version < 4,
          newerVersion: null,
          fromVersion: version < storyFormatVersion ? version : null)
      .document(migrateStory(json, version));
}
