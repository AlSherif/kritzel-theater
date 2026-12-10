// SPDX-License-Identifier: AGPL-3.0-or-later

import 'backdrop.dart';
import 'timeline_step.dart';

/// A story script: cast plus scenes, played in order.
///
/// The model is deeply immutable: constructors copy the lists they get. It knows no wire format:
/// JSON formats and their versions are serializers in `stories` (ADR-0003). The theater plays a
/// script only after `validateScript` has turned it into a `ValidScript`.
class StoryScript {
  StoryScript({required List<CastMember> cast, required List<Scene> scenes})
      : cast = List.unmodifiable(cast),
        scenes = List.unmodifiable(scenes);

  /// Characters that appear in the story. The narrator is not a cast member.
  final List<CastMember> cast;

  /// Scenes, played in order.
  final List<Scene> scenes;
}

/// A role in the story, played by a figure from the drawings library.
class CastMember {
  const CastMember({
    required this.id,
    required this.name,
    required this.figure,
    this.voice = Voice.standard,
  });

  /// Id of the role inside this script (e.g. "dragon"); steps refer to the role by it.
  final RoleId id;

  /// Display name in the story language, used in captions. A role keeps its name when its figure
  /// is swapped.
  final String name;

  final FigureRef figure;

  final Voice voice;
}

/// Voice settings of a role, relative to the device default. The theater maps them to its voice
/// source.
class Voice {
  const Voice({this.pitch = 1.0, this.speed = 1.0});

  static const standard = Voice();

  /// Pitch multiplier (1.0 = device default).
  final double pitch;

  /// Speaking-rate multiplier (1.0 = device default).
  final double speed;
}

/// One scene of the story.
///
/// Played as: [transition] → [travel] (if any) → [timeline]. Stage state starts from [onStage];
/// the travel's `during` steps, then the [timeline] steps change it.
class Scene {
  Scene({
    required this.id,
    this.transition = const Curtain(),
    Backdrop? backdrop,
    List<Placement> onStage = const [],
    this.travel,
    List<TimelineStep> timeline = const [],
  })  : backdrop = backdrop ?? Backdrop.paper,
        onStage = List.unmodifiable(onStage),
        timeline = List.unmodifiable(timeline);

  final String id;

  /// How this scene is entered. The first scene's transition is how the show opens.
  final SceneTransition transition;

  /// The static backdrop the interaction takes place on (empty paper when not given).
  final Backdrop backdrop;

  /// Roles on stage when the scene starts.
  final List<Placement> onStage;

  /// Optional scrolling travel that opens the scene and stops on [backdrop].
  final Travel? travel;

  /// The scene's steps, played in order after the travel.
  final List<TimelineStep> timeline;
}

/// Where a role stands when a scene starts.
class Placement {
  const Placement(
      {required this.role, required this.at, this.facing = Facing.right});

  final RoleId role;
  final StagePoint at;
  final Facing facing;
}

/// A point on the fixed-aspect stage, normalized: both coordinates 0..1 inclusive.
class StagePoint {
  const StagePoint(this.x, this.y);

  /// Horizontal centre of the figure; 0 = left edge, 1 = right edge.
  final double x;

  /// Foot line of the figure; 0 = top, 1 = bottom.
  final double y;
}

/// The way a figure looks on stage ("looks left/right"), however its sprite is drawn: the theater
/// turns the sprite by the orientation it gets with it (ADR-0012). Until 2026-12-10 it meant
/// "sprite as is / mirrored"; both meanings agree for sprites drawn looking right, and no stored
/// story existed then, so the storage format kept its version.
enum Facing { left, right }

/// A side of the stage (where a role enters from or exits to, a direction of motion).
enum StageSide { left, right }

/// Id of a role inside one script.
extension type const RoleId(String value) {}

/// Reference to a figure in the drawings library, by id. A script never holds image data.
extension type const FigureRef(String id) {}

/// Reference to a whole cropped drawing in the drawings library, by id.
extension type const DrawingRef(String id) {}

/// Reference to an attachment (e.g. a recorded line); the files are owned by `stories`.
extension type const MediaRef(String id) {}
