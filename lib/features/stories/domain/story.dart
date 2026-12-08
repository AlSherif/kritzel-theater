// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/story_script/story_script.dart';

/// Id of a story in the story library.
extension type const StoryId(String value) {}

/// A story: metadata plus its content (ADR-0003).
///
/// Immutable: the constructor copies [tags]. It knows no wire format; the storage format is a
/// serializer in `stories/data` (ADR-0006).
class Story {
  Story({
    required this.id,
    required this.title,
    required this.language,
    required this.createdAt,
    required this.updatedAt,
    List<String> tags = const [],
    required this.content,
  }) : tags = List.unmodifiable(tags);

  final StoryId id;

  final String title;

  /// BCP 47 tag of the story text, e.g. "de", "en".
  final String language;

  /// When the story was created. The storage codec stores and returns UTC.
  final DateTime createdAt;

  /// When the story was last changed. The storage codec stores and returns UTC.
  final DateTime updatedAt;

  /// Tags for search.
  final List<String> tags;

  final StoryContent content;

  /// Every figure the story uses, in order of first appearance. Unmodifiable.
  Set<FigureRef> get figures => content.figures;
}

/// What a story consists of. Sealed: each kind defines its own figures and is a variant in the
/// storage format.
sealed class StoryContent {
  const StoryContent();

  /// Every figure the content uses, in order of first appearance. Unmodifiable.
  Set<FigureRef> get figures;
}

/// A story told by a script.
///
/// Holds the raw [StoryScript], not a `ValidScript`: a stored story that breaks a later, tighter
/// limit still loads and can be repaired. Rules are checked at save and at play (ADR-0006).
final class ScriptedStory extends StoryContent {
  const ScriptedStory(this.script);

  final StoryScript script;

  /// Cast figures in cast order, then per scene the canvas items of its backdrop, then of its
  /// travel tile.
  @override
  Set<FigureRef> get figures {
    final found = <FigureRef>{}; // insertion-ordered (LinkedHashSet)
    for (final member in script.cast) {
      found.add(member.figure);
    }
    for (final scene in script.scenes) {
      _addItems(found, scene.backdrop);
      final travel = scene.travel;
      if (travel != null) _addItems(found, travel.tile);
    }
    return Set.unmodifiable(found);
  }

  static void _addItems(Set<FigureRef> found, Backdrop backdrop) {
    switch (backdrop) {
      case ImageBackdrop():
        break;
      case CanvasBackdrop(:final items):
        for (final item in items) {
          found.add(item.figure);
        }
    }
  }
}
