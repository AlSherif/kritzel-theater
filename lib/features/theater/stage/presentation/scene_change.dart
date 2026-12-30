// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:kritzel_theater/features/stories/stories_model.dart'
    show
        Change,
        ChangeColour,
        ChangeEdge,
        ChangeKind,
        ChangePace,
        StageDirection,
        StagePoint;

import '../../effects/effects.dart';

/// Drives a visual over [seconds] on the stage clock, reporting the linear progress 0..1 (the
/// stage's own tweens, so a probe sees the activity and its progress).
typedef StageRun = Future<void> Function(
    double seconds, void Function(double t) onProgress);

/// The stage's scene changes, its opening and its closing (format v5; plan script-format-v5,
/// Decision 7): a cover of one colour over everything the stage draws (the captions excepted),
/// shaped by the change's kind through the lighting spike's `StageTransition`.
///
/// The stage is covered before its opening ([hold]: the stage loads covered, a closing leaves it
/// covered) and uncovers with it; a change between scenes covers, swaps the scene while covered
/// and uncovers; a cross-fade covers nothing: the old scene's picture fades out over the new
/// one. The closing covers and stays covered until the next opening (a replay). Under reduced
/// motion every change is a plain fade at the quick pace.
class SceneChange extends PositionComponent {
  SceneChange({super.priority})
      : super(size: Vector2(StageGeometry.width, StageGeometry.height));

  /// The transition shader; null: every kind plays as the even fade (and in tests).
  ui.FragmentProgram? program;

  /// Whether the platform asks for reduced motion.
  bool reduceMotion = false;

  StageTransition? _playing;
  int? _held;
  ui.Picture? _oldScene;
  double _oldOpacity = 0;

  /// How far the stage is covered now, 0 (open) .. 1 (closed).
  double get covered {
    final playing = _playing;
    if (playing != null) return playing.cover.clamp(0.0, 1.0);
    return _held == null ? 0 : 1;
  }

  /// Covers the stage at once in [colour] (ARGB) until the next [open].
  void hold(int colour) => _held = colour;

  /// Plays [opening] from the cover (held in [colour], or put up now).
  Future<void> open(Change opening, int colour, StageRun run) async {
    _held = null;
    await _play(opening, TransitionPhase.start, colour, run);
  }

  /// Plays [change] between two scenes: [swap] shows the next scene while the stage is covered
  /// (at once for a cross-fade, whose old scene then fades out over the new one).
  Future<void> change(
      Change change, int colour, StageRun run, void Function() swap) async {
    final look = _lookOf(change);
    if (look.kind == TransitionKind.crossFade) {
      _oldScene = _pictureOfStage();
      _oldOpacity = 1;
    }
    try {
      await _play(change, TransitionPhase.between, colour, run,
          onMiddle: swap, onCrossFade: (opacity) => _oldOpacity = opacity);
    } finally {
      _oldScene?.dispose();
      _oldScene = null;
      _oldOpacity = 0;
    }
  }

  /// Plays [closing] to the cover, which stays.
  Future<void> close(Change closing, int colour, StageRun run) async {
    await _play(closing, TransitionPhase.end, colour, run);
    _held = colour;
  }

  Future<void> _play(
      Change change, TransitionPhase phase, int colour, StageRun run,
      {void Function()? onMiddle,
      void Function(double opacity)? onCrossFade}) async {
    _playing?.removeFromParent();
    final look = _lookOf(change);
    final transition = StageTransition(
      look: look,
      phase: phase,
      colour: colour,
      program: program,
      centre: switch (change.at) {
        StagePoint(:final x, :final y) => ui.Offset(x, y),
        null => const ui.Offset(0.5, 0.55),
      },
      toward: switch (change.toward) {
        StageDirection.left => const ui.Offset(-1, 0),
        StageDirection.up => const ui.Offset(0, -1),
        StageDirection.down => const ui.Offset(0, 1),
        StageDirection.right || null => const ui.Offset(1, 0),
      },
      manual: true,
      onMiddle: onMiddle,
      onCrossFade: onCrossFade,
    );
    _playing = transition;
    add(transition);
    try {
      await run(
          transition.seconds, (t) => transition.time = t * transition.seconds);
    } finally {
      transition.removeFromParent();
      if (identical(_playing, transition)) _playing = null;
    }
  }

  /// The look [change] plays with: the stage's own names, a plain quick fade under reduced
  /// motion, and a fade where a kind can't open or close a show.
  TransitionLook _lookOf(Change change) {
    if (reduceMotion) {
      return (
        kind: TransitionKind.fade,
        pace: TransitionPace.quick,
        colour: _colour(change.colour),
        softness: TransitionSoftness.soft,
      );
    }
    return (
      kind: switch (change.kind) {
        ChangeKind.fade => TransitionKind.fade,
        ChangeKind.crossFade => TransitionKind.crossFade,
        ChangeKind.paperDissolve => TransitionKind.paperDissolve,
        ChangeKind.iris => TransitionKind.iris,
        ChangeKind.paperWipe => TransitionKind.paperWipe,
      },
      pace: switch (change.pace) {
        ChangePace.quick => TransitionPace.quick,
        ChangePace.normal => TransitionPace.normal,
        ChangePace.slow => TransitionPace.slow,
      },
      colour: _colour(change.colour),
      softness: switch (change.edge) {
        ChangeEdge.crisp => TransitionSoftness.crisp,
        ChangeEdge.soft => TransitionSoftness.soft,
        ChangeEdge.dreamy => TransitionSoftness.dreamy,
      },
    );
  }

  static TransitionColour _colour(ChangeColour colour) => switch (colour) {
        ChangeColour.black => TransitionColour.black,
        ChangeColour.night => TransitionColour.night,
        ChangeColour.paper => TransitionColour.paper,
        ChangeColour.day => TransitionColour.day,
        ChangeColour.sunset => TransitionColour.sunset,
      };

  /// A picture of everything the stage draws below this component (for a cross-fade).
  ui.Picture? _pictureOfStage() {
    final stage = parent;
    if (stage == null) return null;
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    for (final component in stage.children) {
      if (identical(component, this)) continue;
      component.renderTree(canvas);
    }
    return recorder.endRecording();
  }

  @override
  void render(ui.Canvas canvas) {
    final old = _oldScene;
    if (old != null && _oldOpacity > 0) {
      canvas.saveLayer(
          ui.Offset.zero & size.toSize(),
          ui.Paint()
            ..color = ui.Color.fromRGBO(0, 0, 0, _oldOpacity.clamp(0.0, 1.0)));
      canvas.drawPicture(old);
      canvas.restore();
    }
    final held = _held;
    if (held != null && _playing == null) {
      canvas.drawRect(
          ui.Offset.zero & size.toSize(), ui.Paint()..color = ui.Color(held));
    }
  }

  @override
  void onRemove() {
    _oldScene?.dispose();
    _oldScene = null;
    super.onRemove();
  }
}

/// The ARGB a change of [colour] fades through on a scene whose drawing has the main [colours]:
/// black, warm paper, the drawing's night colour (its darkest blue, else a night blue; the
/// effects' night palette in the story's [mood]) darkened, as the lighting spike's lab did, or
/// (format v6) a bright day sky or warm sunset colours.
int coverColour(ChangeColour colour, List<({int argb, double share})> colours,
        EffectMood mood) =>
    switch (colour) {
      ChangeColour.black => 0xFF000000,
      ChangeColour.paper => 0xFFFBF6EA,
      ChangeColour.day => 0xFFCFE6F5,
      ChangeColour.sunset => 0xFFF0A868,
      ChangeColour.night => mixArgb(
          effectPalette(EffectKind.night, colours, mood: mood).first,
          0xFF000000,
          0.55),
    };
