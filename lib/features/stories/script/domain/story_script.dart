// SPDX-License-Identifier: AGPL-3.0-or-later

import 'backdrop.dart';
import 'json_extras.dart';
import 'scene_look.dart';
import 'script_limits.dart';
import 'timeline_step.dart';

/// A story script: cast plus scenes, played in order.
///
/// The model is deeply immutable: constructors copy the lists they get. It knows no wire format:
/// JSON formats and their versions are serializers in `stories` (ADR-0003). The theater plays a
/// script only after `validateScript` has turned it into a `ValidScript`.
class StoryScript {
  StoryScript({
    required List<CastMember> cast,
    required List<Scene> scenes,
    this.mood = StoryMood.cheerful,
    this.style = StoryStyle.paper,
    this.look = StoryLook.plain,
    this.opening = Change.opening,
    this.closing = Change.closing,
    this.extras = JsonExtras.empty,
  })  : cast = List.unmodifiable(cast),
        scenes = List.unmodifiable(scenes);

  /// Characters that appear in the story. The narrator is not a cast member.
  final List<CastMember> cast;

  /// Scenes, played in order.
  final List<Scene> scenes;

  /// How the story feels: the pace, easing and darkness of its effects (ADR-0022).
  final StoryMood mood;

  /// How its effects are drawn (ADR-0022).
  final StoryStyle style;

  /// The story's mood look and season (format v5); a scene may override them.
  final StoryLook look;

  /// How the show opens from dark (format v5; never a cross-fade). The first scene's own
  /// transition is covered by it and not played.
  final Change opening;

  /// How the show ends: to dark, staying dark until the player leaves (format v5; never a
  /// cross-fade).
  final Change closing;

  /// A copy with the given fields changed; the lists and everything this version doesn't know
  /// stay.
  StoryScript copyWith({
    List<CastMember>? cast,
    List<Scene>? scenes,
    StoryMood? mood,
    StoryStyle? style,
    StoryLook? look,
    Change? opening,
    Change? closing,
  }) =>
      StoryScript(
        cast: cast ?? this.cast,
        scenes: scenes ?? this.scenes,
        mood: mood ?? this.mood,
        style: style ?? this.style,
        look: look ?? this.look,
        opening: opening ?? this.opening,
        closing: closing ?? this.closing,
        extras: extras,
      );

  /// Unknown keys of this object as read, written back unchanged (ADR-0026; format v4).
  final JsonExtras extras;
}

/// How a story feels; sets the speed, easing and darkness of its stage and figure effects
/// (effects spike: calm slower and smooth, exciting faster with overshoot, spooky-but-kind darker
/// without fast flicker). Open for the story modifiers spike.
enum StoryMood { calm, cheerful, exciting, spookyButKind }

/// The look the writer picked for a story's effects: paper ([paper], the default) or crayon
/// ([crayon]). Kept in the format; the stage has one look and ignores it (plan effect-looks).
enum StoryStyle { paper, crayon }

/// A role in the story, played by a figure from the drawings library.
class CastMember {
  const CastMember({
    required this.id,
    required this.name,
    required this.figure,
    this.voice = Voice.standard,
    this.extras = JsonExtras.empty,
  });

  /// Id of the role inside this script (e.g. "dragon"); steps refer to the role by it.
  final RoleId id;

  /// Display name in the story language, used in captions. A role keeps its name when its figure
  /// is swapped.
  final String name;

  final FigureRef figure;

  final Voice voice;

  /// Unknown keys of this object as read, written back unchanged (ADR-0026; format v4).
  final JsonExtras extras;
}

/// Voice settings of a role, relative to the device default. The theater maps them to its voice
/// source.
class Voice {
  const Voice(
      {this.pitch = 1.0, this.speed = 1.0, this.extras = JsonExtras.empty});

  static const standard = Voice();

  /// Pitch multiplier (1.0 = device default).
  final double pitch;

  /// Speaking-rate multiplier (1.0 = device default).
  final double speed;

  /// Unknown keys of this object as read, written back unchanged (ADR-0026; format v4).
  final JsonExtras extras;
}

/// One scene of the story.
///
/// Played as: [transition] → [travel] (if any) → [timeline]. Stage state starts from [onStage];
/// the travel's `during` steps, then the [timeline] steps change it.
class Scene {
  Scene({
    required this.id,
    this.transition = Change.between,
    SceneLook? look,
    Backdrop? backdrop,
    List<Placement> onStage = const [],
    this.travel,
    List<TimelineStep> timeline = const [],
    this.stageWish,
    this.extras = JsonExtras.empty,
  })  : look = look ?? SceneLook.plain,
        backdrop = backdrop ?? Backdrop.paper,
        onStage = List.unmodifiable(onStage),
        timeline = List.unmodifiable(timeline);

  final String id;

  /// How this scene is entered from the scene before. The first scene's transition is covered
  /// by the story's opening and not played.
  final SceneTransition transition;

  /// The scene's weather, time of day and lights (format v5).
  final SceneLook look;

  /// The static backdrop the interaction takes place on (empty paper when not given).
  final Backdrop backdrop;

  /// Roles on stage when the scene starts.
  final List<Placement> onStage;

  /// Optional scrolling travel that opens the scene and stops on [backdrop].
  final Travel? travel;

  /// The scene's steps, played in order after the travel.
  final List<TimelineStep> timeline;

  /// What the writer wished the stage showed that the format can't express (thunder, a rainbow,
  /// props the drawing should show): free text, kept with the story, never played.
  final String? stageWish;

  /// Unknown keys of this object as read, written back unchanged (ADR-0026; format v4).
  final JsonExtras extras;

  /// This scene with the given fields changed; everything else, what this version doesn't know
  /// included, stays.
  Scene copyWith({
    SceneTransition? transition,
    SceneLook? look,
    Backdrop? backdrop,
    List<Placement>? onStage,
    Travel? Function()? travel,
    List<TimelineStep>? timeline,
    String? Function()? stageWish,
  }) =>
      Scene(
        id: id,
        transition: transition ?? this.transition,
        look: look ?? this.look,
        backdrop: backdrop ?? this.backdrop,
        onStage: onStage ?? this.onStage,
        travel: travel == null ? this.travel : travel(),
        timeline: timeline ?? this.timeline,
        stageWish: stageWish == null ? this.stageWish : stageWish(),
        extras: extras,
      );
}

/// Where a role stands when a scene starts, at which size and with which figure.
class Placement {
  const Placement({
    required this.role,
    required this.at,
    this.facing = Facing.right,
    this.scale = 1.0,
    this.figure,
    this.extras = JsonExtras.empty,
  });

  final RoleId role;
  final StagePoint at;
  final Facing facing;

  /// Size relative to the figure's base size ([ScriptLimits.minScale]..[ScriptLimits.maxScale]).
  /// The figure keeps it while it pans and travels, until a `ScaleStep` changes it (a role that
  /// enters later comes at its `EnterStep.scale`).
  final double scale;

  /// The role's figure in this scene (a transformed character); null = its cast figure.
  final FigureRef? figure;

  /// Unknown keys of this object as read, written back unchanged (ADR-0026; format v4).
  final JsonExtras extras;

  /// Value equality, so an edit that puts back what is there is no edit (review D5).
  @override
  bool operator ==(Object other) =>
      other is Placement &&
      other.role == role &&
      other.at == at &&
      other.facing == facing &&
      other.scale == scale &&
      other.figure == figure &&
      other.extras == extras;

  @override
  int get hashCode => Object.hash(role, at, facing, scale, figure, extras);
}

/// A point on the fixed-aspect stage, normalized: both coordinates 0..1 inclusive.
class StagePoint {
  const StagePoint(this.x, this.y, {this.extras = JsonExtras.empty});

  /// Horizontal centre of the figure; 0 = left edge, 1 = right edge.
  final double x;

  /// Foot line of the figure; 0 = top, 1 = bottom.
  final double y;

  /// Unknown keys of this object as read, written back unchanged (ADR-0026; format v4).
  final JsonExtras extras;

  /// Value equality (review D5).
  @override
  bool operator ==(Object other) =>
      other is StagePoint &&
      other.x == x &&
      other.y == y &&
      other.extras == extras;

  @override
  int get hashCode => Object.hash(x, y, extras);

  @override
  String toString() => 'StagePoint($x, $y)';
}

/// The way a figure looks on stage ("looks left/right"), however its sprite is drawn: the theater
/// turns the sprite by the orientation it gets with it (ADR-0012). Until 2026-12-10 it meant
/// "sprite as is / mirrored"; both meanings agree for sprites drawn looking right, and no stored
/// story existed then, so the storage format kept its version.
///
/// [asDrawn] shows the sprite as it is drawn, not turned (a figure drawn from above or from the
/// front that hasn't moved yet); once the figure walks, the display rule applies as for left and
/// right (ADR-0022).
enum Facing { left, right, asDrawn }

/// A side of the stage (the side a figure effect such as a bow or a fall goes to).
enum StageSide { left, right }

/// A direction the camera pans or a travel goes (the figures appear to move toward it), or the
/// way a role enters from or exits toward (format v3).
enum StageDirection { left, right, up, down }

/// Id of a role inside one script.
extension type const RoleId(String value) {}

/// Reference to a figure in the drawings library, by id. A script never holds image data.
extension type const FigureRef(String id) {}

/// Reference to a whole cropped drawing in the drawings library, by id.
extension type const DrawingRef(String id) {}

/// Reference to a sound clip (a recorded line); the files are owned by `stories`, the theater
/// gets them through its `TheaterClips` port (ADR-0021, ADR-0022).
extension type const ClipRef(String id) {}

/// Reference to a screen of a stage set. Opaque to the script and the theater: `stories` writes
/// and resolves it before validating and playing (ADR-0022).
extension type const ScreenRef(String id) {}
