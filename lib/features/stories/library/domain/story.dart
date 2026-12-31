// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math';

import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/script/script.dart';

import '../../stage_sets/stage_sets_model.dart' show StageSetId;
import 'own_line.dart';
import 'story_audience.dart';

/// Id of a story in the story library.
extension type const StoryId(String value) {}

/// A new story id: 32 random hex digits, like every id the app makes.
String newStoryId([Random? random]) {
  final source = random ?? Random.secure();
  return [
    for (var i = 0; i < 16; i++)
      source.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();
}

/// The language a story in [language] is translated into (plan versions-and-translation, German
/// and English only): English for a German story (and any other), German for an English one.
String translationTargetOf(String language) => language == 'en' ? 'de' : 'en';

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
    this.audience = StoryAudience.child,
    this.extras = JsonExtras.empty,
    this.documentExtras = JsonExtras.empty,
    this.newerFormatVersion,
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

  /// Who the story was written for (format v5); [StoryAudience.child] for every story written
  /// before the audience setting.
  final StoryAudience audience;

  /// Unknown keys of the stored story object, written back unchanged (ADR-0026; format v4).
  final JsonExtras extras;

  /// Unknown keys of the stored document's envelope (beside `format`, `version` and `story`).
  final JsonExtras documentExtras;

  /// The storage format version of a story made by a newer app version, read as far as this
  /// version understands it (ADR-0026, rule 2); null for a story of this version or older. It
  /// is written back with this version so the story is never downgraded.
  final int? newerFormatVersion;

  /// Whether a newer app version made the story ("some things may be missing").
  bool get madeByNewerVersion => newerFormatVersion != null;

  /// Every figure the story uses, in order of first appearance. Unmodifiable.
  Set<FigureRef> get figures => content.figures;

  /// This story with the given fields changed; everything else, what this version doesn't know
  /// included ([extras], [documentExtras], [newerFormatVersion]), stays.
  Story copyWith({
    StoryId? id,
    String? title,
    String? language,
    DateTime? createdAt,
    DateTime? updatedAt,
    List<String>? tags,
    Iterable<SystemMark>? marks,
    List<DrawingRef>? sources,
    ResourceOrigin? origin,
    StoryId? Function()? basedOn,
    StoryBrief? Function()? brief,
    StoryContent? content,
    StoryAudience? audience,
  }) =>
      Story(
        id: id ?? this.id,
        title: title ?? this.title,
        language: language ?? this.language,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        tags: tags ?? this.tags,
        marks: marks ?? this.marks,
        sources: sources ?? this.sources,
        origin: origin ?? this.origin,
        basedOn: basedOn == null ? this.basedOn : basedOn(),
        brief: brief == null ? this.brief : brief(),
        content: content ?? this.content,
        audience: audience ?? this.audience,
        extras: extras,
        documentExtras: documentExtras,
        newerFormatVersion: newerFormatVersion,
      );

  /// This story with [content] instead of its own (the story editor's edits, "Play from this
  /// scene"); every other field stays.
  Story withContent(StoryContent content) => copyWith(content: content);
}

/// What the family asked the writer for (format v3): kept with the saved story so a later change
/// round or "write again" works from it. Kept on the device only; whether a `.story` export
/// carries it is the sharing plan's decision.
///
/// [tone], [genre] and [seed] are the ids of the writer's modifier list as plain strings: an id
/// the app no longer knows is kept and shown as it is. [ownLines] are the family's own lines,
/// each with its speaker (ADR-0043, format v8), word for word, in order. Immutable: the constructor copies its lists.
class StoryBrief {
  StoryBrief({
    this.prompt,
    List<OwnLine> ownLines = const [],
    this.tone,
    this.genre,
    this.seed,
    List<StageSetId> stageSets = const [],
    List<FigureRef> figures = const [],
    this.everyonePlays = false,
    List<FigureRef> leftOut = const [],
    this.extras = JsonExtras.empty,
  })  : ownLines = List.unmodifiable(ownLines),
        stageSets = List.unmodifiable(stageSets),
        figures = List.unmodifiable(figures),
        leftOut = List.unmodifiable(leftOut);

  /// The family's wish, typed or dictated; null = none.
  final String? prompt;

  /// The family's own lines, each said by its speaker and kept word for word; empty = the
  /// writer writes every line.
  final List<OwnLine> ownLines;

  final String? tone;
  final String? genre;
  final String? seed;

  /// The stage sets and figures the family chose as the story's inputs, in its order.
  final List<StageSetId> stageSets;
  final List<FigureRef> figures;

  /// "Everyone plays" (ADR-0035, format v7): the family asked that every figure of the story's
  /// material that can act or move is on stage at least once (it need not speak). False: not
  /// asked. The rule that reads it is `stories/writing`'s (`requiredCast`).
  final bool everyonePlays;

  /// The figures the family left out of "Everyone plays" by a tap, in its order; empty when
  /// nobody was left out. Kept also while [everyonePlays] is off.
  final List<FigureRef> leftOut;

  /// Unknown keys of the stored brief, written back unchanged (ADR-0026; format v4).
  final JsonExtras extras;

  /// Whether every text is within [StoryBriefLimits] (checked when a brief is saved).
  bool get withinLimits {
    bool fits(String text, int max) => text.runes.length <= max;
    final prompt = this.prompt;
    return (prompt == null || fits(prompt, StoryBriefLimits.maxPromptLength)) &&
        ownLines.length <= StoryBriefLimits.maxOwnLines &&
        ownLines.every((line) =>
            fits(line.text, StoryBriefLimits.maxLineLength) &&
            line.speaker.figures.length <= StoryBriefLimits.maxLineSpeakers &&
            line.speaker.figures.every(
                (f) => fits(f.name, StoryBriefLimits.maxSpeakerNameLength)));
  }
}

/// Stored text limits of a [StoryBrief], in Unicode code points: a safe margin above what the
/// prompt screen lets a family enter.
abstract final class StoryBriefLimits {
  static const int maxPromptLength = 2000;
  static const int maxLineLength = 2000;
  static const int maxOwnLines = 100;

  /// The most figures a line's speaker names ("one of these"), and a name's length.
  static const int maxLineSpeakers = 20;
  static const int maxSpeakerNameLength = 200;
}

/// What a story consists of. Sealed: each kind defines its own figures and is a variant in the
/// storage format.
sealed class StoryContent {
  const StoryContent();

  /// Every figure the content uses, in order of first appearance. Unmodifiable.
  Set<FigureRef> get figures;

  /// Scripted content with [script], keeping what this version doesn't know of this content
  /// (ADR-0026).
  ScriptedStory withScript(StoryScript script) => switch (this) {
        ScriptedStory(:final extras) => ScriptedStory(script, extras: extras),
      };
}

/// A story told by a script.
///
/// Holds the raw [StoryScript], not a `ValidScript`: a stored story that breaks a later, tighter
/// limit still loads and can be repaired. Rules are checked at save and at play (ADR-0006).
final class ScriptedStory extends StoryContent {
  const ScriptedStory(this.script, {this.extras = JsonExtras.empty});

  final StoryScript script;

  /// Unknown keys of the stored content object, written back unchanged (ADR-0026; format v4).
  final JsonExtras extras;

  /// Cast figures in cast order, then per scene: its placements' own figures, the canvas items
  /// of its backdrop, then of its travel tile, then the figures its steps name (in step order):
  /// the figures transformations turn roles into, lighting steps aim at (format v5) and custom
  /// particles fly as sprites.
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

  static void _addTarget(Set<FigureRef> found, LightTarget? target) {
    if (target case FigureTarget(:final figure)) found.add(figure);
  }

  static void _addTransforms(Set<FigureRef> found, List<TimelineStep> steps) {
    for (final step in steps) {
      switch (step) {
        case TransformStep(:final to):
          found.add(to);
        case GlowStep(:final target) || FocusStep(:final target):
          _addTarget(found, target);
        case LightStep(:final from, :final to):
          _addTarget(found, from);
          _addTarget(found, to);
        case ParticlesStep(:final from, :final to, :final spec):
          _addTarget(found, from);
          _addTarget(found, to);
          if (spec?.sprite case final sprite?) found.add(sprite);
        case WashStep(:final spec):
          _addTarget(found, spec.target);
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
