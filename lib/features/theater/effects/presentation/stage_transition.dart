// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';

import '../domain/light_rules.dart';
import 'filter_orientation.dart';
import 'stage_geometry.dart';

/// Loads the transition shader (`shaders/stage_transition.frag`), once the filter input's
/// orientation is measured ([measureFilterFlip]); null where it can't load.
Future<ui.FragmentProgram?> loadTransitionShader() async {
  try {
    await measureFilterFlip();
    return await ui.FragmentProgram.fromAsset('shaders/stage_transition.frag');
  } on Object {
    return null;
  }
}

/// Where a transition plays: the show's [start] (from dark), its [end] (to dark), or [between]
/// two scenes.
enum TransitionPhase { start, between, end }

/// The transitions that replace the curtains (plan lighting-spike, item 10, Decision 8; the
/// stage plays them through its `SceneChange`, plan script-format-v5): a cover of [colour] over everything (the captions
/// excepted), shaped by [TransitionLook.kind] through `stage_transition.frag` (an even fade, a
/// paper-grain dissolve, an iris from [centre], a torn-paper wipe), eased in and out
/// ([coverAt]). Between scenes [onMiddle] swaps the scene while the stage is covered; a
/// cross-fade covers nothing: [onMiddle] runs at once and [onCrossFade] gets the old scene's
/// opacity (1 → 0) for the host to fade it out over the new one. Removes itself when done
/// ([onDone]). Without shader filters every kind falls back to the even fade. Under reduced
/// motion the kinds keep their shape (nothing moves fast). A [manual] transition doesn't run on
/// its own: its host sets [time] (the stage's tweens, so the stage reports its progress).
class StageTransition extends PositionComponent {
  StageTransition({
    required this.look,
    required this.phase,
    required this.colour,
    this.program,
    this.centre = const ui.Offset(0.5, 0.55),
    this.toward = const ui.Offset(1, 0),
    this.manual = false,
    this.onMiddle,
    this.onCrossFade,
    this.onDone,
    super.priority,
  }) : super(size: Vector2(StageGeometry.width, StageGeometry.height));

  final TransitionLook look;
  final TransitionPhase phase;

  /// ARGB: the colour it fades through (see [TransitionColour]).
  final int colour;
  final ui.FragmentProgram? program;

  /// The iris's centre (0..1 of the stage).
  final ui.Offset centre;

  /// The way a paper wipe goes (a unit vector; (1, 0): to the right).
  final ui.Offset toward;

  /// Whether the host sets [time] instead of the frames advancing it.
  final bool manual;
  final void Function()? onMiddle;
  final void Function(double oldOpacity)? onCrossFade;
  final void Function()? onDone;

  ui.FragmentShader? _shader;
  double _t = 0;
  bool _middleDone = false;
  bool _done = false;

  /// The cover now, 0 (open) .. 1 (closed).
  double get cover => look.kind == TransitionKind.crossFade
      ? (phase == TransitionPhase.between ? 0 : _plainCover)
      : _plainCover;

  double get _plainCover => coverAt(_t, look, phase: phase.name);

  /// Whether it draws through the shader: only where its shader filter works
  /// ([transitionFilterWorks]).
  bool get usesShader =>
      program != null &&
      ui.ImageFilter.isShaderFilterSupported &&
      transitionFilterWorks;

  /// Seconds it plays.
  double get seconds => look.pace.seconds;

  /// Seconds since it started; a [manual] transition's host sets it (callbacks as by frames).
  double get time => _t;
  set time(double seconds) {
    if (_done) return;
    _advance(seconds - _t);
  }

  @override
  void update(double dt) {
    if (!manual) _advance(dt);
  }

  void _advance(double dt) {
    // The show's end stays on stage, closed, after it is done: nothing more to do.
    if (_done) return;
    _t += dt;
    final d = seconds;
    if (phase == TransitionPhase.between && !_middleDone) {
      if (look.kind == TransitionKind.crossFade || _t >= d / 2) {
        _middleDone = true;
        onMiddle?.call();
      }
    }
    if (phase == TransitionPhase.between &&
        look.kind == TransitionKind.crossFade) {
      final x = (_t / d).clamp(0.0, 1.0);
      onCrossFade?.call(1 - x * x * (3 - 2 * x));
    }
    if (_t >= d) {
      _done = true;
      // The show's end stays dark; the others open and go.
      if (phase != TransitionPhase.end) {
        onCrossFade?.call(0);
        removeFromParent();
      }
      onDone?.call();
    }
  }

  @override
  void onRemove() {
    _shader?.dispose();
    _shader = null;
    super.onRemove();
  }

  @override
  void render(ui.Canvas canvas) {
    final c = math.min(1.0, math.max(0.0, cover));
    if (c <= 0) return;
    final rect = ui.Offset.zero & size.toSize();
    final col = ui.Color(colour);
    if (usesShader && look.kind != TransitionKind.fade) {
      final shader = _shader ??= program!.fragmentShader();
      var i = 0;
      void set(double v) => shader.setFloat(i++, v);
      final scale = canvas.getTransform()[0].abs();
      set(StageGeometry.width * scale);
      set(StageGeometry.height * scale);
      set(col.r);
      set(col.g);
      set(col.b);
      set(1);
      set(c);
      set(switch (look.kind) {
        TransitionKind.fade || TransitionKind.crossFade => 0,
        TransitionKind.paperDissolve => 1,
        TransitionKind.iris => 2,
        TransitionKind.paperWipe => 3,
      });
      set(look.softness.width);
      // The iris's centre, or the way a wipe goes.
      final point = look.kind == TransitionKind.paperWipe ? toward : centre;
      set(point.dx);
      set(point.dy);
      set(filterFlip.coordinates);
      set(filterFlip.input);
      canvas.saveLayer(
          rect, ui.Paint()..imageFilter = ui.ImageFilter.shader(shader));
      canvas.drawRect(rect, ui.Paint()..color = const ui.Color(0xFFFFFFFF));
      canvas.restore();
      return;
    }
    canvas.drawRect(rect, ui.Paint()..color = col.withValues(alpha: c));
  }
}
