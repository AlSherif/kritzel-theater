// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/effects.dart';
import 'package:flutter/animation.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

import '../../effects/effects.dart';
import '../../lighting/lighting.dart'
    show FigureLightGlow, LitSprite, SpriteArt;
import '../domain/sprite_turn.dart';
import '../domain/stage_style.dart';
import '../domain/theater_images.dart';

/// A role on stage: a paper puppet standing on its foot line.
///
/// Its position is the foot point (bottom-center of the figure) in stage units; its scale is the
/// figure's size factor (1.0 = [StageGeometry.figureHeight]), so scaling keeps the feet on the
/// line. Inside, a figure effect layer at the foot point bows, squashes, tilts or tips the figure
/// about its feet ([FigureEffectLayer], effects spike), a hop layer lifts the figure (walk bob,
/// bounce), a cue layer at the foot point
/// carries the speaker cue (rock, breathing, hop), a talk layer at the foot point carries the
/// talk wobble of a figure without a mouth (plan mouths), a heading layer at the figure's center
/// holds the rotation of a sprite drawn from above (ADR-0012), and a turn layer inside it rotates
/// the figure (wiggle, spin, which keep the heading) and mirrors it (facing, flip); the turn
/// layer also holds the cue's glow behind the art, the mouth drawn over it, and dims the art for
/// a spotlight on another figure (`this → effect → hop → cue → talk → heading → turn → art,
/// mouth`).
///
/// While its line plays the figure talks ([startTalking]): a sprite with a [mouth] opens and
/// closes it (the mouth's slice of the sprite stretched down from its top edge), one without
/// wobbles a little about its feet unless the speaker cue already moves it; nothing moves under
/// reduced motion.
///
/// How a [facing] is shown follows the display rule for the sprite's [orientation]
/// ([spritePose]); a walk turns a side view to look along x and a top view to point along the
/// move, and leaves front and undirected figures as they are.
/// Every motion runs on the game clock and its Future completes when the motion has ended; the end
/// state is set exactly. The speaker cue runs on the game clock too, independent of the motions,
/// and always returns the cue layer to rest when it ends.
class FigureComponent extends PositionComponent implements LitSprite {
  FigureComponent({
    required this.role,
    required Facing facing,
    this.orientation = SpriteOrientation.sideRight,
    required Vector2 art,
    required PositionComponent artComponent,
    SpriteBox? mouth,
    super.position,
  })  : _facing = facing,
        artSize = art.clone(),
        super(anchor: Anchor.topLeft) {
    artComponent
      ..anchor = Anchor.center
      ..position = Vector2.zero()
      ..size = artSize;
    _art = artComponent;
    _glow = _Glow(artComponent, artSize);
    lightGlow = FigureLightGlow(SpriteArt(artComponent, artSize));
    _mouth = _MouthLayer.of(artComponent, artSize, mouth);
    _lit = _LitLayer(this);
    final pose = spritePose(orientation, facing);
    _mirrored = pose.mirrored;
    _turn = _TurnLayer(
      scale: Vector2(pose.mirrored ? -1 : 1, 1),
      children: [
        lightGlow,
        _glow,
        artComponent,
        if (_mouth case final m?) m,
        _lit,
      ],
    );
    _heading = PositionComponent(
      position: Vector2(0, -artSize.y / 2),
      angle: _radians(pose.rotationDeg),
      children: [_turn],
    );
    _talk = PositionComponent(children: [_heading]);
    _cue = PositionComponent(children: [_talk]);
    _hop = PositionComponent(children: [_cue]);
    _effect = FigureEffectLayer(
        artSize: artSize, sizeFactor: () => scale.y, children: [_hop]);
    add(_effect);
  }

  @override
  final RoleId role;

  /// How the sprite is drawn (a placeholder: a side view looking right).
  final SpriteOrientation orientation;

  /// How the sprite is drawn (the lights' port: for its shadow).
  @override
  SpriteView get view => orientation.view;

  /// Size of the figure at scale 1.0 (stage units).
  @override
  final Vector2 artSize;

  late final FigureEffectLayer _effect;
  late final PositionComponent _hop;
  late final PositionComponent _cue;
  late final PositionComponent _talk;
  late final _MouthLayer? _mouth;
  late final PositionComponent _heading;
  late final _TurnLayer _turn;
  late final _Glow _glow;
  late final _LitLayer _lit;
  late final PositionComponent _art;

  /// The art drawn (a sprite or the placeholder): its silhouette is the figure's cast shadow
  /// (plan shadows).
  @override
  PositionComponent get artComponent => _art;

  /// The figure's light glow behind its art (plan lights-and-toolkit): driven by the stage's
  /// light layer.
  @override
  late final FigureLightGlow lightGlow;

  /// The rig's key on the figure (plan lit-figures-and-shadows): drawn as its light map over
  /// the art, a lit edge on the key's side and, at full detail, a brighter and a darker half.
  @override
  FigureLight? light;

  FigureLightDetail _lightDetail = FigureLightDetail.edgeAndHalves;

  /// How much of [light] the figure draws (the stage's detail level); a change bakes the map
  /// again at its next draw, none releases it.
  FigureLightDetail get lightDetail => _lightDetail;
  @override
  set lightDetail(FigureLightDetail detail) {
    if (detail == _lightDetail) return;
    _lightDetail = detail;
    _lit.release();
  }

  /// Whether the figure holds a baked light map now (tests and the probe).
  bool get lightMapped => _lit.map != null;

  double _nightLift = 1;

  /// The soft glow along its contour in the dark (pitch black; the lighting part's
  /// `ContourGlows` draws it above the grade), null: none.
  @override
  double? contourGlow;

  /// How much brighter than the backdrop the figure is drawn (1 by day, up to 1.08 from blue
  /// hour on): a colour scale on the art's and the mouth's paint.
  double get nightLift => _nightLift;
  @override
  set nightLift(double lift) {
    // Tiny steps are skipped, but reaching 1 always drops the filter.
    if (lift == _nightLift ||
        (lift != 1 && (lift - _nightLift).abs() < 0.001)) {
      return;
    }
    _nightLift = lift;
    final filter = lift == 1
        ? null
        : ColorFilter.matrix(<double>[
            lift, 0, 0, 0, 0, //
            0, lift, 0, 0, 0, //
            0, 0, lift, 0, 0, //
            0, 0, 0, 1, 0, //
          ]);
    for (final art in [_art, _mouth]) {
      if (art is HasPaint) (art as HasPaint).paint.colorFilter = filter;
    }
  }

  /// How much of the figure shows (1 = all; a sky body the time of day hides fades to 0; plan
  /// lights-and-toolkit, Decision 5).
  @override
  double get visibility => _turn.visibility;
  @override
  set visibility(double value) => _turn.visibility = value.clamp(0.0, 1.0);

  Facing _facing;
  bool _mirrored = false;

  /// The look on stage last set by a placement, a walk along x (side and top views) or a flip
  /// ([Facing.asDrawn] until the figure first turns).
  Facing get facing => _facing;

  /// The look left or right: [facing], or for [Facing.asDrawn] the drawn look ([drawnFacing]).
  Facing get look =>
      _facing == Facing.asDrawn ? drawnFacing(orientation) : _facing;

  /// The figure effect running or kept (null = none; see [FigureEffectLayer]).
  EffectKind? get effectPlaying => _effect.playing;

  /// Whether no figure effect moves or holds the figure.
  bool get effectAtRest => _effect.atRest;

  /// How much a figure effect stretches the figure up now (1 at rest; a grow or a shrink).
  double get effectScale => _effect.pose.sy;

  /// Whether figure effects run without motion (reduced motion); talking then moves nothing.
  set reduceMotion(bool reduce) {
    _effect.reduceMotion = reduce;
    lightGlow.reduceMotion = reduce;
    _reduceMotion = reduce;
    if (reduce) _restTalk();
  }

  bool _reduceMotion = false;

  /// The figure's current bounds in stage units (a sparkle around it).
  @override
  Rect get stageBounds {
    final corners = [
      for (final corner in [
        Vector2.zero(),
        Vector2(artSize.x, 0),
        Vector2(0, artSize.y),
        artSize,
      ])
        _art.absolutePositionOf(corner),
    ];
    final xs = corners.map((c) => c.x), ys = corners.map((c) => c.y);
    return Rect.fromLTRB(xs.reduce(math.min), ys.reduce(math.min),
        xs.reduce(math.max), ys.reduce(math.max));
  }

  /// The size factor (1.0 = base size), kept until the next scale step.
  double get sizeFactor => scale.y;

  /// The figure's lift above its foot line (stage units, ≥ 0 while in the air).
  @override
  double get lift => -_hop.position.y * sizeFactor;

  /// The figure's rotation about its center (radians).
  double get turnAngle => _turn.angle;

  /// Horizontal mirror factor of the turn layer: 1 as drawn, -1 mirrored, between while
  /// flipping.
  @override
  double get mirror => _turn.scale.x;

  /// The heading layer's rotation, counter-clockwise in degrees (a sprite drawn from above
  /// turned to its look or its motion; 0 for the other views).
  double get headingRotationDeg => -_heading.angle * 180 / math.pi;

  /// Width of the figure at its current size (stage units).
  @override
  double get currentWidth => artSize.x * sizeFactor;

  /// Height of the figure at its current size (stage units).
  @override
  double get currentHeight => artSize.y * sizeFactor;

  /// The speaker cue running on this figure (also while it fades out); null = none.
  SpeakerCueStyle? get cueStyle => _cueStyle;

  /// The cue layer's rotation about the foot point (radians; 0 at rest).
  double get cueAngle => _cue.angle;

  /// The cue layer's scale (1 at rest).
  double get cueScale => _cue.scale.y;

  /// The cue layer's lift above the foot line (stage units; 0 at rest).
  double get cueLift => -_cue.position.y * sizeFactor;

  /// Opacity of the glow behind the art (0 = no glow).
  double get glowOpacity => _glow.opacity;

  /// Brightness of the art, 1 = normal (a spotlight on another figure dims it).
  double get brightness => _turn.brightness;

  /// Whether the cue layer is at rest and no glow shows.
  bool get cueAtRest =>
      cueAngle == 0 && cueScale == 1 && cueLift == 0 && glowOpacity == 0;

  /// The head point in stage units: the top centre of the figure's current bounds (for the speech
  /// bubble's tail).
  Vector2 get headPoint {
    final corners = [
      for (final corner in [
        Vector2.zero(),
        Vector2(artSize.x, 0),
        Vector2(0, artSize.y),
        artSize,
      ])
        _art.absolutePositionOf(corner),
    ];
    final xs = corners.map((c) => c.x);
    final top = corners.map((c) => c.y).reduce(math.min);
    return Vector2((xs.reduce(math.min) + xs.reduce(math.max)) / 2, top);
  }

  /// Whether the sprite has a mouth that opens and closes while the figure talks.
  bool get hasMouth => _mouth != null;

  /// Whether the figure talks (its line plays).
  bool get talking => _talking;

  /// How far the mouth is open: 0 closed, up to [mouthOpenMax] (the mouth slice's stretch).
  double get mouthOpen => (_mouth?.scale.y ?? 1) - 1;

  /// The talk layer's rotation about the foot point (radians; 0 at rest): the talk wobble.
  double get talkAngle => _talk.angle;

  /// Whether the figure is talking with its mouth, or wobbling (null: neither moves).
  TalkMotion? get talkMotion => !_talking || _reduceMotion
      ? null
      : _mouth != null
          ? TalkMotion.mouth
          : _talkWobbles
              ? TalkMotion.wobble
              : null;

  bool _talking = false;
  bool _talkWobbles = false;
  double _talkClock = 0;

  /// The wobble's strength, 0..1: it fades in and out over [_cueFade].
  double _talkLevel = 0;
  double _mouthTarget = 0;
  double _mouthNext = 0;
  final math.Random _random = math.Random();

  /// How far the mouth slice stretches at most (scale y 1.0 to 1.35).
  static const double mouthOpenMax = 0.35;

  /// About five mouth changes a second, each a little shorter or longer.
  static const double _mouthStep = 0.2;
  static const double _mouthJitter = 0.06;

  /// How fast the mouth follows its target (share of the way per second).
  static const double _mouthSpeed = 18;

  /// The talk wobble: about ±3° about the feet, about three a second.
  static const double _talkWobbleAngle = 3 * math.pi / 180;
  static const double _talkWobbleHz = 3;

  /// Starts talking: the mouth opens and closes; a figure without one wobbles, unless
  /// [cueMoves] (the speaker cue already moves it). Under reduced motion nothing moves.
  void startTalking({bool cueMoves = false}) {
    _restTalk();
    _talking = true;
    _talkWobbles = !cueMoves;
    _talkClock = 0;
    _mouthNext = 0;
  }

  /// Stops talking: the mouth closes, the wobble fades out.
  void stopTalking() {
    _talking = false;
    _mouth?.scale.y = 1;
    _mouthTarget = 0;
  }

  void _updateTalk(double dt) {
    final mouth = _mouth;
    if (_talking && !_reduceMotion && mouth != null) {
      _talkClock += dt;
      if (_talkClock >= _mouthNext) {
        // Open and closed by turns, each by a slightly different amount and time.
        final open = _mouthTarget < mouthOpenMax / 2;
        _mouthTarget = open
            ? mouthOpenMax * (0.6 + 0.4 * _random.nextDouble())
            : mouthOpenMax * 0.1 * _random.nextDouble();
        _mouthNext = _talkClock +
            _mouthStep +
            _mouthJitter * (2 * _random.nextDouble() - 1);
      }
      final now = mouth.scale.y - 1;
      final step = math.min(1.0, dt * _mouthSpeed);
      mouth.scale.y = 1 + now + (_mouthTarget - now) * step;
    }
    final wobbling =
        _talking && !_reduceMotion && mouth == null && _talkWobbles;
    if (wobbling || _talkLevel > 0) {
      if (wobbling) _talkClock += dt;
      _talkLevel = wobbling
          ? math.min(1, _talkLevel + dt / _cueFade)
          : math.max(0, _talkLevel - dt / _cueFade);
      _talk.angle = _talkLevel *
          _talkWobbleAngle *
          math.sin(2 * math.pi * _talkWobbleHz * _talkClock);
      if (_talkLevel <= 0) _talk.angle = 0;
    }
  }

  /// Puts the mouth and the talk layer back to rest at once.
  void _restTalk() {
    _talking = false;
    _talkLevel = 0;
    _talk.angle = 0;
    _mouth?.scale.y = 1;
    _mouthTarget = 0;
  }

  SpeakerCueStyle? _cueStyle;
  double _cueClock = 0;

  /// The cue's strength, 0..1: it fades in and out over [_cueFade].
  double _cueLevel = 0;
  bool _cueEnding = false;
  double _brightnessTarget = 1;

  static const double _cueFade = 0.2;
  static const Color glowColor = Color(0xFFFFC94D);

  /// The glow's reach as a share of the art's height (owner's phone check 2026-12-14: at 3 % it
  /// was barely visible).
  static const double glowReach = 0.07;
  static const double _glowHz = 1.2;
  static const double _wiggleHz = 2.5;
  static const double _wiggleAngle = 3 * math.pi / 180;
  static const double _breatheHz = 1.2;
  static const double _breatheGrowth = 0.04;
  static const double _hopHeight = StageGeometry.height * 0.04;
  static const double _hopSeconds = 0.3;
  static const double _dimmed = 0.7;
  static const double _dimSeconds = 0.25;

  /// Starts the speaker cue [style] (glow, wiggle, breathe or hop, which waits until a walk has
  /// ended; [SpeakerCueStyle.none] and
  /// [SpeakerCueStyle.spotlight] show nothing on the speaker itself). A running cue is replaced.
  void startCue(SpeakerCueStyle style) {
    _resetCue();
    if (style == SpeakerCueStyle.none || style == SpeakerCueStyle.spotlight) {
      return;
    }
    _cueStyle = style;
    _cueClock = 0;
    // The hop is one jump at full height; the other cues fade in.
    _cueLevel = style == SpeakerCueStyle.hop ? 1 : 0;
    _cueEnding = false;
  }

  /// Ends the speaker cue: it fades out over 200 ms and then rests.
  void endCue() {
    if (_cueStyle != null) _cueEnding = true;
  }

  /// Dims the art to 70 % brightness (or back to normal) over 250 ms.
  void setDimmed(bool dimmed) => _brightnessTarget = dimmed ? _dimmed : 1;

  void _updateCue(double dt) {
    final style = _cueStyle;
    if (style != null) {
      // The hop waits while the figure walks (a speaker entering during its own line hops once
      // it has arrived, not off stage).
      if (style != SpeakerCueStyle.hop || _walkClock == null || _cueEnding) {
        _cueClock += dt;
      }
      _cueLevel = _cueEnding
          ? math.max(0, _cueLevel - dt / _cueFade)
          : math.min(1, _cueLevel + dt / _cueFade);
      if (_cueEnding && _cueLevel <= 0) {
        _resetCue();
      } else {
        _applyCue(style);
      }
    }
    final brightness = _turn.brightness;
    if (brightness != _brightnessTarget) {
      final step = dt * (1 - _dimmed) / _dimSeconds;
      _turn.brightness = brightness < _brightnessTarget
          ? math.min(_brightnessTarget, brightness + step)
          : math.max(_brightnessTarget, brightness - step);
    }
  }

  void _applyCue(SpeakerCueStyle style) {
    final t = _cueClock;
    switch (style) {
      case SpeakerCueStyle.glow:
        _glow.opacity =
            _cueLevel * (0.85 + 0.15 * math.sin(2 * math.pi * _glowHz * t));
      case SpeakerCueStyle.wiggle:
        _cue.angle =
            _cueLevel * _wiggleAngle * math.sin(2 * math.pi * _wiggleHz * t);
      case SpeakerCueStyle.breathe:
        final s = 1 +
            _cueLevel *
                _breatheGrowth /
                2 *
                (1 - math.cos(2 * math.pi * _breatheHz * t));
        _cue.scale.setValues(s, s);
      case SpeakerCueStyle.hop:
        final lift = t >= _hopSeconds
            ? 0.0
            : _cueLevel * _hopHeight * math.sin(math.pi * t / _hopSeconds);
        // The cue layer sits inside the scaled figure: divide, so the height is in stage units.
        _cue.position.y = -lift / sizeFactor;
      case SpeakerCueStyle.none || SpeakerCueStyle.spotlight:
        break;
    }
  }

  /// Puts the cue layer back to rest at once.
  void _resetCue() {
    _cueStyle = null;
    _cueLevel = 0;
    _cueEnding = false;
    _cue
      ..angle = 0
      ..position.setZero()
      ..scale.setValues(1, 1);
    _glow.opacity = 0;
  }

  final Set<Completer<void>> _pending = {};
  double? _walkClock;
  bool _bob = true;
  double _arc = 0;
  double _walkSeconds = 1;

  /// The heading turn at the start of a top view's move: from and by (radians), clock and
  /// length (seconds); null when none runs.
  ({double from, double by, double seconds})? _headingTurn;
  double _headingClock = 0;

  /// Steps per second of the walk bob, and its height (stage units).
  static const double _walkStepsPerSecond = 2.5;
  static const double _walkBob = StageGeometry.height * 0.02;

  /// Walks to [target] (foot point) in [duration]. A side view faces the walking direction if
  /// x changes and bobs; a top view turns the shortest way to point along the move over
  /// [turnDuration] at its start, keeps that heading and glides; front and undirected figures
  /// keep their look and bob.
  Future<void> walkTo(Vector2 target, Duration duration,
      {double arc = 0, bool roll = false}) {
    // Along an arc (format v6): lifted by [arc] of the stage height at the middle of the way;
    // a roll turns the figure over once on its way.
    _arc = arc.clamp(0.0, 0.5) * StageGeometry.height;
    _walkSeconds = _seconds(duration);
    if (roll) spin(1, duration).ignore();
    final dx = target.x - position.x, dy = target.y - position.y;
    double? headingDeg;
    switch (orientation.view) {
      case SpriteView.side:
        if (dx > 0) _setFacing(Facing.right);
        if (dx < 0) _setFacing(Facing.left);
      case SpriteView.top:
        headingDeg = moveRotationDeg(orientation, dx, dy);
        if (headingDeg != null) {
          // The heading points the unmirrored sprite along the move: drop a flip's mirror, and
          // the look follows the move's horizontal direction.
          _mirrored = false;
          _turn.scale.x = 1;
          if (dx > 0) _facing = Facing.right;
          if (dx < 0) _facing = Facing.left;
          final from = _heading.angle;
          final by = _radians(shortestTurnDeg(headingRotationDeg, headingDeg));
          final seconds = _seconds(turnDuration(duration));
          _headingClock = 0;
          _headingTurn =
              seconds > 0 ? (from: from, by: by, seconds: seconds) : null;
          if (seconds <= 0) _heading.angle = _radians(headingDeg);
        }
      case SpriteView.front || SpriteView.none:
        break;
    }
    _bob = bobsWhenWalking(orientation);
    _walkClock = 0;
    return _run(
      duration,
      () => MoveEffect.to(target, _controller(duration, Curves.easeInOut)),
      this,
      () {
        position.setFrom(target);
        _walkClock = null;
        _arc = 0;
        if (_marchClock == null) _hop.position.y = 0;
        if (headingDeg != null) {
          _headingTurn = null;
          _heading.angle = _radians(headingDeg);
        }
      },
    );
  }

  /// Jumps [times] times, [StageGeometry.bounceHeight] high, in [duration].
  Future<void> bounce(int times, Duration duration) {
    final jumps = math.max(1, times);
    final half = _seconds(duration) / (2 * jumps);
    return _run(
      duration,
      // The hop layer sits inside the scaled figure: divide, so the jump height is in stage units.
      () => MoveEffect.by(
        Vector2(0, -StageGeometry.bounceHeight / sizeFactor),
        EffectController(
          duration: half,
          reverseDuration: half,
          curve: Curves.easeOut,
          reverseCurve: Curves.easeIn,
          repeatCount: jumps,
        ),
      ),
      _hop,
      () => _hop.position.y = 0,
    );
  }

  /// Rotates back and forth by ±8° in [duration] (about three swings per second).
  Future<void> wiggle(Duration duration) {
    final swings = math.max(1, (_seconds(duration) * 3).round());
    return _run(
      duration,
      () => RotateEffect.by(
        8 * math.pi / 180,
        RepeatedEffectController(
          ZigzagEffectController(period: _seconds(duration) / swings),
          swings,
        ),
      ),
      _turn,
      () => _turn.angle = 0,
    );
  }

  /// Spins [turns] full turns about the figure's center in [duration].
  Future<void> spin(int turns, Duration duration) => _run(
        duration,
        () => RotateEffect.by(2 * math.pi * math.max(1, turns),
            _controller(duration, Curves.easeInOut)),
        _turn,
        () => _turn.angle = 0,
      );

  /// Turns to face the other way: the mirror factor runs through 0 in [duration]. A mirror for
  /// every view (a top view keeps its heading layer).
  Future<void> flip(Duration duration) {
    final target = look == Facing.right ? Facing.left : Facing.right;
    final mirrored = !_mirrored;
    final half = _seconds(duration) / 2;
    return _run(
      duration,
      () => SequenceEffect([
        ScaleEffect.to(Vector2(0, 1), EffectController(duration: half)),
        ScaleEffect.to(
            Vector2(mirrored ? -1 : 1, 1), EffectController(duration: half)),
      ]),
      _turn,
      () {
        _facing = target;
        _mirrored = mirrored;
        _turn.scale.x = mirrored ? -1 : 1;
      },
    );
  }

  /// Plays the figure effect [look] (completes when it has ended; a kept pose stays).
  Future<void> effect(EffectLook look) => _effect.play(look);

  /// The figure effect whose end pose the figure keeps (null: none).
  EffectLook? get keptEffect => _effect.kept;

  /// Takes the kept pose of [look] at once (see [FigureEffectLayer.hold]).
  void holdEffect(EffectLook look) => _effect.hold(look);

  /// How long the walk in place still lasts (null: not walking in place).
  Duration? get marchLeft {
    final march = _marchClock;
    if (march == null) return null;
    final left = _marchSeconds - march;
    return left <= 0
        ? null
        : Duration(
            microseconds: (left * Duration.microsecondsPerSecond).round());
  }

  /// Brings the figure back to rest from a kept pose in [duration].
  Future<void> rest(Duration duration) =>
      _effect.reset(seconds: _seconds(duration));

  /// Walks in place (the bob of a walk, no motion) for [duration]: a traveller while the
  /// backgrounds move. Ends at once when the figure is removed.
  Future<void> walkInPlace(Duration duration) {
    _bob = bobsWhenWalking(orientation);
    _marchClock = 0;
    _marchSeconds = _seconds(duration);
    final done = Completer<void>();
    _marchDone = done;
    _pending.add(done);
    if (_marchSeconds <= 0) _endMarch();
    return done.future;
  }

  double? _marchClock;
  double _marchSeconds = 0;
  Completer<void>? _marchDone;

  void _endMarch() {
    _marchClock = null;
    if (_walkClock == null) _hop.position.y = 0;
    final done = _marchDone;
    _marchDone = null;
    if (done != null && _pending.remove(done)) done.complete();
  }

  /// Changes the size to [factor] × the base size in [duration].
  Future<void> scaleTo(double factor, Duration duration) => _run(
        duration,
        () => ScaleEffect.to(
            Vector2.all(factor), _controller(duration, Curves.easeInOut)),
        this,
        () => scale.setValues(factor, factor),
      );

  @override
  void update(double dt) {
    super.update(dt);
    final march = _marchClock;
    if (march != null) {
      _marchClock = march + dt;
      if (_marchClock! >= _marchSeconds) {
        _endMarch();
      } else if (_walkClock == null && _bob) {
        _hop.position.y =
            -(math.sin(_marchClock! * math.pi * _walkStepsPerSecond)).abs() *
                _walkBob /
                sizeFactor;
      }
    }
    final clock = _walkClock;
    if (clock != null) {
      final next = clock + dt;
      _walkClock = next;
      if (_arc > 0) {
        final t = math.min(1.0, next / math.max(1e-6, _walkSeconds));
        _hop.position.y = -math.sin(math.pi * t) * _arc / sizeFactor;
      } else if (_bob) {
        _hop.position.y =
            -(math.sin(next * math.pi * _walkStepsPerSecond)).abs() *
                _walkBob /
                sizeFactor;
      }
    }
    final turn = _headingTurn;
    if (turn != null) {
      _headingClock += dt;
      final t = math.min(1.0, _headingClock / turn.seconds);
      _heading.angle = turn.from + turn.by * Curves.easeOut.transform(t);
      if (t >= 1) _headingTurn = null;
    }
    _updateCue(dt);
    _updateTalk(dt);
  }

  @override
  void onRemove() {
    // A figure removed mid-motion (scene change, end of the show) ends its motions and its cue.
    for (final pending in _pending.toList()) {
      pending.complete();
    }
    _pending.clear();
    _resetCue();
    _restTalk();
    _brightnessTarget = 1;
    _turn.brightness = 1;
    // The light map goes with it (baked again if it comes back).
    _lit.release();
    super.onRemove();
  }

  /// Turns to [facing] at once by the display rule (a carried-over role at the start of a pan).
  void face(Facing facing) {
    _headingTurn = null;
    _setFacing(facing);
  }

  void _setFacing(Facing facing) {
    final pose = spritePose(orientation, facing);
    _facing = facing;
    _mirrored = pose.mirrored;
    _turn.scale.x = pose.mirrored ? -1 : 1;
    _heading.angle = _radians(pose.rotationDeg);
  }

  /// Runs the effect made by [effect] on [target]; [finish] sets the exact end state. A zero
  /// duration finishes at once.
  Future<void> _run(Duration duration, Effect Function() effect,
      Component target, void Function() finish) {
    if (duration <= Duration.zero) {
      finish();
      return Future.value();
    }
    final done = Completer<void>();
    _pending.add(done);
    target.add(effect()
      ..onComplete = () {
        finish();
        if (_pending.remove(done)) done.complete();
      });
    return done.future;
  }

  static EffectController _controller(Duration duration, Curve curve) =>
      EffectController(duration: _seconds(duration), curve: curve);

  static double _seconds(Duration duration) =>
      duration.inMicroseconds / Duration.microsecondsPerSecond;

  /// Counter-clockwise degrees as a Flame angle (clockwise radians, y down).
  static double _radians(double deg) => -deg * math.pi / 180;
}

/// How a talking figure moves (plan mouths).
enum TalkMotion {
  /// Its mouth opens and closes.
  mouth,

  /// It has no mouth: it wobbles a little about its feet.
  wobble,
}

/// The mouth: its slice of the sprite drawn over the art at the same place, stretched down from
/// its top edge while the figure talks (scale y 1 = closed, the art unchanged).
class _MouthLayer extends SpriteComponent {
  _MouthLayer._(Sprite slice, Vector2 artSize, SpriteBox box)
      : super(
          sprite: slice,
          size: Vector2(box.width * artSize.x, box.height * artSize.y),
          anchor: Anchor.topCenter,
          position: Vector2((box.left + box.width / 2 - 0.5) * artSize.x,
              (box.top - 0.5) * artSize.y),
        );

  /// The mouth layer of [art] for [box]; null without a sprite or a usable box (a placeholder,
  /// a figure without a mouth).
  static _MouthLayer? of(
      PositionComponent art, Vector2 artSize, SpriteBox? box) {
    if (box == null || !box.usable || art is! SpriteComponent) return null;
    final sprite = art.sprite;
    if (sprite == null) return null;
    final src = sprite.srcSize;
    final slice = Sprite(sprite.image,
        srcPosition:
            sprite.srcPosition + Vector2(box.left * src.x, box.top * src.y),
        srcSize: Vector2(box.width * src.x, box.height * src.y));
    return _MouthLayer._(slice, artSize, box);
  }
}

/// The figure's light map over its art (plan lit-figures-and-shadows): baked once per detail
/// level when the figure is first drawn with a light, drawn with the key's colour matrices,
/// mirrored with the turn layer (the map's left and right swap).
class _LitLayer extends Component {
  _LitLayer(this._figure);

  final FigureComponent _figure;

  /// The baked map; null before the first lit draw and at no detail.
  SpriteLightMap? map;

  void release() {
    map?.dispose();
    map = null;
  }

  @override
  void render(Canvas canvas) {
    final light = _figure.light;
    final detail = _figure._lightDetail;
    if (light == null || detail == FigureLightDetail.none) return;
    final size = _figure.artSize;
    final halves = detail == FigureLightDetail.edgeAndHalves;
    final map = this.map ??= SpriteLightMap.bake(_figure._art, size,
        scale: halves ? 0.5 : 0.25, halves: halves);
    map.draw(
        canvas,
        Rect.fromCenter(center: Offset.zero, width: size.x, height: size.y),
        light,
        mirrored: _figure._turn.scale.x < 0);
  }
}

/// The turn layer; dims everything it draws while [brightness] is below 1 and fades it while
/// [visibility] is below 1.
class _TurnLayer extends PositionComponent {
  _TurnLayer({super.scale, super.children});

  /// 1 = normal; below 1 the art is darkened by this factor (a colour filter).
  double brightness = 1;

  /// 1 = shown; 0 = hidden.
  double visibility = 1;

  @override
  void renderTree(Canvas canvas) {
    final b = brightness, v = visibility;
    if (v <= 0) return;
    if (b >= 1 && v >= 1) {
      super.renderTree(canvas);
      return;
    }
    canvas.saveLayer(
      null,
      Paint()
        ..colorFilter = ColorFilter.matrix(<double>[
          b, 0, 0, 0, 0, //
          0, b, 0, 0, 0, //
          0, 0, b, 0, 0, //
          0, 0, 0, v, 0, //
        ]),
    );
    super.renderTree(canvas);
    canvas.restore();
  }
}

/// The speaker glow: the art's silhouette, widened and tinted warm gold, drawn behind the art
/// twice: a wide soft halo ([FigureComponent.glowReach] of the art height) and a tight bright
/// rim, so it shows on paper and on busy plates alike. Works for any art (sprite or
/// placeholder) because it renders the art itself through a tinting, blurring layer.
class _Glow extends PositionComponent {
  _Glow(this._art, Vector2 size)
      : super(size: size.clone(), anchor: Anchor.center, priority: -1);

  final PositionComponent _art;

  /// 0 = invisible.
  double opacity = 0;

  @override
  void render(Canvas canvas) {
    if (opacity <= 0) return;
    final reach = size.y * FigureComponent.glowReach;
    // The soft halo, then the tight rim.
    _layer(canvas, reach, opacity * 0.9);
    _layer(canvas, reach * 0.35, opacity);
  }

  void _layer(Canvas canvas, double radius, double alpha) {
    final sigma = radius * 0.57735 + 0.5;
    final bounds = (Offset.zero & size.toSize()).inflate(radius * 4);
    canvas.saveLayer(
      bounds,
      Paint()
        ..imageFilter = ImageFilter.blur(sigmaX: sigma, sigmaY: sigma)
        ..colorFilter = ColorFilter.mode(
            FigureComponent.glowColor.withValues(alpha: alpha.clamp(0, 1)),
            BlendMode.srcIn),
    );
    // Widen the silhouette by the radius on every side, so the halo reaches past the outline.
    canvas
      ..save()
      ..translate(size.x / 2, size.y / 2)
      ..scale(1 + 2 * radius / size.x, 1 + 2 * radius / size.y)
      ..translate(-size.x / 2, -size.y / 2);
    _art.render(canvas);
    canvas
      ..restore()
      ..restore();
  }
}
