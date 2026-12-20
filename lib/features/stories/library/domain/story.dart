// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/script/script.dart';

import '../../stage_sets/stage_sets.dart' show StageSetId;

/// Id of a story in the story library.
extension type const StoryId(String value) {}

/// A story: metadata plus its content (ADR-0003).
///
/// Immutable: the constructor copies [tags], [marks] and [sources]. It knows no wire format; the
/// storage format is a serializer in `stories/data` (ADR-0006).
class Story {
  Story({
    required this.id,
    required this.title,
    required this.language,
    required this.createdAt,
    required this.updatedAt,
    List<String> tags = const [],
    Iterable<SystemMark> marks = const [],
    List<DrawingRef> sources = const [],
    this.origin = ResourceOrigin.madeHere,
    this.basedOn,
    this.brief,
    required this.content,
  })  : tags = List.unmodifiable(tags),
        marks = SystemMark.sorted(marks),
        sources = List.unmodifiable(sources);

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

  /// The app's own marks on the story (a draft, a sample), apart from [tags]: by name, each
  /// once ([SystemMark.sorted]).
  final List<SystemMark> marks;

  /// The drawings the story was made from (for its card), in the family's order; may be empty.
  final List<DrawingRef> sources;

  /// Where the story came from (ADR-0022).
  final ResourceOrigin origin;

  /// The story this one was made from ("Make a new story from this"); null for a first
  /// version. Version numbers are derived from this chain (`versionOf`), never stored.
  final StoryId? basedOn;

  /// What the story was written from, for a later change round or a new version; null for
  /// imported, sample and older stories. Kept on the device.
  final StoryBrief? brief;

  final StoryContent content;

  /// Every figure the story uses, in order of first appearance. Unmodifiable.
  Set<FigureRef> get figures => content.figures;

  /// This story with [content] instead of its own (the story editor's edits, "Play from this
  /// scene"); every other field stays.
  Story withContent(StoryContent content) => Story(
        id: id,
        title: title,
        language: language,
        createdAt: createdAt,
        updatedAt: updatedAt,
        tags: tags,
        marks: marks,
        sources: sources,
        origin: origin,
        basedOn: basedOn,
        brief: brief,
        content: content,
      );
}

/// What the family asked the writer for (format v3): kept with the saved story so a later change
/// round or "write again" works from it. Kept on the device only; whether a `.story` export
/// carries it is the sharing plan's decision.
///
/// [tone], [genre] and [seed] are the ids of the writer's modifier list as plain strings: an id
/// the app no longer knows is kept and shown as it is. [ownLines] are the family's own lines,
/// word for word, in order. Immutable: the constructor copies its lists.
class StoryBrief {
  StoryBrief({
    this.prompt,
    List<String> ownLines = const [],
    this.tone,
    this.genre,
    this.seed,
    List<StageSetId> stageSets = const [],
    List<FigureRef> figures = const [],
  })  : ownLines = List.unmodifiable(ownLines),
        stageSets = List.unmodifiable(stageSets),
        figures = List.unmodifiable(figures);

  /// The family's wish, typed or dictated; null = none.
  final String? prompt;

  /// The family's own lines (`Name: line`), each kept word for word; empty = the writer writes
  /// every line.
  final List<String> ownLines;

  final String? tone;
  final String? genre;
  final String? seed;

  /// The stage sets and figures the family chose as the story's inputs, in its order.
  final List<StageSetId> stageSets;
  final List<FigureRef> figures;

  /// Whether every text is within [StoryBriefLimits] (checked when a brief is saved).
  bool get withinLimits {
    bool fits(String text, int max) => text.runes.length <= max;
    final prompt = this.prompt;
    return (prompt == null || fits(prompt, StoryBriefLimits.maxPromptLength)) &&
        ownLines.length <= StoryBriefLimits.maxOwnLines &&
        ownLines.every((line) => fits(line, StoryBriefLimits.maxLineLength));
  }
}

/// Stored text limits of a [StoryBrief], in Unicode code points: a safe margin above what the
/// prompt screen lets a family enter.
abstract final class StoryBriefLimits {
  static const int maxPromptLength = 2000;
  static const int maxLineLength = 2000;
  static const int maxOwnLines = 100;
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

  /// Cast figures in cast order, then per scene: its placements' own figures, the canvas items
  /// of its backdrop, then of its travel tile, then the figures its transformations turn roles
  /// into (in step order).
  @override
  Set<FigureRef> get figures {
    final found = <FigureRef>{}; // insertion-ordered (LinkedHashSet)
    for (final member in script.cast) {
      found.add(member.figure);
    }
    for (final scene in script.scenes) {
      for (final placement in scene.onStage) {
        if (placement.figure case final figure?) found.add(figure);
      }
      _addItems(found, scene.backdrop);
      final travel = scene.travel;
      if (travel != null) _addItems(found, travel.tile);
      _addTransforms(found, [...?travel?.during, ...scene.timeline]);
    }
    return Set.unmodifiable(found);
  }

  static void _addTransforms(Set<FigureRef> found, List<TimelineStep> steps) {
    for (final step in steps) {
      switch (step) {
        case TransformStep(:final to):
          found.add(to);
        case TogetherStep(:final steps):
          _addTransforms(found, steps);
        default:
          break;
      }
    }
  }

  static void _addItems(Set<FigureRef> found, Backdrop backdrop) {
    switch (backdrop) {
      case ImageBackdrop() || ScreenBackdrop():
        break;
      case CanvasBackdrop(:final items):
        for (final item in items) {
          found.add(item.figure);
        }
    }
  }
}
